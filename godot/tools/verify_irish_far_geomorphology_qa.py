import json, math, hashlib, pathlib, sys
from PIL import Image, ImageChops, ImageStat

SITE_NAMES=("west_flank_340","east_flank_340","west_flank_620","east_flank_620","lower_west","lower_center","lower_east","far_west","far_center","far_east")
HEADINGS=(25,-25,25,-25,25,0,-25,155,180,-155)
def check(ok,label):
    if not ok: raise ValueError(label)
def read_json(p): return json.loads(p.read_text())
def valid_vec(v): return len(v)==3 and all(math.isfinite(x) for x in v)
def near(a,b,t=.0002): return abs(a-b)<=t
def meaningful(path,excursion): return path>=10. and excursion>=5.
def seat_valid(placement,start,expected):
    return valid_vec(placement) and valid_vec(start) and math.isfinite(expected) and placement[0]==start[0] and placement[2]==start[2] and abs(start[1]-expected)<.00005
def motion_valid(a,b,dt):
    return dt>0 and math.dist(a["position"],b["position"])<=(max(math.hypot(*a["velocity"]),math.hypot(*b["velocity"]))+25.)*dt+1.
def negative_controls():
    # Keep objective meaning: genuine cumulative path plus actually
    # visited radius, not just endpoint on a natural looping route.
    check(not meaningful(0.,0.) and not meaningful(12.,0.) and not meaningful(2.,6.),"stationary/false path or too little path rejected")
    check(meaningful(68.33,32.424),"genuine looping route can be meaningful")
    check(seat_valid([1.,2.,3.],[1.,2.002,3.],2.002),"actual source-derived vertical reseat accepted")
    check(not seat_valid([1.,2.,3.],[1.01,2.002,3.],2.002) and not seat_valid([1.,2.,3.],[1.,2.01,3.],2.002),"invalid horizontal or non-source seat rejected")
    a={"position":[0.,0.,0.],"velocity":[12.,0.,0.]}
    b={"position":[100.,0.,0.],"velocity":[12.,0.,0.]}
    check(not motion_valid(a,b,.1),"teleported sample rejected")
def arm_route(root,source,arm,site):
    d=root/f"route-{arm}"/f"site{site}"
    r=read_json(d/"far-route.json")
    trace=[json.loads(line) for line in (d/"trace.jsonl").read_text().splitlines() if line.strip()]
    check(r["source_sha"]==source and r["arm"]==arm and r["site"]==site and r["site_name"]==SITE_NAMES[site] and r["far_active"] is (arm=="positive"),f"{arm}/{site} exact source and flag")
    check(r["cache_posts"]==(21901 if arm=="positive" else 0),f"{arm}/{site} exact startup source-cache presence")
    check(r["checks"]>=13 and r["failures"]==0 and r["save_before"]==r["save_after"]=="absent" and r["finite"],f"{arm}/{site} actual QA and untouched save")
    check(r["aim_deg"]==HEADINGS[site] and r["legal_power_mps"]==12. and meaningful(r["path_m"],r["max_excursion_m"]),f"{arm}/{site} meaningful real motion")
    placements=[x for x in trace if x["event"]=="exploration_placement"]
    launches=[x for x in trace if x["event"]=="launch"]
    check(len(placements)==1 and placements[0]["data"]["career_recorded"] is False and placements[0]["data"]["tire_id"]=="child_bike",f"{arm}/{site} legal map placement")
    check(r["placement_position"]==placements[0]["data"]["position"] and r["seat_xz_exact"] and r["seat_exact"] and seat_valid(r["placement_position"],r["start_position"],r["expected_seat_y"]),f"{arm}/{site} actual legal placement and exact ordinary post-aim source seat")
    check(near(r["seat_adjustment_m"],r["start_position"][1]-r["placement_position"][1],.000001),f"{arm}/{site} actual vertical-only seat readback")
    check(len(launches)==1 and launches[0]["data"]["career_tire_id"]=="child_bike" and near(launches[0]["data"]["speed"],12.,.02),f"{arm}/{site} one ordinary launch")
    actual_aim=launches[0]["data"]["aim"]
    check(abs(math.atan2(math.sin(actual_aim-math.radians(HEADINGS[site])),math.cos(actual_aim-math.radians(HEADINGS[site]))))<.035,f"{arm}/{site} exact launch heading")
    check(trace[0]["event"]=="session_start" and trace[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(trace)),f"{arm}/{site} complete ordered raw trace")
    rows=r["observations"];end=r["steps"];hz=r["physics_hz"]
    check(hz==120 and r["max_steps"]==2400 and 1<=end<=2400 and rows[0]["step"]==0 and rows[-1]["step"]==end and rows[-1]["state"]==r["state"],f"{arm}/{site} actual full sampled solver window")
    check([x["step"] for x in rows]==list(range(0,end+1,12))+([] if end%12==0 else [end]),f"{arm}/{site} exact ordered solver samples")
    check(rows[0]["position"]==r["start_position"] and near(math.hypot(*rows[0]["velocity"]),12.,.02),f"{arm}/{site} actual launch start and velocity")
    check(math.hypot(r["start_position"][0]-r["actual_placement"]["x"],r["start_position"][2]-r["actual_placement"]["z"])<.2,f"{arm}/{site} legal physical placement preserved")
    check(math.hypot(r["actual_placement"]["x"]-r["requested_xz"][0],r["actual_placement"]["z"]-r["requested_xz"][1])<=23.,f"{arm}/{site} selected local region")
    terminal=[x for x in trace if x["event"]=="run_complete"]
    check(len(terminal)<=1 and all(x["state"]=="RUNNING" for x in rows[:-1]),f"{arm}/{site} no restart or second run")
    if r["state"]=="RUNNING":check(end==2400 and not terminal,f"{arm}/{site} full 20s without premature stop")
    else:
        check(r["state"]=="RESULTS" and len(terminal)==1,f"{arm}/{site} actual natural terminal")
        t=terminal[0]["data"]
        check(t["reason"] in ("OUT OF MAP","RUN COMPLETE") and t["final_motion"]["outside_map"] is (t["reason"]=="OUT OF MAP"),f"{arm}/{site} legitimate rest/boundary result")
    qualified=[];errors=[];up=down=switches=0;last=0;summed=0.
    for i,x in enumerate(rows):
        check(all(valid_vec(x[k]) for k in ("position","velocity","angular")) and near(x["solver_s"],x["step"]/hz),f"{arm}/{site} finite real solver sample")
        check(near(x["horizontal_mps"],math.hypot(x["velocity"][0],x["velocity"][2]),.002),f"{arm}/{site} actual raw velocity norm")
        if i:
            a=rows[i-1];dt=x["solver_s"]-a["solver_s"];dist=math.dist(x["position"],a["position"]);summed+=dist
            check(0<=x["game_s"]-a["game_s"]<=dt+.025 and motion_valid(a,x,dt),f"{arm}/{site} no time or motion discontinuity")
        n=x["physical_normal"]
        if x["physical_ground_y"] is not None:
            check(valid_vec(n) and n[1]>.01 and near(math.hypot(*n),1.,.002),f"{arm}/{site} actual ground collider normal")
            errors.append(abs(x["physical_ground_y"]-x["profile_ground_y"]))
            if x["horizontal_mps"]>.15:
                grade=-(n[0]*x["velocity"][0]+n[2]*x["velocity"][2])/(x["horizontal_mps"]*n[1])
                check(near(grade,x["physical_grade_along_travel"],.0003),f"{arm}/{site} actual signed grade")
                if x["supported"] and x["horizontal_mps"]>.5:
                    qualified.append(x)
                    sign=1 if grade>.04 else -1 if grade<-.04 else 0
                    if sign and last and sign!=last:switches+=1
                    if sign:last=sign
            else:check(x["physical_grade_along_travel"] is None,f"{arm}/{site} stationary grade absent")
        else:check(n is None and x["physical_grade_along_travel"] is None,f"{arm}/{site} no manufactured ray")
    excursion=max(math.hypot(x["position"][0]-r["start_position"][0],x["position"][2]-r["start_position"][2]) for x in rows)
    terminal_displacement=math.hypot(rows[-1]["position"][0]-r["start_position"][0],rows[-1]["position"][2]-r["start_position"][2])
    check(near(r["max_excursion_m"],excursion,.002) and near(r["displacement_m"],terminal_displacement,.002) and meaningful(summed,excursion),f"{arm}/{site} independently reconstructed actual cumulative path, excursion and terminal displacement")
    check(qualified and errors and min(errors)<.03,f"{arm}/{site} actual supported terrain and source parity")
    for a,b in zip(qualified,qualified[1:]):
        if b["step"]-a["step"]!=12 or a["score"]!=b["score"] or a["surface"]!=b["surface"]:continue
        delta=b["horizontal_mps"]-a["horizontal_mps"]
        if a["physical_grade_along_travel"]>.04 and b["physical_grade_along_travel"]>.04 and delta<-.02:up+=1
        if a["physical_grade_along_travel"]<-.04 and b["physical_grade_along_travel"]<-.04 and delta>.02:down+=1
    return {"site":site,"site_name":r["site_name"],"placement":r["actual_placement"],"start":r["start_position"],"end":rows[-1]["position"],"steps":end,"path_m":r["path_m"],"sampled_path_m":summed,"displacement_m":r["displacement_m"],"max_excursion_m":excursion,"seat_adjustment_m":r["seat_adjustment_m"],"state":r["state"],"actual_ground_rays":len(errors),"qualified_supported_rows":len(qualified),"signed_grade_switches":switches,"observed_uphill_decelerations":up,"observed_downhill_accelerations":down,"ground_error_m_max":max(errors)}
def matched_views(root,source):
    arms=[]
    for arm in ("negative","positive"):
        d=root/f"views-{arm}";r=read_json(d/"far-views.json")
        check(r["source_sha"]==source and r["arm"]==arm and r["far_active"] is (arm=="positive") and r["source_cache_posts"]==(21901 if arm=="positive" else 0),f"{arm} exact native source, flag and cache")
        check(r["renderer"]=="forward_plus" and r["display_driver"].lower()=="x11" and r["actual_lod"]["actual_uploaded_tiles"]==54,f"{arm} actual native terrain and LOD")
        check(len(r["rows"])==11 and not r["rows"][0]["inspection_only"] and r["rows"][0]["name"]=="00-actual-ready",f"{arm} ordinary READY and ten diagnostic views")
        for i,row in enumerate(r["rows"]):
            if i:check(row["inspection_only"] and row["name"]==f"{i:02d}-{SITE_NAMES[i-1]}" and row["camera_clearance_m"]>10.,f"{arm} actual labeled diagnostic and camera clearance")
            p=d/row["path"];im=Image.open(p).convert("RGB")
            check(im.size==(1280,720) and hashlib.sha256(p.read_bytes()).hexdigest()==row["sha256"] and max(im.getextrema()[0])-min(im.getextrema()[0])>25,f"{arm} original decoded native PNG")
            check(row["score"]==0 and row["hits"]==0 and row["tire_position"]==r["rows"][0]["tire_position"],f"{arm} no tire or score mutation")
        arms.append((d,r))
    (d0,a),(d1,b)=arms
    reports=[]
    for i,(r0,r1) in enumerate(zip(a["rows"],b["rows"])):
        check(r0["name"]==r1["name"],"matched actual native view name")
        if i:
            for field in ("camera_eye","camera_focus","camera_rotation"):
                check(math.dist(r0[field],r1[field])<.0002,"strict same absolute actual inspection camera")
            check(near(r0["fov"],r1["fov"],.0001),"actual matched camera FOV")
        im0=Image.open(d0/r0["path"]).convert("RGB");im1=Image.open(d1/r1["path"]).convert("RGB")
        dif=ImageChops.difference(im0,im1);mean=ImageStat.Stat(dif).mean
        reports.append({"name":r0["name"],"inspection_only":bool(i),"mean_absolute_rgb_diff":mean,"baseline_anchor_y":r0["anchor"][1],"candidate_anchor_y":r1["anchor"][1],"actual_matched_eye":r0["camera_eye"],"original_baseline_sha256":r0["sha256"],"original_candidate_sha256":r1["sha256"]})
    return reports
if __name__=="__main__":
    root=pathlib.Path(sys.argv[1]);source=sys.argv[2]
    negative_controls()
    arms={arm:[arm_route(root,source,arm,i) for i in range(10)] for arm in ("negative","positive")}
    pairs=[]
    for a,b in zip(arms["negative"],arms["positive"]):
        matched=a["placement"]==b["placement"]
        end_delta=math.hypot(a["end"][0]-b["end"][0],a["end"][2]-b["end"][2])
        pairs.append({"site":a["site"],"site_name":a["site_name"],"exact_same_actual_xz":matched,"endpoint_horizontal_delta_m":end_delta,"baseline_path_m":a["path_m"],"candidate_path_m":b["path_m"]})
    check(sum(p["exact_same_actual_xz"] for p in pairs)>=6,"at least six identical legal geographic starts across arms")
    check(sum(p["exact_same_actual_xz"] and p["endpoint_horizontal_delta_m"]>1. for p in pairs)>=3,"actual same-start trajectory variation in three different sectors")
    views=matched_views(root,source)
    out={"source_sha":source,"qualified_real_routes":20,"negative_controls":"stationary, teleport, invalid reseat rejected","arms":arms,"pairs":pairs,"native_actual_cpu_vulkan":True,"native_matched_inspection_views":views,"editorial_accepted":False,"physical_user_gpu_verified":False,"grade_response_causality_isolated":False}
    (root/"far-independent.json").write_text(json.dumps(out,indent=2)+"\n")
    print(json.dumps(out))
