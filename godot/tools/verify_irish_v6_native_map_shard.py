#!/usr/bin/env python3
"""Independent per-shard original native pixels and predeclared site scope."""
import hashlib,json,pathlib,re,sys
from PIL import Image
D=pathlib.Path(sys.argv[1]); S=sys.argv[2]; SHARD=sys.argv[3]
wanted={"opening":set(range(10)),"middle":set(range(10,20)),"far":set(range(20,24))|set(range(26,32)),"new":{24,25}|set(range(32,40))}[SHARD]
errors=[]; receipt={}
def ck(ok,m):
    if not ok:errors.append(m)
try:
    p=D/"v6"; q=json.loads((p/"views.json").read_text()); rows=q["rows"]
    ck((p/"native.exit").read_text().strip()=="0","actual native process exit")
    ck(q["source_sha"]==S and q["arm"]=="v6" and q["shard"]==SHARD,"actual exact shard/source identity")
    ck(q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",q["adapter"],re.I) and q["taa"] and q["msaa"]==1 and q["scale"]==1,"actual full-quality CPU Vulkan")
    ck(len(rows)==len(wanted) and {int(r["name"].split("-",1)[0]) for r in rows}==wanted,"complete predeclared exact geographic scope")
    ck(rows==[json.loads(line) for line in (p/"views.partial.jsonl").read_text().splitlines() if line.strip()],"durable per-image actual receipt identical terminal list")
    for r in rows:
        f=p/r["path"];ck(f.parent==p and f.is_file() and hashlib.sha256(f.read_bytes()).hexdigest()==r["sha256"],"actual original PNG SHA "+r["name"])
        with Image.open(f) as im:im.load();ck(im.format=="PNG" and im.size==(1280,720),"actual original full resolution "+r["name"])
        ck(r["score"]==0 and r["hits"]==0 and r["tire_position"]==q["ready_tire_position"],"unchanged actual READY game state "+r["name"])
    receipt={"source":S,"shard":SHARD,"rows":[r["name"] for r in rows]}
except Exception as exc:errors.append(type(exc).__name__+": "+str(exc))
out={"receipt":receipt,"errors":errors,"scope":"individual original native shard; complete independent aggregate still mandatory"}
(D/"shard-verification.json").write_text(json.dumps(out,indent=2,sort_keys=True));print(json.dumps(out,indent=2,sort_keys=True));sys.exit(bool(errors))
