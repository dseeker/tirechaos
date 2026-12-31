#!/usr/bin/env python3
"""Independent raw callback sidecar audit; never normalize the main trace."""
from __future__ import annotations
import argparse,json,pathlib,re,sys
def need(ok,msg):
    if not ok:raise ValueError(msg)
def decode(p):
    def unique(pairs):
        d={}
        for k,v in pairs:
            if k in d:raise ValueError("duplicate key "+k)
            d[k]=v
        return d
    return [json.loads(l,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k))) for l in p.read_text().splitlines() if l.strip()]
def is_eligible(r):
    d=r.get("data")
    return r.get("event")=="contact" and isinstance(d,dict) and set(d)=={"body","speed","position"} and isinstance(d["body"],str) and re.fullmatch(r"Fragment_[1-9][0-9]*",d["body"]) is not None
def key(r):
    return r["physics_tick"],r["trial"],r["data"]["speed"],r["data"]["position"]
def ident(r):
    return {k:r[k] for k in ("event","trial","physics_tick","data")}
def verify_rows(main,raw):
    need(main and main[0]["event"]=="session_start" and main[-1]["event"]=="session_end","canonical complete session")
    need(raw and raw[0]["event"]=="session_start" and raw[-1]["event"]=="session_end" and raw[0]["schema"]==1 and raw[0]["session_index"]==main[0]["data"]["session_index"],"raw complete matching session identity")
    need(all(r["seq"]==i+1 for i,r in enumerate(main)) and all(x["physics_tick"]<=y["physics_tick"] and x["monotonic_usec"]<=y["monotonic_usec"] for x,y in zip(main,main[1:])),"canonical full sequential monotonic trace")
    eligible_raw=raw[1:-1]
    need(raw[-1]["raw_callback_count"]==len(eligible_raw),"raw complete callback count")
    need(all(is_eligible(r) and r["raw_callback_ordinal"]==i+1 for i,r in enumerate(eligible_raw)) and all(a["raw_monotonic_usec"]<=b["raw_monotonic_usec"] for a,b in zip(eligible_raw,eligible_raw[1:])),"raw positive stable identity and exact original arrival ordinals/timestamp")
    raw_batches=[]
    for r in eligible_raw:
        if not raw_batches or r["batch_id"]!=raw_batches[-1][0]["batch_id"]:raw_batches.append([])
        group=raw_batches[-1]
        need(r["batch_id"]==len(raw_batches) and r["raw_batch_ordinal"]==len(group)+1,"raw exact contiguous batch and ordinal")
        if group:need(key(r)==key(group[0]),"raw different tick/trial/payload must never share batch")
        group.append(r)
    canonical_groups=[];current=[]
    for r in main:
        if not is_eligible(r):
            if current:canonical_groups.append(current);current=[]
            continue
        if current and key(r)!=key(current[0]):canonical_groups.append(current);current=[]
        current.append(r)
    if current:canonical_groups.append(current)
    need(len(raw_batches)==len(canonical_groups),"raw/canonical group boundaries count")
    count=0;changed=0
    for i,(r,c) in enumerate(zip(raw_batches,canonical_groups)):
        expected=sorted(r,key=lambda x:(int(x["data"]["body"].split("_")[1]),x["raw_callback_ordinal"]))
        need([ident(x) for x in expected]==[ident(x) for x in c],f"actual canonical identities/nonbody payload/tick/trial differ from complete raw batch {i+1}")
        count+=len(c)
        changed+=([ident(x) for x in r]!=[ident(x) for x in c])
    return {"actual_callback_contact_count":count,"actual_canonical_group_count":len(canonical_groups),"actual_reordered_same_payload_batches":changed,"raw_callback_data_preserved":True}
def main():
    p=argparse.ArgumentParser()
    p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path)
    a=p.parse_args();rows=[];errors=[]
    for path in sorted(a.root.rglob("trace.jsonl")):
        try:
            side=path.with_name(path.stem+".fragment-callback-order.jsonl")
            need(side.is_file(),"missing durable raw callback sidecar")
            report=verify_rows(decode(path),decode(side))
            rows.append({"trace":str(path.relative_to(a.root)),**report})
        except Exception as e:errors.append(str(path.relative_to(a.root))+": "+str(e))
    result={"actual_sidecar_preservation_valid":not errors and bool(rows),"actual_routes":rows,"errors":errors,"actual_contact_count":sum(x["actual_callback_contact_count"] for x in rows),"actual_reordered_batches":sum(x["actual_reordered_same_payload_batches"] for x in rows)}
    out=json.dumps(result,indent=2,allow_nan=False);print(out)
    if a.output:a.output.write_text(out+"\n")
    return 0 if result["actual_sidecar_preservation_valid"] else 1
if __name__=="__main__":sys.exit(main())
