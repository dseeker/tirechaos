#!/usr/bin/env python3
"""Independent exact stock/negative and positive physical/ordered visual face parity."""
import json,pathlib,sys
def require(x,label):
    if not x:raise ValueError(label)
def read(p):
    rows=[json.loads(l.split("IRISH_RAMP_EARTH_READY ",1)[1]) for l in p.read_text(errors="replace").splitlines() if l.startswith("IRISH_RAMP_EARTH_READY ")]
    require(len(rows)==1 and rows[0]["failures"]==0,"actual parser/fixture receipt")
    return rows[0]
q={arm:read(pathlib.Path(sys.argv[i+1])) for i,arm in enumerate(("stock","positive","negative"))}
for arm,r in q.items():require(r["arm"]==arm,"actual independent arm")
a,b,c=[q[k] for k in ("stock","positive","negative")]
def mechanical(r):
    return {k:r[k] for k in ("ramp_transform","layer","mask","colliders","rings","targets")}
def ordered_faces(r):
    return [{k:x[k] for k in ("name","transform","faces")} for x in r["visuals"]]
def bars_geometry(r):
    return [{k:x[k] for k in ("name","transform","faces")} for x in r["bars"]]
require(mechanical(a)==mechanical(b)==mechanical(c),"all actual physical wedge/shoulder vertices, transforms, ring centers and targets exact")
require(ordered_faces(a)==ordered_faces(b)==ordered_faces(c),"actual ordered visible ramp face geometry exact")
require(bars_geometry(a)==bars_geometry(b)==bars_geometry(c),"actual decorative bar geometry unchanged")
require(a["visuals"]==c["visuals"] and a["bars"]==c["bars"] and not a["receipt"] and not c["receipt"],"exact stock/negative render fallback")
require(all(x["visible"] for x in a["bars"]+c["bars"]) and all(not x["visible"] for x in b["bars"]),"only cosmetic painted bars hidden")
require(len(b["rings"])==8 and len(b["colliders"])==2 and all(r["points"] for r in b["colliders"]),"actual ring and physical face counts")
print(json.dumps({"actual_geometry_parity":True,"actual_render_source_parity":True,"stock_negative_exact":True,"actual_targets":len(a["targets"]),"actual_rings":len(a["rings"]),"actual_positive_receipt":b["receipt"],"native_visual_acceptance":False},indent=2))
