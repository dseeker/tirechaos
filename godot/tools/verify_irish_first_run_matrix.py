#!/usr/bin/env python3
"""Independent raw 3-arm first-run qualification. Exact source-only, no native raster."""
from __future__ import annotations
import argparse,hashlib,json,pathlib,re,subprocess,sys
HEADINGS=(-45,-25,-10,0,10,25,45)
ARMS=("stock","positive","negative")
IDS=("irish_starter_terrain_review","irish_yielding_props_review","irish_starter_playfield","first_career_impact_feedback")
EXPECTED_ORIGINAL=[f"B0-STARTER-{i:02}" for i in [*range(7),11,12,13,14,15,17,*range(20,26),*range(30,39)]]
ENGINE="4.8.stable.official.6b1d9928d"
def unique(pairs):
    out={}
    for k,v in pairs:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def decode(s):
    return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def load(p):return decode(p.read_text())
def need(ok,msg):
    if not ok:raise ValueError(msg)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def firstdiff(a,b,path="$"):
    if type(a)!=type(b):return f"{path}: types {type(a).__name__}/{type(b).__name__}"
    if isinstance(a,dict):
        if a.keys()!=b.keys():return f"{path}: keys differ {sorted(a.keys()^b.keys())}"
        for k in a:
            z=firstdiff(a[k],b[k],path+"."+k)
            if z:return z
    elif isinstance(a,list):
        if len(a)!=len(b):return f"{path}: lengths {len(a)}/{len(b)}"
        for i,(x,y) in enumerate(zip(a,b)):
            z=firstdiff(x,y,f"{path}[{i}]")
            if z:return z
    elif a!=b:return f"{path}: {str(a)[:180]} != {str(b)[:180]}"
    return None
def check_same(a,b,label):
    d=firstdiff(a,b)
    need(d is None,label+(": "+d if d else ""))
def read_raw(base,heading,arm):
    path=base/f"h{heading}"
    need((path/"exit").read_text().strip()=="0","actual driver rc")
    log=(path/"run.log").read_text(errors="replace")
    found=[decode(line.split("IRISH_FIRST_RUN_ROUTE ",1)[1]) for line in log.splitlines() if line.startswith("IRISH_FIRST_RUN_ROUTE ")]
    need(len(found)==1,"one actual driver summary")
    d=found[0];need(d["qa_arm"]==arm and d["heading"]==heading and d["failures"]==0 and set(d["actual_feature_policy"])==set(IDS),"actual arm and policy readback")
    expect=arm=="positive"
    need(d["actual_hard_policy"]=={"actual_active":expect,"positive_present":arm!="stock","negative_present":arm=="negative"},"actual independent hard-clearance startup")
    for id in IDS:
        item=d["actual_feature_policy"][id];s=item["actual_status"]
        need(s["id"]==id and s["available"] is True and s["default_on"] is False and s["saved"] is False and s["runtime_effective"] is expect and s["session_requested"] is expect and s["cli_locked"] is (arm!="stock") and item["actual_cli_decision"] is (None if arm=="stock" else expect),"actual registry startup "+id)
    need(d["save_before"]=="absent","actual isolated fresh save")
    need(not (path/"save-files"/"tirechaos-settings.cfg").exists(),"no unrelated settings save")
    final=path/"save-files"/"descent_career_v2.cfg"
    need((sha(final) if final.exists() else "absent")==d["save_after"],"actual final career save digest")
    need((path/"profile-before-files.txt").read_text().strip()=="","fresh isolated profile had no files")
    trace=[decode(line) for line in (path/"trace.jsonl").read_text().splitlines() if line.strip()]
    need(trace and trace[0]["event"]=="session_start" and trace[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(trace)),"strict raw trace exact boundaries/sequence")
    l=[x for x in trace if x["event"]=="irish_starter_playfield"]
    if expect:
        need(len(l)==1,"actual one static layout build")
        field=l[0]["data"]
        # The existing 28 old accepted targets may not be swapped out for
        # new density. Their exact stable IDs and original group caps remain.
        need(field["group_counts"]==[7,6,6,9] and [x["id"] for x in field["accepted"]]==EXPECTED_ORIGINAL,"actual original 28 preserved")
        fan=field["fan_accepted"]
        need(field["fan_max_count"]==59 and field["fan_candidate_count"]==89 and len(fan)<=59 and field["total_accepted_count"]==28+len(fan),"actual bounded additional fixed field")
        need(sum(field["fan_group_counts"])==len(fan) and all(0<=n<=cap for n,cap in zip(field["fan_group_counts"],[8,8,8,8,5,5,7,5,5])) and len(field["fan_group_counts"])==9,"actual fan pocket counts")
        allids=[x["id"] for x in field["accepted"]+fan]
        need(len(allids)==len(set(allids)) and all(x["id"].startswith("B0-STARTER-FAN-") and (x["group"]>=6 or abs(x["site"][1])>=1.6) for x in fan),"actual distinct extra authored IDs and center aperture")
    else:
        need(not l and not any(x["event"]=="first_career_impact_feedback" for x in trace),"stock/negative no optional source layout or feedback")
    return d,trace
def normalized_trace(trace):
    # Preserve the entire event sequence and all gameplay data. Only exact
    # known wall-time telemetry is omitted, never gameplay times. For
    # engine-generated anonymous collision node names normalize ID suffix
    # by type + first use, preserving a bijection and all occurrence counts.
    names={};bytype={};n=[]
    launch=next(x for x in trace if x["event"]=="launch")["physics_tick"]
    for row in trace:
        d=row["data"].copy();event=row["event"]
        if event in ("regional_upland_layout","regional_upland_stream"):
            for k in ("activation_max_ms","setup_ms"):d.pop(k,None)
        for k in ("body","source_actor"):
            value=d.get(k)
            if not isinstance(value,str):continue
            m=re.fullmatch(r"@([^@]+)@([0-9]+)",value)
            if m:
                typ=m.group(1)
                if value not in names:
                    bytype[typ]=bytype.get(typ,0)+1;names[value]=f"@{typ}@anonymous-{bytype[typ]}"
                d[k]=names[value]
        n.append({"event":event,"relative_physics_tick":row["physics_tick"]-launch,"trial":row["trial"],"data":d})
    return n,bytype,names
def main():
    p=argparse.ArgumentParser()
    p.add_argument("artifact_root",type=pathlib.Path);p.add_argument("--runtime",required=True);p.add_argument("--runtime-tree",required=True)
    p.add_argument("--qa",required=True);p.add_argument("--qa-tree",required=True);p.add_argument("--workflow",required=True);p.add_argument("--run-id",required=True);p.add_argument("--output",type=pathlib.Path,required=True)
    a=p.parse_args();errors=[];reports={};raw={};geometry={};man=None;manifest_hash=None
    for arm in ARMS:
        try:
            b=a.artifact_root/("irish-first-run-arm-"+arm)
            ident=load(b/"identity.json")
            need(ident["arm"]==arm and ident["run"]==a.run_id and ident["runtime"]==a.runtime and ident["runtime_tree"]==a.runtime_tree and ident["qa"]==a.qa and ident["qa_tree"]==a.qa_tree and ident["workflow"]==a.workflow and ident["attempt"]=="1","actual exact workflow source identity")
            pre=b/"source-pre.json";final=b/"source-final.json";actual=load(pre)
            need(pre.read_bytes()==final.read_bytes(),"tracked source changed during arm")
            need(len(actual)>3000 and len({r["path"] for r in actual})==len(actual) and all(r["expected_git_blob"]==r["actual_git_blob"] for r in actual),"actual full source manifest exact")
            if man is None:man=pre.read_bytes();manifest_hash=sha(pre)
            else:need(man==pre.read_bytes(),"cross-arm source manifest changed")
            need((b/"engine-version.txt").read_text().strip()==ENGINE,"actual pinned editor version")
            need("OK" in (b/"editor-archive-sha256.log").read_text() and "OK" in (b/"engine-executable-sha256.log").read_text(),"actual pinned binary/archive receipt")
            # Independently rerun the exact parent root verifier on every
            # raw matrix arm; diagnostic stock/negative must have all seven
            # clean mechanics even though positive-only gates are RED.
            cmd=[sys.executable,str(pathlib.Path(__file__).with_name("verify_irish_first_run.py")),str(b/"routes")]
            if arm!="positive":cmd.append("--diagnostic")
            completed=subprocess.run(cmd,capture_output=True,text=True,check=False)
            result=decode(completed.stdout)
            same=load(b/"route-report.json")
            check_same(result,same,"independent root verifier replay")
            need(completed.returncode==int((b/"verify-exit.txt").read_text().strip()),"actual verifier returncode mismatch")
            need(not result["errors"] and len(result["routes"])==7,"actual clean seven mechanics routes")
            g=load(b/"geometry"/"witness.json")
            need((b/"geometry"/"exit").read_text().strip()=="0" and g["checks"]==10 and g["failures"]==0 and g["active"] is (arm=="positive") and g["actual_geometry_only"] is True and g["gameplay_qualified"] is False,"actual separate strict hard-clearance geometry")
            need((not g["hard_shape_ids_inside"]) if arm=="positive" else "FarmShelter_00" in g["hard_shape_ids_inside"],"actual projected starter hard geometry")
            geometry[arm]=g
            for h in HEADINGS:raw[(arm,h)]=read_raw(b/"routes",h,arm)
            reports[arm]={"root_verifier":result,"actual_source_manifest_sha256":sha(pre),"actual_route_count":7,"actual_profile_isolated":True}
            if arm=="positive":need(completed.returncode==0 and result["strict_pass"] and not result["diagnostic_only"],"strict independent positive experience gate RED")
            else:need(completed.returncode==0 and result["diagnostic_only"],"actual stock/negative diagnostic mechanics")
        except Exception as e:errors.append(arm+": "+str(e))
    try:check_same(geometry["stock"],geometry["negative"],"stock/negative exact separate hard geometry")
    except Exception as e:errors.append("geometry parity: "+str(e))
    parity={}
    for h in HEADINGS:
        try:
            s,st=raw[("stock",h)];n,nt=raw[("negative",h)]
            keys=("profile","default_power_mps","physics_hz","start_position","ledger","score","state","save_before","save_after")
            check_same({k:s[k] for k in keys},{k:n[k] for k in keys},"stock/negative exact actual source launch, ledger, score and save")
            sp=[{k:v for k,v in x.items() if k!="director"} for x in s["observations"]]
            np=[{k:v for k,v in x.items() if k!="director"} for x in n["observations"]]
            check_same(sp,np,"stock/negative exact actual sampled physical rows")
            check_same([x["director"] for x in s["observations"]],[x["director"] for x in n["observations"]],"stock/negative exact original director camera")
            stc,sa,sm=normalized_trace(st);ntc,na,nm=normalized_trace(nt)
            check_same(stc,ntc,"stock/negative exact normalized entire gameplay event sequence")
            check_same(sa,na,"stock/negative anonymous collision role bijections")
            parity[str(h)]={"actual_sample_count":len(sp),"actual_trace_event_count":len(stc),"actual_physics_exact":True,"actual_director_exact":True,"actual_event_sequence_exact":True,"actual_save_exact":True,"anonymous_collision_bijection":{"stock":sm,"negative":nm}}
        except Exception as e:errors.append(f"negative parity {h}: "+str(e))
    result={"acceptance":not errors and len(reports)==3 and len(parity)==7,"actual_reports":reports,"stock_negative_parity":parity,"actual_full_source_manifest_sha256":manifest_hash,"normalized_wall_fields":["trace.monotonic_usec","regional_upland_layout.setup_ms","regional_upland_layout.activation_max_ms","regional_upland_stream.setup_ms","regional_upland_stream.activation_max_ms"],"native_raster_proven":False,"public_media_eligible":False,"errors":errors}
    text=json.dumps(result,indent=2,allow_nan=False);a.output.write_text(text+"\n");print(text)
    return 0 if result["acceptance"] else 1
if __name__=="__main__":sys.exit(main())
