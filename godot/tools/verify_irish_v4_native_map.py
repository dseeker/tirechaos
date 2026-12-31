#!/usr/bin/env python3
"""Independent old-vs-new native map, not an editorial or physical GPU gate."""
import hashlib,json,math,pathlib,re,sys
from PIL import Image,ImageChops,ImageStat
R=pathlib.Path(sys.argv[1]); S=sys.argv[2]; REF="ec654aaa6ca037b5bd54cef90fb0330c619c4961"
expected=set(sys.argv[3].split(",")); expected_count=int(sys.argv[4])
errors=[]; reports=[]
def ck(ok,m):
    if not ok: errors.append(m)
def dig(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def finite(a):return isinstance(a,list) and len(a)==3 and all(isinstance(x,(int,float)) and math.isfinite(x) for x in a)
def image(p,r):
    q=p/r["path"]; ck(q.parent==p and q.is_file(),"original path "+str(q))
    ck(dig(q)==r["sha256"],"original image SHA "+str(q))
    im=Image.open(q);im.load();im=im.convert("RGB")
    ck(im.size==(1280,720) and (r["width"],r["height"])==(1280,720),"full pixel "+str(q))
    ck(any(hi-lo>25 for lo,hi in im.getextrema()),"not blank "+str(q))
    return im
try:
    p=R/"v4"; q=R/"positive"; v=json.loads((p/"views.json").read_text()); old=json.loads((q/"views.json").read_text())
    ck((p/"native.exit").read_text().strip()=="0","native actual exit")
    ck(not re.search(r"SCRIPT ERROR:|Shader compilation failed|shader error|Parse Error:|Compile Error:|^FAIL ",(p/"native.log").read_text(errors="replace"),re.M|re.I),"runtime clean")
    ck(v["source_sha"]==S and v["reference_source_sha"]==REF and v["arm"]=="v4","current source identity")
    ck(old["source_sha"]==REF and old["arm"]=="positive","historical exact source")
    ck(v["source_reference_sha256"]==dig(q/"views.json"),"immutable prior raw views")
    ck(v["renderer"]=="forward_plus" and v["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",v["adapter"],re.I),"actual CPU Vulkan")
    en=v["engine"];ck(en["major"]==4 and en["minor"]==8 and en["status"]=="stable","actual Godot4.8 stable")
    ck(v["taa"] is True and v["msaa"]==1 and abs(v["scale"]-1)<1e-6,"native full quality TAA/MSAA2x")
    ck(v["profile"]=="res://scripts/irish_regional_terrain.gd" and v["actual_meadow_water"] and v["water_art"] and all(v["water_art"]),"actual Irish profile and water art")
    fs=v["feature_state"];ck(len(fs)==expected_count,f"all {expected_count} registry definitions")
    for k in expected:ck(fs.get(k,{}).get("runtime_effective") is True and fs.get(k,{}).get("saved") is False and fs.get(k,{}).get("cli_locked") is True,"actual fresh positive feature "+k)
    for k in ("irish_meadow_afternoon_review","impact_physics_clock_review"):
        ck(fs.get(k,{}).get("runtime_effective") is False and fs.get(k,{}).get("saved") is False and fs.get(k,{}).get("cli_locked") is True,"actual explicit negative "+k)
    rows=v["rows"]; prior=old["rows"]
    ck(len(rows)==len(prior)==16 and len({r["name"] for r in rows})==16,"16 distinct matched geographic views")
    initial=rows[0]["tire_position"]
    for i,(r,o) in enumerate(zip(rows,prior)):
        n=r["name"];ck(n==o["name"],"same reference name "+n)
        a=image(p,r);b=image(q,o);diff=ImageStat.Stat(ImageChops.difference(a,b)).mean
        ck(r["inspection_only"]==(i!=0) and r["score"]==0 and r["hits"]==0 and r["tire_position"]==initial,"unchanged ready state "+n)
        ck(all(finite(r[k]) for k in ("anchor","eye","focus","normal","tire_position")) and all(finite(x) for x in r["basis"]),"finite pose "+n)
        ck(r["eye_clearance_m"]>.15 and r["physical"]["body_count"]>0,"camera physically above ground + body inventory "+n)
        if i:
            ck(r["view_spec"]==o["view_spec"] and abs(r["fov"]-65)<1e-5,"fixed geographic site/FOV "+n)
            ck(all(abs(r[k][j]-o[k][j])<1e-4 for k in ("eye","focus","anchor") for j in (0,2)),"horizontal pose preserved "+n)
            de=math.dist(r["eye"],o["eye"]);df=math.dist(r["focus"],o["focus"])
            ck(abs(de-r["reference_eye_delta_m"])<1e-4 and abs(df-r["reference_focus_delta_m"])<1e-4,"physical delta matches "+n)
            ck(r["pose_policy"]==("prior-source-absolute" if max(de,df)<1e-4 else "new-source-relative-clearance"),"pose policy honest "+n)
        else:ck(n=="00-actual-ready" and r["pose_policy"]=="actual-game-ready","actual ordinary unmodified READY")
        c=r["components"];g=c["grass"];w=c["woodland"];opw=c["opw"]
        ck(c["opw_active"] and opw["count"]==5 and opw["posts"]==134000,"actual OPW 5 resources 134k posts "+n)
        ck(c["rolling"] and c["natural_banks"] and c["pool_riffle"] and c["pond_sites"]>0,"actual physical rolling/natural pools "+n)
        ck(c["wetbed"] and "wetbed" in c["ground_shader"],"actual bound wetbed shader "+n)
        ck(g["source_ok"] and g["actual_height_sample_error_m"]<=.002 and g["submitted_blades"]>=0 and g["mask_excluded_wet"]>0 and g["physics_or_score_writes"]==0,"actual OpenGrass engine/height/mask "+n)
        if i==0:ck(g["submitted_blades"]>0,"actual READY source grass visible submission")
        ck(w["source_ok"] and w["registered"]==48 and w["groves"]==8 and w["physics_or_score_writes"]==0 and c["woodland_actual_bodies"]==48 and c["woodland_active_shapes"]>=48 and all(x["actual_registered"] for x in w["roots"]),"actual physical wood 48 registered and shapes "+n)
        ck(len(c["wildlife"])==32 and len({x["id"] for x in c["wildlife"]})==32,"actual physical 32 distinct grazing targets "+n)
        if i==0:ck(c["wet_animals"]==0,"all actual habitat wildlife dry at READY")
        ck(not c["afternoon"] and not c["impact_clock"] and c["skate_handheld"] and c["skate_standoff"] and abs(c["ordinary_skate_mount_m"]-2.35)<1e-4,"actual selected camera/sky and stock clock "+n)
        h=r["habitat"];ah=r["habitat_actual"]
        ck(h["source_ok"] and h["lush_pasture"],"actual source habitat "+n)
        broad=h["mosaic"]["broad_field"]
        ck(broad["dense_corridors"] and broad["allocated_dense_connected_roots"]>0 and broad["allocated_dense_bank_roots"]>0,"actual connected source corridors and banks "+n)
        ck(ah.get("actual_wet_roots")==0 and ah.get("actual_bad_seating")==0,"actual checked legacy habitat roots dry/seated "+n)
        ck(ah.get("broad_actual_bad_swap")==0 and ah.get("broad_actual_far_root_mismatch")==0 and ah.get("habitat_collision_descendants")==0,"actual far-to-near root/visibility integrity; separate physical woodland "+n)
        reports.append({"name":n,"old_eye":o["eye"],"new_eye":r["eye"],"terrain_eye_delta_m":r["ground_height_m"]-o["ground_height_m"],"pose_policy":r["pose_policy"],"rgb_mean_abs_diff":diff,"old_bodies":o["physical"]["body_count"],"new_bodies":r["physical"]["body_count"],"open_grass_blades":g["submitted_blades"],"wet_animals":c["wet_animals"],"habitat":h,"actual_habitat":ah})
except Exception as exc:
    errors.append(type(exc).__name__+": "+str(exc))
out={"source":S,"prior_source":REF,"actual_comparison":reports,"errors":errors,"editorial_status":"NOT RATED; independent visual review required; no physical GPU claim"}
(R/"verification.json").write_text(json.dumps(out,indent=2,sort_keys=True))
print(json.dumps({"views":len(reports),"errors":errors,"editorial_status":out["editorial_status"]},indent=2))
sys.exit(bool(errors))

