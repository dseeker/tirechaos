#!/usr/bin/env python3
"""Independent raw route and decoded-image qualification (not a GPU benchmark)."""
import argparse, hashlib, json, math, statistics, sys
from pathlib import Path
from PIL import Image, ImageStat

p=argparse.ArgumentParser()
p.add_argument("raw",type=Path);p.add_argument("source");p.add_argument("--headless-only",action="store_true")
a=p.parse_args()
errors=[]
reports={}
def require(ok,label):
    if not ok: errors.append(label)
def ratio(rows,test):
    return sum(bool(test(r)) for r in rows)/max(1,len(rows))
def norm(v):
    return math.sqrt(sum(x*x for x in v))
def deltanorm(x,y):
    return norm([a-b for a,b in zip(x,y)])
def load(d,arm,h,native=False):
    key=("native-" if native else "")+arm+"-h"+str(h)
    path=a.raw/key
    try:
        assert (path/"exit").read_text().strip()=="0"
        text=(path/"run.log").read_text(errors="replace")
        assert not any(s in text.lower() for s in ("script error:","parse error:","compile error:","shader compilation failed","invalid call.","invalid access to property","fail actual"))
        x=json.loads((path/"route.json").read_text())
        assert x["source"]==a.source and x["arm"]==arm and x["heading"]==h and x["native"]==native
        assert x["physics_hz"]==120 and x["failures"]==0 and x["checks"]>=10
        assert x["effective"]==(arm in ("positive","comfort"))
        assert x["settings_before"]==x["settings_after"]
        assert len(x["rows"])>=20
        assert all(m["manual"]==0 for m in x["rows"])
        assert all(not m["active"] or m["shot"]==8 for m in x["rows"])
        assert all(b["tick"]>c["tick"] for c,b in zip(x["rows"],x["rows"][1:]))
        reports[key]={"rows":len(x["rows"]),"score":x["score"],"state":x["state"],"effective":x["effective"]}
        rows=[r for r in x["rows"] if r["active"]]
        assert len(rows)>=12
        if arm in ("positive","comfort"):
            assert all(r["director"]["skate"]["handheld"] for r in rows)
        else:
            assert all(not r["director"]["skate"].get("handheld",False) for r in rows)
        return x,rows,path,key
    except Exception as e:
        errors.append(key+" missing/invalid actual route: "+str(e))
        return None

def physical_parity(s,t,label,camera=False):
    if s is None or t is None:return
    x=s[0];y=t[0]
    require(len(x["rows"])==len(y["rows"]),label+" physical sample count differs")
    for r,q in zip(x["rows"],y["rows"]):
        if r["tick"]!=q["tick"] or r["score"]!=q["score"] or r["hits"]!=q["hits"] or r["state"]!=q["state"] or abs(r["time_scale"]-q["time_scale"])>1e-6 or deltanorm(r["tire"],q["tire"])>1e-4 or deltanorm(r["velocity"],q["velocity"])>1e-4:
            errors.append(label+" observed actual physics differs at tick "+str(r["tick"]));break
        if camera and (deltanorm(r["camera"],q["camera"])>1e-4 or abs(r["pitch"]-q["pitch"])>1e-4 or r["shot"]!=q["shot"] or r["director"]!=q["director"]):
            errors.append(label+" legacy camera differs at tick "+str(r["tick"]));break
    require(x["score"]==y["score"] and x["hit_ledger"]==y["hit_ledger"] and x["save_after"]==y["save_after"] and x["state"]==y["state"],label+" score / ledger / save differs")

def positive_metrics(item,stock=None):
    if item is None:return
    x,rows,path,key=item
    stats=reports[key]
    # The first half-second includes the transition from READY / Hero.
    # No grace period for safety or ground penetration.
    exceptions=[r for r in rows if not r["sphere_clear"] or not r["director"]["skate"]["ground_envelope_clear"] or r["near_min_clearance_m"]<.05]
    require(not exceptions,key+" physical camera sphere/near plane clearance failed")
    frame_safety=x["frame_safety"]
    require(frame_safety["active_frames"]>=30 and frame_safety["failures"]==0 and frame_safety["min_near_m"]>=.05,key+" per-actual-render-frame camera safety failed")
    settled=[r for r in rows if r["tick"]>=60]
    require(len(settled)>=8,key+" insufficient sustained Skate samples")
    valid_pitch=ratio(rows,lambda r:-27.01<=r["pitch"]<=9.01)
    center=ratio(rows,lambda r:r["framed"])
    whole=ratio(rows,lambda r:r["sphere_envelope_framed"])
    ground=ratio(rows,lambda r:r["ground_ray_hits"]>=4)
    ground_safe=ratio(settled,lambda r:.30<=r["actual_eye_m"]<=1.35)
    los=ratio(rows,lambda r:r["los_clear"])
    height=statistics.median(r["bbox_height_fraction"] for r in settled)
    relative=[r["camera_tire_offset"] for r in settled]
    variance=math.sqrt(sum(statistics.pvariance([v[i] for v in relative]) for i in range(3)))
    steps=max(r["director"]["skate"]["camera_step_m"] for r in rows)
    cuts=max(r["director"]["skate"]["emergency_cuts"] for r in rows)
    require(valid_pitch==1,key+" pitch outside fixed ground composition range")
    require(center>=.95 and whole>=.85,key+" actual child tire framing not held")
    require(ground>=.90,key+" actual lower viewport ground rays missing")
    require(ground_safe>=.90,key+" camera not stably ground relative after initial transition")
    require(los>=.90,key+" real static line of sight frequently blocked")
    require(steps<=(1.15 if x["native"] else .90) and cuts==0,key+" routine camera teleport / large step")
    require(variance>=.09,key+" camera rigidly translation-locked to subject")
    require(height>=.055,key+" child tire remains too distant in actual projection")
    require(all(r["absolute_roll_deg"]<=(.02 if x["arm"]=="comfort" else .95) for r in rows),key+" unwanted roll or comfort motion")
    if x["arm"]=="comfort":
        require(all(abs(r["director"]["skate"]["sway_m"])<=.001 and r["director"]["skate"]["comfort"] for r in rows),key+" decorative sway remains under comfort")
    stats.update({"frame_safety":frame_safety,"active_rows":len(rows),"overlap_or_near_failures":len(exceptions),"near_min_m":min(r["near_min_clearance_m"] for r in rows),"center_framing_fraction":center,"whole_envelope_fraction":whole,"lower_ground_fraction":ground,"stable_eye_fraction":ground_safe,"los_fraction":los,"median_projected_sphere_height_fraction":height,"offset_variability_m":variance,"max_step_m":steps,"emergency_cuts":cuts,"pitch_range":[min(r["pitch"] for r in rows),max(r["pitch"] for r in rows)]})
    if stock is not None:
        baseline=statistics.median(r["bbox_height_fraction"] for r in stock[1] if r["tick"]>=60)
        stats["stock_median_projection"]=baseline
        stats["projection_ratio"]=height/max(.0001,baseline)
        require(height>=baseline*1.18,key+" framing not meaningfully nearer than stock")

headless={}
for h in (-25,0,25):
    for arm in ("stock","positive","negative"):
        headless[arm,h]=load(a.raw,arm,h)
    physical_parity(headless["stock",h],headless["negative",h],f"explicit-negative h{h}",camera=True)
    physical_parity(headless["stock",h],headless["positive",h],f"camera-only h{h}")
    positive_metrics(headless["positive",h],headless["stock",h])
comfort=load(a.raw,"comfort",0)
saved=load(a.raw,"saved-off",0)
physical_parity(headless["stock",0],saved,"explicit saved OFF",camera=True)
positive_metrics(comfort,headless["stock",0])

if not a.headless_only:
    native={arm:load(a.raw,arm,0,native=True) for arm in ("stock","positive")}
    positive_metrics(native["positive"],native["stock"])
    for arm,item in native.items():
        if item is None:continue
        x,rows,path,key=item
        require(x["renderer"]=="forward_plus" and x["display"]!="headless",key+" not actual native Forward+")
        require(len(x["captures"])>=3,key+" fewer than three real active Skate frames")
        hashes=[]
        for c in x["captures"]:
            try:
                raw=(path/c["file"]).read_bytes()
                hashes.append(hashlib.sha256(raw).hexdigest())
                with Image.open(path/c["file"]) as im:
                    im.load()
                    assert im.width==c["png_width"] and im.height==c["png_height"] and im.width>=1280 and im.height>=720
                    rgb=im.convert("RGB")
                    st=ImageStat.Stat(rgb)
                    assert max(st.stddev)>10 and max(st.mean)>20
                assert c["active"] and c["shot"]==8
                if arm=="positive":
                    assert c["sphere_clear"] and c["near_min_clearance_m"]>=.05 and c["framed"] and c["ground_ray_hits"]>=4
            except Exception as e:
                errors.append(key+" unqualified decoded actual frame "+str(c.get("file"))+": "+str(e))
        require(len(set(hashes))==len(hashes),key+" duplicate decoded frame files")
        reports[key]["frame_sha256"]=hashes

out={"source":a.source,"headless_only":a.headless_only,"strict_pass":not errors,"errors":errors,"reports":reports,"editorial_accepted":False,"physical_user_gpu_qualified":False}
(a.raw/("headless-verification.json" if a.headless_only else "full-verification.json")).write_text(json.dumps(out,indent=2))
print(json.dumps(out))
sys.exit(int(bool(errors)))
