#!/usr/bin/env python3
"""Independent real native exact production dust constructor replay, no game claims."""
import hashlib
import json
import pathlib
import sys
from PIL import Image, ImageChops, ImageStat

root=pathlib.Path(sys.argv[1])
arms=("unseeded-a","unseeded-b","fixed-a","fixed-b","fixed-other")
errors=[]; reports={}; images={}; metrics={}
def check(ok,label):
    if not ok:errors.append(label)

def read_frame(directory,record):
    p=directory/record["file"]
    assert hashlib.sha256(p.read_bytes()).hexdigest()==record["sha256"]
    with Image.open(p) as im:
        assert im.format=="PNG" and im.size==(1280,720)
        im.verify()
    with Image.open(p) as im:return im.convert("RGB")

def rms(a,b):
    return max(ImageStat.Stat(ImageChops.difference(a,b)).rms)

def actual_dust(image):
    background=image.getpixel((0,0))
    pixels=list(image.getdata());width=image.width
    # Actual source dust is warmer/brighter than uniform background;
    # strict native visible pixels and support only, not a fake render mask.
    visible=[(i%width,i//width) for i,p in enumerate(pixels) if p[0]>background[0]+12 and p[0]-p[2]>background[0]-background[2]+8]
    bbox=[min(p[0] for p in visible),min(p[1] for p in visible),max(p[0] for p in visible),max(p[1] for p in visible)] if visible else [0]*4
    return {"background":background,"visible_pixels":len(visible),"bbox":bbox,"support_width":bbox[2]-bbox[0]+1,"support_height":bbox[3]-bbox[1]+1}

for arm in arms:
    d=root/arm
    try:
        q=json.loads((d/"evidence.json").read_text()); reports[arm]=q
        check(q["arm"]==arm and q["checks"]>0 and q["failures"]==0 and len(q["frames"])==2 and len(q["process_rows"])==64,f"{arm} actual complete engine route")
        seeded=arm.startswith("fixed-");seed=194703 if arm=="fixed-other" else 712094
        check(q["use_fixed_seed"]==seeded and (not seeded or q["actual_seed"]==q["restart_seed"]==seed),f"{arm} actual engine seed policy")
        check(q["initial"]["amount"]==42 and abs(q["initial"]["lifetime"]-.82)<1e-5 and q["initial"]["shader"]=="res://shaders/impact_dust.gdshader" and q["initial"]["visible"] and not q["initial"]["emitting"] and q["final"]["emitting"],f"{arm} true exact source-built actual dust")
        check([r["index"] for r in q["process_rows"]]==list(range(64)) and all(r["emitting"] and abs(r["dt"]-1/120)<1e-5 and r["seed"]==q["actual_seed"] for r in q["process_rows"]),f"{arm} actual fixed time emission")
        check(all(b["frame"]==a["frame"]+1 for a,b in zip(q["process_rows"],q["process_rows"][1:])),f"{arm} consecutive real process frames")
        x=[]
        for r in q["frames"]:
            qual=r["quality"]
            check(qual["renderer"]=="forward_plus" and qual["driver"]=="vulkan" and qual["taa"] and qual["msaa"]==1 and qual["scale"]==1 and r["draws"]>0 and r["primitives"]>0 and r["start_drawn"]%16==0 and r["end_drawn"]==r["start_drawn"]+3 and r["dust"]==q["final"] and r["seed"]==q["actual_seed"],f"{arm} actual aligned full native frame {r['label']}")
            x.append(read_frame(d,r))
        check([r["label"] for r in q["frames"]]==["actual-dust","same-state-control"],f"{arm} actual image labels")
        images[arm]=x[0];v=actual_dust(x[0]);control=rms(*x)
        check(v["visible_pixels"]>=500 and v["support_width"]>=20 and v["support_height"]>=20,f"{arm} true visible native dust, not blank")
        check(control<2.,f"{arm} same actual paused control RMS")
        metrics[arm]={"actual_seed":q["actual_seed"],"actual_visible_dust":v,"same_state_rms":control}
    except Exception as exc:errors.append(f"{arm} {exc}")

pair={}
if set(reports)==set(arms) and set(images)==set(arms):
    a=reports[arms[0]]
    def route(q):return [{k:v for k,v in r.items() if k!="seed"} for r in q["process_rows"]]
    check(all(q["initial"]==a["initial"] and q["final"]==a["final"] and q["frames"][0]["camera"]==a["frames"][0]["camera"] and q["frames"][0]["fov"]==a["frames"][0]["fov"] and route(q)==route(a) for q in reports.values()),"actual identical source appearance, time, emitter geometry and camera across all five processes")
    check(reports["unseeded-a"]["actual_seed"]!=reports["unseeded-b"]["actual_seed"],"actual stock independent seed differs")
    pair={"stock_random_rms":rms(images["unseeded-a"],images["unseeded-b"]),"fixed_same_rms":rms(images["fixed-a"],images["fixed-b"]),"fixed_different_rms":rms(images["fixed-a"],images["fixed-other"])}
    check(pair["stock_random_rms"]>2. and pair["fixed_same_rms"]<2. and pair["fixed_different_rms"]>2. and pair["stock_random_rms"]>pair["fixed_same_rms"] and pair["fixed_different_rms"]>pair["fixed_same_rms"],"actual random and different seed distinct; fixed same seed below original strict cross-arm RMS gate")
else:errors.append("five independent actual native processes required")
result={"scope":"tiny exact production dust constructor replay only","actual_native_seed_causal_pass":not errors,"full_game_grass_pressure_claim":False,"editorial_accepted":False,"arms":metrics,"pair":pair,"errors":errors}
(root/"independent-review.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
assert not errors,errors
