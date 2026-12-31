#!/usr/bin/env python3
"""Independent exact raw stress-route/decoded-image gate for final Ireland composite.
No physical user GPU or global visual acceptance follows from software Vulkan."""
import argparse, hashlib, json, math, statistics, sys
from pathlib import Path
from PIL import Image, ImageStat
p=argparse.ArgumentParser()
p.add_argument("raw",type=Path);p.add_argument("source");p.add_argument("--career-only",action="store_true")
a=p.parse_args()
errors=[];reports={}
HEADINGS=(-45,-25,-10,0,10,25,45)
STAGES=(0,2,4);TIRES=("child_bike","ultra_mining_truck")
CATALOG={"child_bike":(.2075,.055),"adult_bike":(.3295,.05),"wheelbarrow":(.203,.117),"motorcycle":(.3,.12),"mini_car":(.29,.175),"luxury_car":(.3175,.226),"suv":(.4025,.272),"forklift":(.40259,.22098),"skid_steer":(.422,.325),"heavy_truck":(.527,.282),"tractor":(.7025,.442),"monster_truck":(.838,1.092),"quarry_loader":(.8585,.632),"mining_truck":(1.365,.73),"ultra_mining_truck":(2.0145,1.495)}
EXTRA_HEADINGS={"mining_truck":(-45,45),"monster_truck":(-45,45)}
def require(ok,label):
    if not ok: errors.append(label)
def ratio(rows,test):
    return sum(bool(test(r)) for r in rows)/max(1,len(rows))
def norm(v):return math.sqrt(sum(x*x for x in v))
def delta(x,y):return norm([a-b for a,b in zip(x,y)])
def load(key,arm,kind,stage,tire,heading,native,standoff="positive"):
    path=a.raw/key
    try:
        assert (path/"exit").read_text().strip()=="0"
        text=(path/"run.log").read_text(errors="replace").lower()
        assert not any(s in text for s in ("script error:","parse error:","compile error:","shader compilation failed","invalid call.","invalid access to property","fail actual"))
        x=json.loads((path/"route.json").read_text())
        assert (x["source"],x["arm"],x["kind"],x["stage"],x["tire_id"],x["heading"],x["native"])==(a.source,arm,kind,stage,tire,heading,native)
        assert x["physics_hz"]==120 and x["failures"]==0 and x["checks"]>=10
        assert x["effective"]==(arm=="positive")
        assert x["standoff_arm"]==standoff and x["standoff_effective"]==(standoff=="positive")
        assert len(x["rows"])>=12
        assert all(m["manual"]==0 for m in x["rows"])
        assert all(not m["active"] or m["shot"]==(7 if stage==4 else 8) for m in x["rows"])
        assert all(b["tick"]>c["tick"] for c,b in zip(x["rows"],x["rows"][1:]))
        path_m=sum(delta(r["tire"],q["tire"]) for r,q in zip(x["rows"],x["rows"][1:]))
        require(path_m>=2,key+" no sustained physical tire travel")
        rows=[r for r in x["rows"] if r["active"]]
        assert len(rows)>=12
        if arm=="positive":
            assert all(r["director"]["skate"]["handheld"] for r in rows)
        else:
            assert all(not r["director"]["skate"].get("handheld",False) for r in rows)
        nominal=2.35 if arm=="positive" and standoff=="positive" else 2.25
        applied=arm=="positive" and standoff=="positive" and x["ready"]["radius_m"]<=.80
        assert all(abs(r["actual_ordinary_nominal_standoff_m"]-nominal)<.001 and r["actual_ordinary_standoff_applied"]==applied for r in rows)
        grade=[math.degrees(math.acos(max(-1,min(1,r["ground_normal_y"])))) for r in x["rows"]]
        air=[r["tire_clearance_m"] for r in x["rows"]]
        reports[key]={"standoff_arm":standoff,"actual_nominal_standoff_m":nominal,"actual_ordinary_standoff_applied":applied,"rows":len(x["rows"]),"active_rows":len(rows),"score":x["score"],"state":x["state"],"effective":x["effective"],"path_m":path_m,"ground_slope_deg":[min(grade),max(grade)],"max_airborne_clearance_m":max(air),"airborne_samples":sum(q>.35 for q in air),"ready":x["ready"]}
        if kind=="free":
            assert x["save_after"]=="absent" and x["site"] and x["site"]["site_actual"]
            assert len(x["placements"])>=1 and any(p["ok"] and p["id"]=="ultra_mining_truck" for p in x["placements"])
            assert x["placements"][-1]["ok"] and x["placements"][-1]["id"]==tire
            assert delta([x["ready"]["position"][0],x["ready"]["position"][2]],x["site"]["site_actual"])<.2
            assert x["site"]["slope_deg"]>=(4 if stage==0 else 12), "insufficient geometric stress site slope"
            assert x["ready"]["power_mps"]<=(4.01 if tire=="ultra_mining_truck" else 12.01)
            reports[key]["selected_site"]=x["site"]
            reports[key]["actual_radius_m"]=x["ready"]["radius_m"]
        return x,rows,path,key
    except Exception as e:
        errors.append(key+" missing/invalid actual route: "+str(e))
        return None

def physical_parity(s,t,label,camera=False):
    if s is None or t is None:return
    x=s[0];y=t[0]
    require(len(x["rows"])==len(y["rows"]),label+" physical sample count differs")
    for r,q in zip(x["rows"],y["rows"]):
        if r["tick"]!=q["tick"] or r["score"]!=q["score"] or r["hits"]!=q["hits"] or r["state"]!=q["state"] or abs(r["time_scale"]-q["time_scale"])>1e-6 or delta(r["tire"],q["tire"])>1e-4 or delta(r["velocity"],q["velocity"])>1e-4:
            errors.append(label+" observed actual physics differs at tick "+str(r["tick"]));break
        if camera and (delta(r["camera"],q["camera"])>1e-4 or abs(r["pitch"]-q["pitch"])>1e-4 or r["shot"]!=q["shot"] or r["director"]!=q["director"]):
            errors.append(label+" legacy camera differs at tick "+str(r["tick"]));break
    require(x["score"]==y["score"] and x["hit_ledger"]==y["hit_ledger"] and x["save_after"]==y["save_after"] and x["state"]==y["state"],label+" score / ledger / save differs")

def positive_metrics(item,stock=None):
    if item is None:return
    x,rows,path,key=item;stats=reports[key];giant=x["ready"]["radius_m"]>1.0
    exceptions=[r for r in rows if not r["sphere_clear"] or not r["director"]["skate"]["ground_envelope_clear"] or r["near_min_clearance_m"]<.05]
    require(not exceptions,key+" physical camera sphere/near plane clearance failed")
    frame_safety=x["frame_safety"]
    require(frame_safety["active_frames"]>=30 and frame_safety["failures"]==0 and frame_safety["min_near_m"]>=.05,key+" per-actual-render-frame camera safety failed")
    settled=[r for r in rows if r["tick"]>=60]
    require(len(settled)>=8,key+" insufficient sustained Skate samples")
    if len(settled)<2:return
    valid_pitch=ratio(rows,lambda r:-27.01<=r["pitch"]<=(15.01 if giant else 9.01))
    center=ratio(rows,lambda r:r["framed"]);whole=ratio(rows,lambda r:r["sphere_envelope_framed"]);cylinder=ratio(rows,lambda r:r["physical_cylinder_framed"])
    ground=ratio(rows,lambda r:r["ground_ray_hits"]>=4);stable=ratio(settled,lambda r:.30<=r["actual_eye_m"]<=1.35)
    los=ratio(rows,lambda r:r["los_clear"])
    height=statistics.median(r["bbox_height_fraction"] for r in settled)
    relative=[r["camera_tire_offset"] for r in settled]
    variance=math.sqrt(sum(statistics.pvariance([v[i] for v in relative]) for i in range(3)))
    steps=max(r["director"]["skate"]["camera_step_m"] for r in rows)
    cuts=max(r["director"]["skate"]["emergency_cuts"] for r in rows)
    require(valid_pitch==1,key+" pitch outside fixed ground composition range")
    require(center>=.95 and whole>=.85 and cylinder>=.85,key+" actual tire framing not held")
    grounded=[r for r in rows if r["tire_clearance_m"]<=.35]
    grounded_cylinder=ratio(grounded,lambda r:r["physical_cylinder_framed"])
    require(len(grounded)>=8 and grounded_cylinder>=.97,key+" actual grounded tire cylinder clipped")
    require(ground>=.90,key+" actual lower viewport ground rays missing")
    require(stable>=.90,key+" camera not stably ground relative after initial transition")
    require(los>=.90,key+" real static line of sight frequently blocked")
    # Retain earlier bound at ordinary speeds; at unusually high physical
    # speed allow only a matching bounded per-render displacement.
    limit=lambda r:max(1.15,r["speed_mps"]/30+.65) if x["native"] else max(.90,r["speed_mps"]/120+.35)
    require(all(r["director"]["skate"]["camera_step_m"]<=limit(r) for r in rows) and cuts==0,key+" routine camera teleport / large step")
    require(variance>=.09,key+" camera rigidly translation-locked to subject")
    require(height>=(.25 if giant else .055),key+" actual projected tire is too distant")
    if key in ("career-positive-h0","free-headless-s0-child_bike-positive","native-career-positive-h0","free-s0-child_bike-positive"):
        require(statistics.median(r["physical_cylinder_height_fraction"] for r in settled)>=.105,key+" ordinary close mount did not achieve intimate framing")
    require(all(r["absolute_roll_deg"]<=.95 for r in rows),key+" excessive artificial roll")
    require(not any(r["visibility_override"] and r["tire_clearance_m"]<=.35 for r in rows),key+" airborne override incorrectly active on grounded tire")
    stats.update({"frame_safety":frame_safety,"overlap_or_near_failures":len(exceptions),"near_min_m":min(r["near_min_clearance_m"] for r in rows),"center_framing_fraction":center,"whole_envelope_fraction":whole,"physical_cylinder_fraction":cylinder,"grounded_cylinder_fraction":grounded_cylinder,"oversize_arc_samples":sum(bool(r["director"]["skate"].get("oversize_arc_active",False)) for r in rows),"median_physical_cylinder_height_fraction":statistics.median(r["physical_cylinder_height_fraction"] for r in settled),"lower_ground_fraction":ground,"stable_eye_fraction":stable,"median_ground_eye_m":statistics.median(r["actual_eye_m"] for r in settled),"los_fraction":los,"median_projected_sphere_height_fraction":height,"offset_variability_m":variance,"max_step_m":steps,"emergency_cuts":cuts,"pitch_range":[min(r["pitch"] for r in rows),max(r["pitch"] for r in rows)],"visibility_override_frames":sum(r["visibility_override"] for r in rows)})
    if stock is not None:
        baseline=statistics.median(r["bbox_height_fraction"] for r in stock[1] if r["tick"]>=60)
        stats["stock_median_projection"]=baseline;stats["projection_ratio"]=height/max(.0001,baseline)
        require(height>=baseline*1.18,key+" framing not meaningfully nearer than stock")

def native_images(item):
    if item is None:return
    x,rows,path,key=item
    require(x["renderer"]=="forward_plus" and x["display"]!="headless",key+" not actual native Forward+")
    require(len(x["captures"])>=2,key+" fewer than two actual Skate frames")
    hashes=[]
    for name in ["ready.png"]+[q["file"] for q in x["captures"]]:
        try:
            raw=(path/name).read_bytes();hashes.append(hashlib.sha256(raw).hexdigest())
            with Image.open(path/name) as im:
                im.load()
                assert im.width>=1280 and im.height>=720
                st=ImageStat.Stat(im.convert("RGB"));assert max(st.stddev)>10 and max(st.mean)>20
            if name!="ready.png":
                c=next(q for q in x["captures"] if q["file"]==name)
                assert c["active"] and c["framed"] and c["sphere_clear"] and c["near_min_clearance_m"]>=.05 and c["ground_ray_hits"]>=4
                assert c["sphere_envelope_framed"] and c["physical_cylinder_framed"]
        except Exception as e:errors.append(key+" unqualified decoded actual frame "+name+": "+str(e))
    require(len(set(hashes))==len(hashes),key+" duplicate decoded frame files")
    reports[key]["frame_sha256"]=hashes

career={}
for h in HEADINGS:
    for arm in ("stock","positive","negative"):
        career[arm,h]=load(f"career-{arm}-h{h}",arm,"career",0,"child_bike",h,False)
    physical_parity(career["stock",h],career["negative",h],f"explicit-negative h{h}",camera=True)
    physical_parity(career["stock",h],career["positive",h],f"camera-only h{h}")
    positive_metrics(career["positive",h],career["stock",h])
 
# Actual option default/explicit negative and non-handheld independence.
standoff_off=load("career-standoff-off-h0","positive","career",0,"child_bike",0,False,"stock")
standoff_negative=load("career-standoff-negative-h0","positive","career",0,"child_bike",0,False,"negative")
legacy_standoff_off=load("career-legacy-standoff-off-h0","stock","career",0,"child_bike",0,False,"stock")
physical_parity(standoff_off,standoff_negative,"explicit-negative standoff",camera=True)
physical_parity(legacy_standoff_off,career["stock",0],"standoff must not affect legacy non-handheld",camera=True)
physical_parity(standoff_off,career["positive",0],"common standoff camera-only")
positive_metrics(standoff_off);positive_metrics(standoff_negative)

def pair_metrics(child,giant,label):
    if child is None or giant is None:return
    cx=child[0];gx=giant[0];cs=reports[child[3]];gs=reports[giant[3]]
    if "median_ground_eye_m" not in cs or "median_ground_eye_m" not in gs:return
    require(delta(cx["site"]["site_actual"],gx["site"]["site_actual"])<.20,label+" size arms did not share actual validated map site")
    require(abs((cx["ready"]["heading_deg"]-gx["ready"]["heading_deg"]+180)%360-180)<=2,label+" size arms did not share legal heading")
    require(gx["ready"]["radius_m"]>cx["ready"]["radius_m"]*5,label+" physical tire scale contrast missing")
    require(abs(cx["ready"]["eye_m"]-gx["ready"]["eye_m"])<=.25,label+" READY camera height changed with tire radius")
    require(abs(cs["median_ground_eye_m"]-gs["median_ground_eye_m"])<=.20,label+" live Skate eye height changed with tire radius")
    require(gx["ready"]["pitch_deg"]>=cx["ready"]["pitch_deg"]+8,label+" giant READY pitch does not look meaningfully upward")
    require(gs["median_projected_sphere_height_fraction"]>=cs["median_projected_sphere_height_fraction"]*3 and gs["median_physical_cylinder_height_fraction"]>=cs["median_physical_cylinder_height_fraction"]*3,label+" giant size not visibly distinct")
    reports[label]={"site":cx["site"]["site_actual"],"child_eye_m":cs["median_ground_eye_m"],"giant_eye_m":gs["median_ground_eye_m"],"ready_pitch_child":cx["ready"]["pitch_deg"],"ready_pitch_giant":gx["ready"]["pitch_deg"],"projected_size_ratio":gs["median_projected_sphere_height_fraction"]/max(.0001,cs["median_projected_sphere_height_fraction"]),"cylinder_ratio":gs["median_physical_cylinder_height_fraction"]/max(.0001,cs["median_physical_cylinder_height_fraction"])}

# Actual full ten-second Ireland Free pair reaches the observed giant
# low-speed reversal that the shorter native capture cannot prove.
long_free={}
for tire in TIRES:
    item=load(f"free-headless-s0-{tire}-positive","positive","free",0,tire,0,False)
    long_free[tire]=item;positive_metrics(item)
pair_metrics(long_free["child_bike"],long_free["ultra_mining_truck"],"size_pair_headless_s0")

# All 15 actual catalog tire sizes, including the two previously clipped
# intermediate carcasses at two additional predeclared natural headings.
catalog_rows={}
for tire,(rad,width) in CATALOG.items():
    for h in (0,)+EXTRA_HEADINGS.get(tire,()):
        key=f"free-headless-s0-{tire}-positive" if tire in TIRES and h==0 else f"free-catalog-s0-{tire}-h{h}"
        item=load(key,"positive","free",0,tire,h,False)
        positive_metrics(item)
        if item is None:continue
        x,rows,path,key=item
        require(abs(x["ready"]["radius_m"]-rad)<.001 and all(abs(r["physical_cylinder_radius_m"]-rad)<.001 and abs(r["physical_cylinder_width_m"]-width)<.001 for r in rows),key+" actual cylinder dimensions differ from pinned catalog")
        require(all(0<=r["physical_cylinder_axis_to_eye_absdot"]<=1.00001 and abs(norm(r["physical_cylinder_axis"])-1)<.001 for r in rows),key+" actual cylinder orientation invalid")
        require(all(not r["physical_cylinder_framed"] or (min(r["physical_cylinder_bbox_uv"][:2])>=-.0001 and max(r["physical_cylinder_bbox_uv"][2:])<=1.0001) for r in rows),key+" actual projected boundary contradicts whole cylinder witness")
        dots=[r["physical_cylinder_axis_to_eye_absdot"] for r in rows]
        reports[key]["physical_axis_to_eye_absdot_range"]=[min(dots),max(dots)]
        reports[key]["actual_physical_cylinder_dimensions_m"]=[rad,width]
        catalog_rows[tire,h]=reports[key]
eyes=[v["median_ground_eye_m"] for v in catalog_rows.values() if "median_ground_eye_m" in v]
require(len(eyes)==19 and max(eyes)-min(eyes)<=.20,"all 15 actual catalog sizes must maintain the same physical camera eye height")
for tire in EXTRA_HEADINGS:
    if all((tire,h) in catalog_rows for h in (-45,0,45)):
        dots=[catalog_rows[tire,h]["physical_axis_to_eye_absdot_range"] for h in (-45,0,45)]
        amin=min(q[0] for q in dots);amax=max(q[1] for q in dots)
        require(amin<=.20 and amax>=.80,f"{tire} actual physical cylinder did not cover both edge-on and face-on viewing orientations")
        reports[f"orientation_stress_{tire}"]={"actual_heading_offsets_deg":[-45,0,45],"actual_axis_to_eye_absdot_range":[amin,amax]}
if not a.career_only:
    native_career=load("native-career-positive-h0","positive","career",0,"child_bike",0,True)
    positive_metrics(native_career);native_images(native_career)
    free={}
    for stage in STAGES:
        for tire in TIRES:
            item=load(f"free-s{stage}-{tire}-positive","positive","free",stage,tire,0,True)
            free[stage,tire]=item;positive_metrics(item);native_images(item)
        pair_metrics(free[stage,"child_bike"],free[stage,"ultra_mining_truck"],f"size_pair_native_s{stage}")

out={"source":a.source,"career_only":a.career_only,"strict_pass":not errors,"errors":errors,"reports":reports,"editorial_accepted":False,"physical_user_gpu_qualified":False}
(a.raw/("career-verification.json" if a.career_only else "full-verification.json")).write_text(json.dumps(out,indent=2))
print(json.dumps(out))
sys.exit(int(bool(errors)))
