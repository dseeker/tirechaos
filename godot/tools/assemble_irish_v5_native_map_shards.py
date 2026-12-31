#!/usr/bin/env python3
"""Assemble original V5 shard evidence without synthesizing images or passing partial portfolios."""
from __future__ import annotations
import hashlib,json,pathlib,shutil,sys
from PIL import Image
D=pathlib.Path(sys.argv[1]); O=pathlib.Path(sys.argv[2]); SOURCE=sys.argv[3]; TREE=sys.argv[4]; HEAD=sys.argv[5]; RUN=sys.argv[6]; PINS=pathlib.Path(sys.argv[7])
O.mkdir(parents=True,exist_ok=True);(O/"v5").mkdir(exist_ok=True)
SHARDS={"opening":set(range(0,6)),"middle":set(range(6,11))|{22},"far":set(range(11,16))|{23},"new":set(range(16,22))}
errors=[]; reports={}; rows={}; common=None; flags0=None; logs=[]
def ck(ok,m):
    if not ok: errors.append(m)
def sha(p):return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
def pairs(p):
    return dict(line.split("=",1) for line in p.read_text().splitlines() if "=" in line)
for shard,expected in SHARDS.items():
    p=D/f"held-irish-v5-native-{shard}-raw"
    try:
        ident=pairs(p/"identity.txt")
        ck(ident.get("source")==SOURCE and ident.get("tree")==TREE and ident.get("head")==HEAD and ident.get("run")==RUN and ident.get("held")=="true" and ident.get("shard")==shard,"exact current source/run/shard "+shard)
        ck(not (p/"final-tracked.patch").read_bytes() and not (p/"final-staged.patch").read_bytes(),"clean tracked source "+shard)
        flags=(p/"v5/flags.txt").read_bytes()
        if flags0 is None:flags0=flags
        ck(flags==flags0,"exact common flags "+shard)
        prior=p/"v4"
        for line in PINS.read_text().splitlines():
            digest,rel=line.split(None,1); target=p/("prior-identity.txt" if rel=="identity.txt" else rel)
            ck(target.is_file() and sha(target)==digest,"independently pinned historical original "+shard+"/"+rel)
        if not (O/"v4").exists():shutil.copytree(prior,O/"v4")
        ck(sha(prior/"views.json")==sha(O/"v4/views.json"),"same immutable prior views "+shard)
        for q in prior.glob("*.png"):
            ck(sha(q)==sha(O/"v4"/q.name),"same immutable prior image "+shard+"/"+q.name)
        log=(p/"v5/native.log").read_text(errors="replace");logs.append("=== "+shard+" ===\n"+log)
        exit_value=(p/"v5/native.exit").read_text().strip()
        shard_verification=json.loads((p/"shard-verification.json").read_text())
        ck(shard_verification.get("errors")==[] and shard_verification.get("receipt",{}).get("source")==SOURCE and shard_verification.get("receipt",{}).get("shard")==shard,"actual independent shard original pixel verifier green "+shard)
        ck(exit_value=="0","actual native process exited green "+shard)
        f=p/"v5/views.json";partial=p/"v5/views.partial.jsonl"; meta={}
        if f.is_file():meta=json.loads(f.read_text()); rs=meta.get("rows",[])
        else:
            ck(False,"missing terminal current shard receipt "+shard)
            rs=[json.loads(line) for line in partial.read_text().splitlines() if line.strip()] if partial.is_file() else []
        if meta:
            ck(meta["source_sha"]==SOURCE and meta["arm"]=="v5" and meta["shard"]==shard,"exact actual engine source/shard receipt "+shard)
            compare_keys=("source_sha","reference_source_sha","arm","ready_tire_position","feature_state","source_reference_sha256","water_art","renderer","driver","adapter","engine","profile","taa","msaa","scale","actual_meadow_water")
            candidate={k:meta.get(k) for k in compare_keys}
            if common is None:common=candidate
            ck(candidate==common,"same actual quality, world start and feature registry "+shard)
        raw_indices=set()
        for row in rs:
            idx=int(row["name"].split("-",1)[0]);name=row["path"]; fp=p/"v5"/name
            ck(idx in expected and idx not in rows and idx not in raw_indices,"disjoint predeclared shard coverage "+shard+"/"+str(idx));raw_indices.add(idx)
            ck(fp.parent==p/"v5" and fp.is_file() and sha(fp)==row["sha256"],"exact original current PNG "+shard+"/"+name)
            with Image.open(fp) as im:im.load();ck(im.format=="PNG" and im.size==(1280,720),"original full-res native PNG "+shard+"/"+name)
            if idx not in rows:rows[idx]=row;shutil.copy2(fp,O/"v5"/name)
        ck(raw_indices==expected,"complete expected actual geographic rows "+shard)
        if partial.is_file() and meta:
            observed=[json.loads(line) for line in partial.read_text().splitlines() if line.strip()]
            ck(observed==rs,"durable per-image actual rows identical terminal shard receipt "+shard)
        reports[shard]={"rows":sorted(raw_indices),"exit":exit_value,"source":ident.get("source"),"head":ident.get("head"),"run":ident.get("run")}
    except Exception as exc:
        errors.append(shard+" "+type(exc).__name__+": "+str(exc))
ck(set(rows)==set(range(24)),"complete all24 distinct geographic indices")
if common is not None:
    common["shard"]="aggregate";common["rows"]=[rows[k] for k in sorted(rows)]
    (O/"v5/views.json").write_text(json.dumps(common,indent=2,sort_keys=True))
(O/"v5/native.log").write_text("\n".join(logs))
(O/"v5/native.exit").write_text("0\n" if not errors else "1\n")
if flags0 is not None:(O/"v5/flags.txt").write_bytes(flags0)
result={"source":SOURCE,"tree":TREE,"head":HEAD,"run":RUN,"shards":reports,"rows":sorted(rows),"errors":errors,"editorial_status":"NOT RATED; partial originals may be reviewed without technical pass"}
(O/"assembly.json").write_text(json.dumps(result,indent=2,sort_keys=True))
print(json.dumps(result,indent=2,sort_keys=True))
sys.exit(bool(errors))
