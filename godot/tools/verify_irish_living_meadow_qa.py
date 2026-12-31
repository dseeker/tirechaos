#!/usr/bin/env python3
"""Independent exact-source ecology/physics/pixel receiver. Technical only."""
import hashlib
import json
import pathlib
import sys
from PIL import Image, ImageChops

root = pathlib.Path(sys.argv[1])
rev = sys.argv[2]
def demand(ok, label):
    if not ok:
        raise AssertionError(label)
def load(arm, native=False):
    p=root/("native-"+arm if native else arm)
    d=json.loads((p/"route.json").read_text())
    demand(d["revision"]==rev and d["arm"]==arm and d["native"]==native,
           f"{p.name}: exact source/arm and renderer witness")
    demand(d["failures"]==0 and d["checks"]>=8, f"{p.name}: actual fixture checks")
    return p,d
def close(a,b,epsilon=1e-6):
    if isinstance(a,(float,int)) and isinstance(b,(float,int)):
        return abs(a-b)<=epsilon
    if isinstance(a,list) and isinstance(b,list):
        return len(a)==len(b) and all(close(x,y,epsilon) for x,y in zip(a,b))
    return a==b
def compare(base,other,name):
    demand(base["ready"]["physical"]==other["ready"]["physical"],name+" exact original animal/bird source")
    demand(len(base["rows"])==len(other["rows"]),name+" solver sample count")
    for a,b in zip(base["rows"],other["rows"]):
        for k in ("tick","position","linear","angular","score","hits","state","time","scale","distance"):
            demand(close(a[k],b[k]),f"{name}: actual {k} parity tick {a['tick']}")
    demand(base["save_hash"]==other["save_hash"],name+" normal career save parity")
def validate_ecology(d):
    for snap in (d["ready"]["ecology"],d["final_ecology"]):
        demand(snap["active"] and snap["plants"]==snap["actual_instances"],"genuine source instance witness")
        demand(snap["triangles"]==snap["actual_triangles"],"genuine source triangle witness")
        demand(snap["root_errors"]==snap["wet_roots"]==snap["collision_objects"]==0,"seating, water exclusion and no colliders")
        demand(snap["scenic_physical_overlap"]==0 and snap["actual_rigged_scenic_birds"]==snap["scenic_birds"],"visual birds do not enter physical list")
        demand(snap["physical_birds"]>0 and snap["world_wildlife"]>0,"original living gameplay actors still exist")
    return d["ready"]["ecology"]
_,stock=load("stock")
_,positive=load("positive")
_,negative=load("negative")
demand(not stock["ready"]["ecology"]["active"] and not negative["ready"]["ecology"]["active"],"stock/explicit negative no effect")
compare(stock,negative,"stock/negative")
compare(stock,positive,"stock/positive")
pos=validate_ecology(positive)
native={}
for arm in ("stock","positive"):
    p,d=load(arm,True)
    if arm=="positive":validate_ecology(d)
    f={}
    for frame in d["frames"]:
        path=p/frame["file"]
        demand(path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest()==frame["sha256"],"actual original frame hash")
        im=Image.open(path).convert("RGB")
        demand(im.size==(1280,720) and frame["renderer"]=="forward_plus" and frame["driver"]=="vulkan" and frame["scale"]==1.0,"native full pixels/renderer")
        demand(("llvmpipe" in frame["adapter"].lower() or "lavapipe" in frame["adapter"].lower()) and frame["draw_calls"]>0 and frame["primitives"]>0,"actual CPU Vulkan readback (not real GPU performance)")
        f[frame["file"]]=(im,frame)
    demand(len(f)>=4,"actual native READY and gameplay sample coverage")
    native[arm]=f
report={}
for name,(im,frame) in native["stock"].items():
    other,of=native["positive"][name]
    diff=ImageChops.difference(im,other).crop((160,340,1120,620))
    changed=sum(any(c>4 for c in pix) for pix in diff.getdata())
    demand(changed>80,"natural foreground pixels visibly changed (technical only)")
    report[name]={"changed_center_pixels":changed,"stock_camera":frame["state"]["camera"],"positive_camera":of["state"]["camera"],"stock_draw_calls":frame["draw_calls"],"positive_draw_calls":of["draw_calls"],"stock_primitives":frame["primitives"],"positive_primitives":of["primitives"]}
write={"source":rev,"technical_pass":True,"editorial_accepted":False,"physical_samples":len(positive["rows"]),"ready_plants":pos["plants"],"ready_triangles":pos["triangles"],"ready_butterflies":pos["butterflies"],"ready_scenic_birds":pos["scenic_birds"],"native_frames":report}
(root/"independent-review.json").write_text(json.dumps(write,indent=2))
print(json.dumps(write))
