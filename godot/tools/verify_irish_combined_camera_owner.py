#!/usr/bin/env python3
"""Actual combined READY same rig, fixed-space/camera owner, independent real render view geometry and unmodified raw order."""
import argparse,hashlib,json,math,pathlib,re,struct,sys
from verify_fragment_contact_sidecar import verify_rows,decode as decode_rows
PHYSICAL=("position","orientation","velocity","angular","sleeping","state","game_s","score","hits","scale","active_step","skips")
def need(ok,msg):
    if not ok:raise ValueError(msg)
def read_one(p,prefix):
    a=[json.loads(l.split(prefix,1)[1]) for l in p.read_text(errors="replace").splitlines() if l.startswith(prefix)]
    need(len(a)==1,"one actual driver receipt")
    return a[0]
def normalized_trace(trace):
    names={};bytype={};n=[]
    launch=next(x for x in trace if x["event"]=="launch")["physics_tick"]
    for row in trace:
        d=row["data"].copy();event=row["event"]
        if event in ("regional_upland_layout","regional_upland_stream"):
            for k in ("activation_max_ms","setup_ms"):d.pop(k,None)
        for k in ("body","source_actor"):
            value=d.get(k)
            if not isinstance(value,str):continue
            m=re.fullmatch(r"@([^@]+)@([0-9]+)",value)
            if m:
                typ=m.group(1)
                if value not in names:
                    bytype[typ]=bytype.get(typ,0)+1;names[value]=f"@{typ}@anonymous-{bytype[typ]}"
                d[k]=names[value]
        n.append({"event":event,"relative_physics_tick":row["physics_tick"]-launch,"trial":row["trial"],"data":d})
    return n,bytype



def quaternion(b):
    # Godot Basis vectors are columns. Camera transforms are rigid.
    m=[[b[j][i] for j in range(3)] for i in range(3)]
    tr=m[0][0]+m[1][1]+m[2][2]
    if tr>0:
        s=math.sqrt(tr+1)*2;q=(.25*s,(m[2][1]-m[1][2])/s,(m[0][2]-m[2][0])/s,(m[1][0]-m[0][1])/s)
    elif m[0][0]>m[1][1] and m[0][0]>m[2][2]:
        s=math.sqrt(1+m[0][0]-m[1][1]-m[2][2])*2;q=((m[2][1]-m[1][2])/s,.25*s,(m[0][1]+m[1][0])/s,(m[0][2]+m[2][0])/s)
    elif m[1][1]>m[2][2]:
        s=math.sqrt(1+m[1][1]-m[0][0]-m[2][2])*2;q=((m[0][2]-m[2][0])/s,(m[0][1]+m[1][0])/s,.25*s,(m[1][2]+m[2][1])/s)
    else:
        s=math.sqrt(1+m[2][2]-m[0][0]-m[1][1])*2;q=((m[1][0]-m[0][1])/s,(m[0][2]+m[2][0])/s,(m[1][2]+m[2][1])/s,.25*s)
    n=math.sqrt(sum(v*v for v in q));return tuple(v/n for v in q)
def slerp(a,b,t):
    dot=sum(x*y for x,y in zip(a,b))
    if dot<0:b=tuple(-v for v in b);dot=-dot
    dot=max(-1,min(1,dot))
    if dot>.9995:q=tuple((1-t)*x+t*y for x,y in zip(a,b))
    else:
        angle=math.acos(dot);den=math.sin(angle);q=tuple((math.sin((1-t)*angle)*x+math.sin(t*angle)*y)/den for x,y in zip(a,b))
    n=math.sqrt(sum(v*v for v in q));return tuple(v/n for v in q)
def render_rows(p,owner_rows,require_handheld):
    rows=decode_rows(p)
    need(rows and rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end","complete raw actual render session")
    raw=rows[1:-1]
    need(len(raw)==rows[-1]["actual_render_count"] and all(r["event"]=="actual_camera_render" and r["render_ordinal"]==i+1 for i,r in enumerate(raw)),"exact original render order/count")
    need(all(a["actual_engine_process_frame"]<b["actual_engine_process_frame"] and a["actual_monotonic_usec"]<=b["actual_monotonic_usec"] and a["actual_rig_tick"]<=b["actual_rig_tick"] for a,b in zip(raw,raw[1:])),"actual raw process/physics cadence monotonic")
    owner={(r["actual_pose_epoch"],r["actual_absolute_rig_tick"]):r for r in owner_rows}
    matched=0;safe=0;fallback=0;max_pos=0.;max_rot=0.;max_focal=0.
    for r in raw:
        t=r["actual_applied_interpolation_fraction"];request=r["actual_interpolation_fraction"]
        need(0<=t<=1 and 0<=request<=1 and r["actual_render_current"] and not r["actual_owner_current"],"actual current render-only camera and bounded fraction")
        need(t==1 if r["actual_render_safety_fallback"] else t==request,"actual fallback applies only current authoritative pose")
        a=r["actual_previous_rig_transform"];b=r["actual_current_rig_transform"];c=r["actual_render_transform"]
        expect=[x+(y-x)*t for x,y in zip(a[3],b[3])]
        pos=math.dist(expect,c[3]);max_pos=max(max_pos,pos)
        qa,qb,qc=map(quaternion,(a[:3],b[:3],c[:3]));q=slerp(qa,qb,t)
        rot=2*math.acos(min(1,abs(sum(x*y for x,y in zip(q,qc)))));max_rot=max(max_rot,rot)
        f=r["actual_previous_focal_mm"]+(r["actual_current_focal_mm"]-r["actual_previous_focal_mm"])*t
        foc=r["actual_previous_focus_m"]+(r["actual_current_focus_m"]-r["actual_previous_focus_m"])*t
        fe=abs(f-r["actual_render_focal_mm"]);max_focal=max(max_focal,fe)
        need(pos<=.0002 and rot<=.0005 and fe<=.0002 and abs(foc-r["actual_render_focus_m"])<=.0002,"actual render transform/lens independently reconstruct from measured prior/current real rig")
        actual=owner.get((r["actual_pose_epoch"],r["actual_rig_tick"]))
        if actual:
            need(actual["actual_owner_transform"]==b and abs(actual["actual_owner_lens"]["focal_mm"]-r["actual_current_focal_mm"])<=1e-8,"actual canonical owner receipt matches raw render source")
            matched+=1
        clear=r["actual_render_clearance"]
        if clear["applicable"]:
            need(clear["sphere_clear"] and clear["envelope_clear"],"actual interpolated handheld sphere and ground envelope safe")
            safe+=1
        fallback+=bool(r["actual_render_safety_fallback"])
    need(matched>0 and (safe>0 or not require_handheld),"actual renderer interpolates independently witnessed rig and real safe handheld samples when automatic skate active")
    return {"actual_raw_render_count":len(raw),"actual_matched_owner_count":matched,"actual_safe_handheld_renders":safe,"actual_safety_fallback_count":fallback,"actual_max_interpolation_position_error_m":max_pos,"actual_max_interpolation_rotation_error_rad":max_rot,"actual_max_focal_error_mm":max_focal,"raw_actual_render_order_retained":True,"raw_render_cadence_equivalence_claimed":False}

def raw_arrival(raw,launch):
    return [{"event":r["event"],"tick":r["physics_tick"]-launch,"trial":r["trial"],"data":r["data"],"raw_callback_ordinal":r["raw_callback_ordinal"],"batch_id":r["batch_id"],"raw_batch_ordinal":r["raw_batch_ordinal"]} for r in raw[1:-1]]

def geometry_safe(g,ready):
    if not g["actual_handheld"]:return True
    good=g["sphere_clear"] and g["sphere_envelope_framed"] and g["physical_cylinder_framed"] and g["los_clear"] and g["near_min_clearance_m"]>=.05 and g["ground_ray_hits"]>=1
    if ready:good=good and g["actual_launch_panel_visible"] and g["actual_launch_panel_in_viewport"] and g["actual_launch_panel_overlap_fraction"]<.001
    return good
def route(root,arm,fps,mode,heading):
    p=root/arm/f"fps{fps}"/mode/f"h{heading}"
    need((p/"exit").read_text().strip()=="0","actual driver exit")
    q=read_one(p/"run.log","IRISH_COMBINED_CAMERA_ROUTE ")
    need(q["arm"]==arm and q["case"]==mode and q["heading"]==heading and q["fps"]==fps and q["failures"]==0,"actual independent source/context")
    full=q["actual_full_source"];need(full["valid"] and all(full["checks"].values()),"actual exact integrated source policy")
    need(full["actual_terrain_properties"]["far_geomorph_active"]=={"property_present":True,"actual":True} and full["actual_terrain_properties"]["dingle_apron_active"]=={"property_present":True,"actual":True} and full["actual_terrain_properties"]["lower_brook_active"]=={"property_present":True,"actual":True},"actual active far/Dingle/lower physical source hooks")
    mapped=full["actual_mapped_pattern"];need(mapped["source_ok"] and mapped["source_hedge_centers"]==6951 and mapped["source_hedge_components"]==74 and mapped["actual_selected_roots"]==4876 and mapped["actual_dry_eligible_roots"]==5553 and full["actual_mapped_corridor_roots"]==4876 and full["actual_procedural_connected_roots"]==0 and not mapped["terrain_source_switch"],"actual mapped class source roots not procedural substitutes")
    need(full["actual_field_material_source"]=="mapped_wicklow_actual" and full["actual_lower_wetbed_reaches"]==9 and len(full["actual_wildlife_ids"])==32 and len(full["actual_wood_ids"])==48 and len(full["actual_target_ids"])==224,"actual exact integrated visible/physical source counts; wood independent gate not qualified")
    need((p/"profile-before-files.txt").read_text().strip()=="" and not (p/"save-files"/"tirechaos-settings.cfg").exists(),"actual fresh isolated profile")
    save=p/"save-files"/"descent_career_v2.cfg"
    # A legitimate terminal career save is an actual measured outcome, never
    # a fabricated entitlement merely because it exists. Compare bytes/digest
    # and actual ledger/score; the camera full-run gate remains independent.
    need((hashlib.sha256(save.read_bytes()).hexdigest() if save.exists() else "absent")==q["final"]["save_after"],"actual career save digest")
    tr=decode_rows(p/"trace.jsonl");frag=decode_rows(p/"trace.fragment-callback-order.jsonl");side=verify_rows(tr,frag)
    launches=[r for r in tr if r["event"]=="launch"];need(len(launches)==1,"one actual legal launch")
    launch=launches[0]["physics_tick"];start=launches[0]["data"]
    need(math.isclose(float(start["speed"]),12.,abs_tol=1e-4) and math.isclose(math.degrees(start["aim"]),heading,abs_tol=.01),"actual legal 12m/s UI heading")
    ready=q["actual_ready_rows"];rows=q["actual_rows"]
    observed=q["final"]["actual_observed_steps"];earned=q["final"]["actual_earned_save"]
    need(len(ready)==121 and len(rows)==observed+1 and observed>0 and (observed==1200 or q["final"]["state"]=="RESULTS" and earned["valid"]) and q["actual_physics_ticks"]>=observed-1,"actual 120 READY and all observed run rig ticks, genuine terminal if early")
    if mode!="retry":need(abs(q["actual_process_frames"]-fps*observed/120)<=max(4,fps*.12),"actual distinct fixed-render cadence measured")
    need(earned["valid"] and earned["present"]==save.exists(),"actual earned save or absent running save")
    if save.exists():
        results=[r["data"] for r in tr if r["event"]=="career_attempt_result"];complete=[r["data"] for r in tr if r["event"]=="run_complete"]
        need(len(results)==1 and len(complete)==1 and results[0]["recorded"] and results[0]["attempt"]["mode"]==0 and results[0]["attempt"]["stage"]==0 and results[0]["attempt"]["tire_id"]=="child_bike" and results[0]["score"]==q["final"]["score"]==complete[0]["stage_score"] and results[0]["hits"]==len(q["final"]["ledger"])==earned["actual_ledger_count"] and results[0]["stars"]==earned["actual_run_stars"] and results[0]["passed"]==(earned["actual_run_stars"]>0),"actual legitimate terminal saved from genuine single scored career attempt")
    need(all(r["actual_relative_rig_tick"]==r["step"] for r in ready+rows),"actual unscaled fixed camera tick ownership")
    need(all(r["position"]==ready[0]["position"] and r["velocity"]==[0,0,0] and r["actual_tire_frozen"] and r["score"]==0 and r["hits"]==0 for r in ready),"actual READY aim camera only, frozen unchanged tire")
    need(all(r["actual_proxy_count"]==1 and r["actual_proxy_current"] and not r["actual_owner_current"] and r["actual_owner_rig_same"] and r["scale"]==1 for r in ready+rows),"actual one proxy, fixed owner and scale")
    if arm=="positive":
        need(all(r["actual_ready_primed"] and r["actual_emergency_cuts"]==0 and geometry_safe(r["geometry"],True) for r in ready),"actual READY cylinder/sphere/ground/LOS/HUD safety")
        g=ready[-1]["geometry"];need(.55<=g["actual_eye_m"]<=.85 and math.isclose(ready[-1]["actual_standoff_m"],2.35,abs_tol=1e-8) and ready[-1]["actual_owner_lens"]["profile"]=="SKATE_READY" and math.isclose(ready[-1]["actual_owner_lens"]["focal_mm"],18.,abs_tol=1e-8),"actual same settled physical operator")
        need(ready[0]["geometry"]["physical_cylinder_height_fraction"]>=.78*g["physical_cylinder_height_fraction"],"actual initial READY cylinder scale")
        if heading:
            a0=ready[0]["actual_owner_director"]["skate"]["ready_actual_azimuth_deg"];a1=ready[-1]["actual_owner_director"]["skate"]["ready_actual_azimuth_deg"];wanted=ready[-1]["actual_owner_director"]["skate"]["ready_target_azimuth_deg"]
            wrap=lambda d:(d+180)%360-180
            need(abs(wrap(a1-a0))>=abs(heading)*.35 and abs(wrap(a1-wanted))<=16,"actual user aim camera follows source after READY ease")
        if mode!="manual_before":
            first=rows[1];one=first["geometry"];before=rows[0]["actual_owner_transform"][3]
            need(first["actual_owner_shot"]==8 and not first["actual_ready_primed"] and first["actual_owner_rig_same"] and geometry_safe(one,False),"actual first same-rig launch SKATE")
            speed=math.sqrt(sum(v*v for v in first["velocity"]))
            need(math.dist(before,first["actual_owner_transform"][3])<=(speed+8)/120+.16,"actual first bounded camera translation")
            need(one["physical_cylinder_height_fraction"]>=.78*g["physical_cylinder_height_fraction"] and abs(first["actual_owner_lens"]["focal_mm"]-18)<=1,"actual first release physical cylinder projection retained")
            need(all(geometry_safe(r["geometry"],False) and (not r["geometry"]["actual_handheld"] or r["actual_emergency_cuts"]==0) for r in rows),"actual all canonical handheld safety and no emergency cuts")
        else:need(rows[0]["actual_manual"]!=0,"actual manual before launch")
    else:need(all(not r["actual_ready_primed"] for r in ready),"stock and explicit negative old READY unchanged")
    active={}
    for r in rows:
        k=r["active_step"]
        if k in active:need(all(r[f]==active[k][f] for f in PHYSICAL if f!="skips"),"actual withheld tick physical state/score/time unchanged")
        else:active[k]=r
    need(rows[-1]["active_step"]+rows[-1]["skips"]==observed and (rows[-1]["skips"]>0 if mode!="manual_before" else rows[-1]["skips"]==0),"actual permitted and withheld solver ownership")
    render=render_rows(p/"trace.camera-render-order.jsonl",ready+rows,mode!="manual_before")
    raw_render=decode_rows(p/"trace.camera-render-order.jsonl")[1:-1]
    per_frame={r["actual_engine_process_frame"]:r for r in raw_render}
    ra=q["actual_render_audit"];matched=0;safe_count=0;ready_render_count=0
    need(bool(ra) and all(a["actual_process_frame"]<b["actual_process_frame"] for a,b in zip(ra,ra[1:])),"actual raw post-process render geometry order")
    for r in ra:
        need(r["actual_proxy_count"]==1 and r["actual_proxy_current"] and not r["actual_owner_current"],"actual one current render proxy")
        g=r["actual_geometry"];need(geometry_safe(g,r["state"]=="READY"),"actual rendered current view cylinder/sphere/ground/LOS/HUD safety")
        if g["actual_handheld"]:
            safe_count+=1
            if r["state"]=="READY":ready_render_count+=1
        src=per_frame.get(r["actual_process_frame"])
        if src:
            need(src["actual_render_transform"]==r["actual_render_transform"] and src["actual_pose_epoch"]==r["actual_pose_epoch"] and src["actual_rig_tick"]==r["actual_rig_tick"],"actual source raw camera pose equals measured current render geometry view")
            matched+=1
    need(matched>0 and (ready_render_count>0 if arm=="positive" else True),"actual raw source/current view independently matched, including READY")
    if mode=="retry":
        r=q["actual_retry"];need(r["actual_immediate_ready"] and r["actual_one_proxy"] and r["actual_proxy_matches_initialized_rig"] and r["actual_epoch_advanced"] and r["actual_same_rig"] and geometry_safe(r["actual_geometry"],True),"actual synchronous first retry READY proxy, same rig and safe")
        first=r["actual_first_processed_ready_render"];need(first["actual_proxy_count"]==1 and first["actual_proxy_current"] and first["state"]=="READY" and geometry_safe(first["actual_geometry"],True),"actual first processed retry READY viewport correct and safe")
    return {"receipt":q,"active":active,"trace":tr,"raw":raw_arrival(frag,launch),"render":render,"actual_sidecar":side,"render_geometry":{"actual_render_audits":len(ra),"actual_source_pose_matches":matched,"actual_safe_handheld_renders":safe_count,"actual_safe_ready_renders":ready_render_count}}
def phys(rows):return [{k:r[k] for k in PHYSICAL} for r in rows]
def png_receipts(q,root):
    expected={"actual_ready","actual_release","actual_impact_close","actual_return"};need({r["key"] for r in q["actual_native_receipts"]}==expected,"actual native pixel cases")
    out=[]
    for r in q["actual_native_receipts"]:
        p=root/pathlib.Path(r["file"]).name;data=p.read_bytes()
        need(data[:8]==b"\x89PNG\r\n\x1a\n" and data[12:16]==b"IHDR","actual native PNG")
        w,h=struct.unpack(">II",data[16:24]);need((w,h)==(r["actual_width"],r["actual_height"]) and w>=960 and h>=540,"actual native pixel dimensions")
        out.append({"key":r["key"],"sha256":hashlib.sha256(data).hexdigest(),"width":w,"height":h,"actual_render_pose":r["actual_render_pose"]})
    return out
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path);p.add_argument("--minimal",action="store_true");p.add_argument("--native-root",type=pathlib.Path);a=p.parse_args()
    headings=(0,) if a.minimal else (-25,0,25)
    cases=[("positive",fps,"auto",h) for fps in (30,120) for h in headings]
    if not a.minimal:cases +=[("positive",fps,"manual_before",0) for fps in (30,120)]+[(arm,120,"auto",0) for arm in ("stock","negative")]+[("positive",60,"retry",0)]
    data={};errors=[];raw_errors=[];cadence={};reference={};native=[]
    for case in cases:
        try:data[case]=route(a.root,*case)
        except Exception as e:errors.append(str(case)+": "+str(e))
    for mode,hs in (("auto",headings),("manual_before",() if a.minimal else (0,))):
        for h in hs:
            try:
                x=data[("positive",30,mode,h)];y=data[("positive",120,mode,h)]
                keys=("actual_ready_rows","actual_rows","start_position","final")
                need(all(x["receipt"][k]==y["receipt"][k] for k in keys),"actual exact READY rig/physical/launch canonical cadence mismatch")
                cadence[f"{mode}/{h}"]={"actual_ready_and_run_canonical_exact":True,"actual_render_counts":[x["render"]["actual_raw_render_count"],y["render"]["actual_raw_render_count"]],"actual_render_geometry_each": [x["render_geometry"],y["render_geometry"]]}
                if x["raw"]!=y["raw"]:raw_errors.append(f"original raw callback order {mode}/{h}")
                if normalized_trace(x["trace"])!=normalized_trace(y["trace"]):raw_errors.append(f"original complete canonical trace {mode}/{h}")
            except Exception as e:errors.append(f"cadence {mode}/{h}: "+str(e))
    if not a.minimal:
        for f in (30,120):
            try:
                x=data[("positive",f,"auto",0)];y=data[("positive",f,"manual_before",0)]
                n=min(len(x["active"]),len(y["active"]))
                need(n>800 and all(all(x["active"][i][k]==y["active"][i][k] for k in PHYSICAL if k!="skips") for i in range(n)),"actual equal-active manual full-rate physical/score")
                reference[str(f)]={"actual_common_active_steps":n-1,"actual_physical_score_exact":True}
            except Exception as e:errors.append(f"manual full-rate {f}: "+str(e))
        try:
            x=data[("stock",120,"auto",0)];y=data[("negative",120,"auto",0)];z=data[("positive",120,"auto",0)]
            need(all(x["receipt"][k]==y["receipt"][k] for k in ("actual_ready_rows","actual_rows","start_position","final")) and normalized_trace(x["trace"])==normalized_trace(y["trace"]),"READY explicit negative exact original canonical fallback")
            need(phys(x["receipt"]["actual_rows"])==phys(z["receipt"]["actual_rows"]) and x["receipt"]["final"]==z["receipt"]["final"],"actual READY camera-only source retained exact physical/score/progression")
            if x["raw"]!=y["raw"]:raw_errors.append("original raw callback order stock-negative")
        except Exception as e:errors.append("original fallback/physical-only source parity: "+str(e))
    if a.native_root:
        for f in (30,120):
            try:
                x=route(a.native_root,"positive",f,"auto",0);q=x["receipt"]
                need(q["renderer"]=="forward_plus" and q["display"]!="headless","actual native Forward+ context")
                native.append({"fps":f,"raw_render":x["render"],"actual_render_geometry":x["render_geometry"],"actual_pixels":png_receipts(q,a.native_root/"positive"/f"fps{f}"/"auto"/"h0"/"native")})
            except Exception as e:errors.append(f"native {f}: "+str(e))
    valid=not errors and len(data)==len(cases)
    result={"actual_partial_diagnostic_only":a.minimal,"actual_combined_ready_launch_camera_physics_valid":valid,"actual_complete_strict_raw_canonical_valid":valid and not raw_errors and not a.minimal,"actual_cadence":cadence,"actual_equal_active_full_rate":reference,"actual_native_render_evidence":native,"actual_rendered_pixel_equality_across_fps_claimed":False,"actual_user_gpu_qualified":False,"route_count":len(data),"errors":errors,"strict_errors":raw_errors,"public_release_eligible":False}
    out=json.dumps(result,indent=2,allow_nan=False);print(out)
    if a.output:a.output.write_text(out+"\n")
    return 0 if result["actual_complete_strict_raw_canonical_valid"] else 1
if __name__=="__main__":sys.exit(main())
