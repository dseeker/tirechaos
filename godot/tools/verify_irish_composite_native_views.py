#!/usr/bin/env python3
"""Independent actual native Irish comparison: no art acceptance or GPU claim."""
from __future__ import annotations
import hashlib,json,math,pathlib,re,sys
from PIL import Image,ImageChops,ImageStat
ROOT=pathlib.Path(sys.argv[1])
SOURCE=sys.argv[2]
ARMS=("positive","matched-art-off","stock")
IDS={
"irish_starter_terrain_review","irish_starter_playfield","irish_yielding_props_review","first_career_impact_feedback","irish_starter_hard_clearance","irish_rolling_meadows","skate_handheld_review","irish_living_meadow","irish_opening_habitat_review","irish_meadow_daylight_review","irish_meadow_natural_banks","irish_meadow_render_lod_review","irish_meadow_water_art","irish_lush_pasture","irish_habitat_mosaic","irish_meadow_distance_habitat_review","irish_starter_source_props","irish_starter_flat_cartons","irish_starter_ramp_shoulders","irish_far_geomorphology","irish_broad_field_habitat","irish_pasture_render_detail","irish_meadow_afternoon_review"}
ART_IDS={"irish_living_meadow","irish_opening_habitat_review","irish_meadow_daylight_review","irish_meadow_water_art","irish_lush_pasture","irish_habitat_mosaic","irish_meadow_distance_habitat_review","irish_broad_field_habitat","irish_pasture_render_detail","irish_meadow_afternoon_review"}
errors=[]; reports={}; views={}; imgs={}
def check(ok,label):
    if not ok: errors.append(label)
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def finite(v):
    return isinstance(v,list) and len(v)==3 and all(isinstance(x,(int,float)) and math.isfinite(x) for x in v)
def dist(a,b):return math.dist(a,b)
def scalar(v):return isinstance(v,(int,float)) and math.isfinite(v)
for arm in ARMS:
    try:
        p=ROOT/arm; v=json.loads((p/"views.json").read_text()); views[arm]=v
        check((p/"native.exit").read_text().strip()=="0",arm+" actual native exit")
        log=(p/"native.log").read_text(errors="replace")
        check(not re.search(r"SCRIPT ERROR:|Shader compilation failed|shader error|Parse Error:|Compile Error:|^FAIL ",log,re.M|re.I),arm+" runtime/shader error")
        check(v["source_sha"]==SOURCE and v["arm"]==arm,arm+" source/arm identity")
        check(v["renderer"]=="forward_plus" and v["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",v["adapter"],re.I),arm+" actual software Vulkan adapter")
        engine=v["engine"]
        check(engine["major"]==4 and engine["minor"]==8 and engine["status"]=="stable",arm+" actual Godot4.8 stable")
        check(v["taa"] is True and v["msaa"]==1 and abs(v["scale"]-1)<1e-6,arm+" native full-resolution TAA/MSAA2x quality")
        check(v["profile"]=="res://scripts/irish_regional_terrain.gd",arm+" actual ordinary authored Ireland")
        check(bool(v["actual_meadow_water"])==(arm!="stock"),arm+" actual geometry water backend")
        if arm!="stock":
            check(bool(v["water_art"]) and all(bool(x)==(arm=="positive") for x in v["water_art"]),arm+" active physical water surfaces art choice")
        state=v["feature_state"]
        wanted=IDS if arm=="positive" else IDS-ART_IDS if arm=="matched-art-off" else set()
        for key in IDS:
            f=state.get(key,{})
            check(f.get("runtime_effective")== (key in wanted),arm+" actual feature "+key)
            check(f.get("saved") is False,arm+" fresh unsaved feature "+key)
        if arm=="positive":
            check(v["source_reference_sha256"]=="","positive no borrowed poses")
        else:
            check(v["source_reference_sha256"]==digest(ROOT/"positive"/"views.json"),arm+" exact immutable positive reference")
        rows=v["rows"]
        check(len(rows)==16,arm+" 16 native views")
        check(rows[0]["name"]=="00-actual-ready" and rows[0]["inspection_only"] is False,arm+" actual ordinary READY only")
        check(all(r["inspection_only"] is True for r in rows[1:]),arm+" all other frames labeled inspection")
        check(len({r["name"] for r in rows})==16,arm+" distinct actual view names")
        initial=rows[0]["tire_position"]; check(finite(initial),arm+" actual tire start")
        item=[]
        for r in rows:
            name=r["name"]; path=p/r["path"]
            check(path.parent==p and path.is_file(),arm+"/"+name+" actual PNG path")
            check(digest(path)==r["sha256"],arm+"/"+name+" original PNG digest")
            im=Image.open(path); im.load(); im=im.convert("RGB")
            check(im.size==(1280,720) and (r["width"],r["height"])==(1280,720),arm+"/"+name+" decoded native full pixel frame")
            extrema=im.getextrema()
            check(any(hi-lo>25 for lo,hi in extrema),arm+"/"+name+" real nonblank image")
            imgs[(arm,name)]=im
            check(r["score"]==0 and r["hits"]==0 and r["tire_position"]==initial,arm+"/"+name+" no gameplay state mutation")
            check(all(finite(r[k]) for k in ("anchor","eye","focus","normal","tire_position")) and all(finite(x) for x in r["basis"]),arm+"/"+name+" finite actual pose/terrain")
            check(all(scalar(r[k]) for k in ("ground_height_m","ground_surface_fx_height_m","eye_clearance_m","focus_clearance_m","fov")),arm+"/"+name+" finite actual heights")
            check(r["eye_clearance_m"]>.15,arm+"/"+name+" actual camera above surface")
            if r["inspection_only"]:
                check(abs(r["fov"]-65)<1e-5,arm+"/"+name+" fixed focal field")
                check(len(r["view_spec"])==6 and abs(r["anchor"][0]-r["view_spec"][1])<1e-4 and abs(r["anchor"][2]-r["view_spec"][2])<1e-4,arm+"/"+name+" exact geographic site")
            check(r["physical"]["body_count"]>0,arm+"/"+name+" actual scene collider inventory")
            ray=r["actual_collider_ray"]
            if ray.get("hit"): check(finite(ray["point"]) and finite(ray["normal"]) and bool(ray["collider"]),arm+"/"+name+" actual physical ray witness")
            h=r["habitat"]; ah=r["habitat_actual"]
            if arm=="positive":
                check(h.get("source_ok") is True and h.get("lush_pasture") is True,arm+"/"+name+" actual living source/pasture")
                broad=h.get("mosaic",{}).get("broad_field",{})
                check(broad.get("source_ok") is True and broad.get("allocated_far_plants",0)>0 and broad.get("whole_map_far_cells",0)>0,arm+"/"+name+" actual whole-map far source")
                check(ah.get("actual_multimesh_roots",0)>0 and ah.get("visible_multimesh_triangles",0)>0,arm+"/"+name+" actual rendered geometry inventory")
                check(ah.get("habitat_collision_descendants")==0 and h.get("physics_or_score_writes")==0 and broad.get("new_solid_trees")==0,arm+"/"+name+" visual-only habitat")
                check(ah.get("broad_actual_bad_swap")==0 and ah.get("broad_actual_far_root_mismatch")==0,arm+"/"+name+" actual far/live source root identity")
            item.append({"name":name,"eye":r["eye"],"focus":r["focus"],"clearance":r["eye_clearance_m"],"focus_clearance":r["focus_clearance_m"],"policy":r["pose_policy"],"terrain":r["ground_height_m"],"physical":r["physical"],"ray":ray,"habitat_actual":ah,"habitat_snapshot":h})
        reports[arm]={"source":v["source_sha"],"adapter":v["adapter"],"scale":v["scale"],"frames":item}
    except Exception as e:
        errors.append(arm+" malformed/missing actual evidence "+repr(e))
pairs=[]
if set(views)==set(ARMS):
    try:
        p=views["positive"]["rows"]; m=views["matched-art-off"]["rows"]; s=views["stock"]["rows"]
        check(len(p)==len(m)==len(s)==16,"all arms complete")
        check([r["name"] for r in p]==[r["name"] for r in m]==[r["name"] for r in s],"all arms identical named geography")
        for a,b,c in zip(p[1:],m[1:],s[1:]):
            n=a["name"]
            check(a["view_spec"]==b["view_spec"]==c["view_spec"],n+" exact same named geographic view spec")
            check(dist(a["eye"],b["eye"])<1e-4 and dist(a["focus"],b["focus"])<1e-4 and all(dist(x,y)<1e-4 for x,y in zip(a["basis"],b["basis"])) and abs(a["fov"]-b["fov"])<1e-5,n+" strictly identical matched art absolute view")
            check(abs(a["ground_height_m"]-b["ground_height_m"])<.002 and dist(a["anchor"],b["anchor"])<.002 and dist(a["normal"],b["normal"])<.002,n+" actual matched geometry")
            check(b["pose_policy"]=="reference-absolute" and b["reference_eye_delta_m"]<1e-4 and b["reference_focus_delta_m"]<1e-4,n+" matched absolute pose receipt")
            check(abs(a["eye"][0]-c["eye"][0])<1e-4 and abs(a["eye"][2]-c["eye"][2])<1e-4 and abs(a["focus"][0]-c["focus"][0])<1e-4 and abs(a["focus"][2]-c["focus"][2])<1e-4,n+" original stock same horizontal geography")
            check(c["pose_policy"] in ("reference-absolute","stock-relative-clearance"),n+" stock pose scope")
            if c["pose_policy"]=="reference-absolute":
                check(dist(a["eye"],c["eye"])<1e-4 and dist(a["focus"],c["focus"])<1e-4,n+" stock safe absolute pose")
            else:
                check(c["eye_clearance_m"]>=.34 and c["focus_clearance_m"]>=.19,n+" explicit stock relative safety")
            diff=ImageChops.difference(imgs[("positive",n)],imgs[("matched-art-off",n)])
            rms=ImageStat.Stat(diff).rms
            pairs.append({"name":n,"matched_pose_delta":dist(a["eye"],b["eye"]),"geometry_height_delta":a["ground_height_m"]-b["ground_height_m"],"stock_pose_policy":c["pose_policy"],"stock_eye_delta":dist(a["eye"],c["eye"]),"stock_ground_delta":a["ground_height_m"]-c["ground_height_m"],"matched_rgb_rms":rms})
        check(any(max(x["matched_rgb_rms"])>1 for x in pairs),"actual matched art renders differ")
    except Exception as e:
        errors.append("matched comparator malformed evidence "+repr(e))
out={"source":SOURCE,"actual_native_technical_pass":not errors,"physical_user_gpu_proven":False,"editorial_accepted":False,"actual_three_arm_views":reports,"matched_absolute_art_pairs":pairs,"errors":errors}
(ROOT/"independent-review.json").write_text(json.dumps(out,indent=2,allow_nan=False)+"\n")
print("ACTUAL NATIVE IRISH COMPOSITE VIEWS", "GREEN" if not errors else "RED", "with",len(pairs),"matched inspection pairs")
for e in errors:print(e)
sys.exit(1 if errors else 0)
