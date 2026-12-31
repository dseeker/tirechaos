#!/usr/bin/env python3
"""Actual combined READY same rig, fixed-space/camera owner, independent real render view geometry and unmodified raw order."""
import argparse,hashlib,json,math,pathlib,re,struct,sys,statistics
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


def try_route(root,arm,fps,heading,source):
    p=root/arm/f"fps{fps}"/f"h{heading}"; errors=[]
    def req(ok,label):
        if not ok:errors.append(label)
    q=read_one(p/"run.log","IRISH_COMBINED_CAMERA_ROUTE ")
    req(q["source_sha"]==source and q["arm"]=="positive" and q["case"]=="auto" and q["heading"]==heading and q["fps"]==fps and q["actual_combined_sidestep_arm"]==arm and q["actual_combined_sidestep_effective"]==(arm=="positive"),"exact source, READY positive and independent swept sidestep arm")
    full=q["actual_full_source"]
    req(full["valid"] and all(full["checks"].values()),"actual exact V6 source policy")
    ready=q["actual_ready_rows"];rows=q["actual_rows"];render=q["actual_render_audit"]
    req(bool(rows) and rows[0]["step"]==0 and rows[-1]["step"]==1200 and len(rows)==1201 and q["final"]["actual_observed_steps"]==1200,"complete actual 1200-step ordinary route")
    req(all(r["actual_owner_rig_same"] and r["actual_proxy_count"]==1 and r["actual_proxy_current"] and not r["actual_owner_current"] and r["scale"]==1. for r in ready+rows),"one current real camera proxy and same canonical rig")
    live=[r for r in rows if r["geometry"]["actual_handheld"]]
    live_render=[r for r in render if r["actual_geometry"]["actual_handheld"] and r["state"]!="READY"]
    req(len(live)>=100 and len(live_render)>=30,"real ordinary auto handheld sampled during run")
    def ray_consistent(g):
        ray=g.get("actual_ground_ray_receipts",[])
        return len(ray)==6 and sum(bool(r["classified_ground"]) for r in ray)==g["ground_ray_hits"] and all(r.get("hit",False) or not r["classified_ground"] for r in ray)
    req(all(ray_consistent(r["geometry"]) for r in ready+live if r["geometry"]["actual_handheld"]) and all(ray_consistent(r["actual_geometry"]) for r in live_render),"actual six lower-ray raw source receipts match original classifier")
    canon_bad=[r for r in live if not geometry_safe(r["geometry"],False)]
    render_bad=[r for r in live_render if not geometry_safe(r["actual_geometry"],False)]
    bad_ground=[r for r in live if r["geometry"]["ground_ray_hits"]==0]
    bad_ground_render=[r for r in live_render if r["actual_geometry"]["ground_ray_hits"]==0]
    def other_fault(g):
        return not (g["sphere_clear"] and g["sphere_envelope_framed"] and g["physical_cylinder_framed"] and g["los_clear"] and g["near_min_clearance_m"]>=.05)
    req(all(not other_fault(r["geometry"]) for r in ready+live if r["geometry"]["actual_handheld"]) and all(not other_fault(r["actual_geometry"]) for r in live_render),"actual original zero non-ground camera safety faults on every arm")
    req(all(geometry_safe(r["geometry"],True) for r in ready),"actual READY whole tire/ground and launch HUD unchanged")
    cuts=max((r["actual_emergency_cuts"] for r in live),default=0);req(cuts==0,"actual no camera emergency cuts")
    stale=0;longest=0;max_step=0.;step_bad=0;handoffs=[]
    for a,b in zip(rows,rows[1:]):
        if not b["geometry"]["actual_handheld"]:continue
        dist=math.dist(a["actual_owner_transform"][3],b["actual_owner_transform"][3])
        speed=math.sqrt(sum(v*v for v in b["velocity"]));bound=(speed+8.)/120.+.16
        if a["geometry"]["actual_handheld"]:
            max_step=max(max_step,dist)
            if dist>bound+1e-6:step_bad+=1
            if dist<1e-6 and math.dist(a["position"],b["position"])>.001:stale+=1;longest=max(longest,stale)
            else:stale=0
        elif a["actual_owner_shot"]==5:
            handoffs.append({"step":b["step"],"actual_step_m":dist,"bound_m":bound,"ground_rays":b["geometry"]["ground_ray_hits"],"eye_m":b["geometry"]["actual_eye_m"],"safe":geometry_safe(b["geometry"],False)})
    tr=decode_rows(p/"trace.jsonl");frag=decode_rows(p/"trace.fragment-callback-order.jsonl")
    try:
        verify_rows(tr,frag)
        raw_render=render_rows(p/"trace.camera-render-order.jsonl",ready+rows,True)
    except Exception as exc:
        errors.append("original raw trace/renderer sidecar fidelity: "+str(exc));raw_render={}
    launch=next(r["physics_tick"] for r in tr if r["event"]=="launch")
    enter=next(r for r in tr if r["event"]=="impact_cinematic_enter")
    exit=next(r for r in tr if r["event"]=="impact_cinematic_exit" and r["physics_tick"]>=enter["physics_tick"])
    first_samples=[r for r in tr if r["event"]=="impact_cinematic_sample" and enter["physics_tick"]<=r["physics_tick"]<=exit["physics_tick"]]
    req(bool(first_samples) and enter["data"]["id"]==("B0-STARTER-FAN-37" if heading==25 else "B0-STARTER-02"),"actual first original source contact/cue")
    req(abs(float(enter["data"]["duration_real_s"])-(4. if heading==25 else 1.65))<1e-8,"actual original impact duration unchanged")
    first_special=any(bool(r["data"].get("first_career_contact")) and r["data"].get("close_pair_composition") in ("close_pair","tire_handoff") for r in first_samples)
    req(first_special==(heading==0),"actual special paired cue only on ordinary default test")
    measured_return=[r for r in rows if r["actual_owner_shot"]==5 and "grounded_return_candidate_rays" in r["actual_owner_director"].get("impact_envelope",{})]
    if arm=="positive" and heading==25:
        req(bool(measured_return) and measured_return[-1]["actual_owner_director"]["impact_envelope"]["grounded_return_candidate_rays"]>=1,"actual legacy cue grounded-return candidate measured real source terrain")
        req(bool(handoffs) and all(v["safe"] and v["ground_rays"]>=1 and v["actual_step_m"]<=v["bound_m"] for v in handoffs),"actual legacy orbit-to-Skate return whole tire, original lower ground and bounded eye step")
    vertical=[r for r in live if "airborne_vertical_window" in r["actual_owner_director"].get("skate",{})]
    extended=[r for r in vertical if float(r["actual_owner_director"]["skate"].get("airborne_fit_range_m",0))>float(r["actual_standoff_m"])+.01]
    if arm=="positive" and heading==25: req(bool(vertical) and bool(extended),"actual vertical physical fit temporarily extends range on airborne legacy route")
    retained=[r for r in live if bool(r["actual_owner_director"].get("skate",{}).get("retained_return_active",False))]
    actual_reachable=[r for r in measured_return if bool(r["actual_owner_director"]["impact_envelope"].get("grounded_return_reachable",False))]
    actual_ranges=[float(r["actual_owner_director"]["skate"].get("horizontal_m",0.)) for r in live]
    end_range=actual_ranges[-1] if actual_ranges else math.inf
    if arm=="positive" and heading==25:
        req(bool(actual_reachable) and measured_return[-1]["actual_owner_director"]["impact_envelope"].get("grounded_return_reachable") is True,"actual last legacy return candidate passes real no-lift polar + running sphere preflight")
        if measured_return[-1]["actual_owner_director"]["impact_envelope"].get("grounded_return_alternate"):req(bool(retained),"actual alternate return preserves its real operator side during running")
        req(bool(handoffs) and all(.45<=v["eye_m"]<=.95 for v in handoffs),"actual low physical returned eye, no ramp lift seating")
        req(end_range<=5. and statistics.median(actual_ranges[-min(120,len(actual_ranges)):])<=4.5,"actual moving operator remains near tire after leaving airborne cue")
    bypass_steps=max((int(r["actual_owner_director"]["skate"].get("swept_bypass_steps",0)) for r in live),default=0)
    bypass_rows=[r for r in live if int(r["actual_owner_director"]["skate"].get("swept_bypass_steps",0))>0]
    if heading==25:
        req(bool(actual_reachable) and measured_return[-1]["actual_owner_director"]["impact_envelope"].get("grounded_return_reachable") is True and bool(retained),"actual reachable low return and retained side active on all +25 comparison arms")
        if arm=="positive":req(bypass_steps>0,"actual physical swept sidestep executed during later obstruction")
    if arm!="positive":req(bypass_steps==0 and not bypass_rows,"stock / explicit negative never run independent swept sidestep")
    driver_exit=int((p/"exit").read_text().strip())
    if arm=="positive":
        req(driver_exit==0 and q["failures"]==0 and not canon_bad and not render_bad,"positive actual driver and all canonical/render camera geometry green")
        req(longest<24 and step_bad==0,"positive no stuck operator >.2s while moving and no adjacent camera teleport")
    else:
        req(driver_exit==0 if not canon_bad and not render_bad else driver_exit==1,"old control actual strict RED retained if measured fault")
        if heading==25:
            req(not canon_bad and not render_bad and longest==81 and abs(end_range-2.08850169181824)<.001 and driver_exit==0,"original reachable control geometry GREEN and exact81 stationary ticks retained RED")
    arrival=raw_arrival(frag,launch)
    first_receipt={"entry_tick":enter["physics_tick"]-launch,"entry":enter["data"],"exit_tick":exit["physics_tick"]-launch,"exit_elapsed":exit["data"]["elapsed_real_s"],"exit_reason":exit["data"]["reason"],"actual_special_pair":first_special}
    # Original first orbit is preserved through the entire special cue, or
    # through the pre-handoff (2.9s) legacy orbit. Later transition alone
    # is intentionally changed and is independently checked above.
    first_limit=exit["physics_tick"] if heading==0 else min(exit["physics_tick"],enter["physics_tick"]+347)
    first_camera=[(r["actual_absolute_rig_tick"],r["actual_owner_transform"],r["actual_owner_lens"],r["actual_owner_shot"]) for r in rows if r["actual_absolute_rig_tick"]<=first_limit]
    if heading==0:
        first_camera += [(r["actual_absolute_rig_tick"],r["actual_owner_director"].get("impact_envelope",{})) for r in rows if enter["physics_tick"]<=r["actual_absolute_rig_tick"]<=first_limit]
    report={"arm":arm,"fps":fps,"heading":heading,"driver_exit":driver_exit,"driver_failures":q["failures"],"canonical_handheld":len(live),"render_handheld":len(live_render),"canonical_ground_faults":len(bad_ground),"render_ground_faults":len(bad_ground_render),"canonical_geometry_faults":len(canon_bad),"render_geometry_faults":len(render_bad),"first_bad_ground":bad_ground[0] if bad_ground else None,"first_bad_render_ground":bad_ground_render[0] if bad_ground_render else None,"actual_new_return_candidate_frames":len(measured_return),"actual_airborne_window_frames":len(vertical),"actual_vertical_extension_frames":len(extended),"actual_reachable_candidate_frames":len(actual_reachable),"actual_retained_return_frames":len(retained),"actual_swept_bypass_steps":bypass_steps,"actual_first_swept_bypass_step":bypass_rows[0]["step"] if bypass_rows else None,"actual_final_horizontal_range_m":end_range,"actual_max_temporary_range_m":max((float(r["actual_owner_director"]["skate"]["airborne_fit_range_m"]) for r in extended),default=0.),"actual_last_return_candidate":measured_return[-1]["actual_owner_director"]["impact_envelope"] if measured_return else None,"actual_orbit_to_skate_handoffs":handoffs,"max_adjacent_camera_step_m":max_step,"adjacent_camera_step_faults":step_bad,"max_stationary_ticks_while_tire_moves":longest,"emergency_cuts":cuts,"score":q["final"]["score"],"ledger":q["final"]["ledger"],"actual_source_mapped_roots":full["actual_mapped_pattern"]["actual_selected_roots"],"actual_source_companion_roots":full["actual_mapped_pattern"]["actual_selected_source_support_roots"],"actual_first_impact_receipt":first_receipt,"actual_raw_render_fidelity":raw_render,"errors":errors}
    return q,arrival,report,first_camera,first_receipt

def main():
    root=pathlib.Path(sys.argv[1]);source=sys.argv[2];out={"source":source,"routes":{},"comparisons":{},"errors":[]}
    all_routes={}
    cases=[(arm,fps,25) for fps in (30,120) for arm in ("stock","negative","positive")]+[(arm,120,0) for arm in ("stock","positive")]
    for arm,fps,heading in cases:
        key=f"{arm}-{fps}-h{heading}"
        try:
            q,a,r,c,i=try_route(root,arm,fps,heading,source);out["routes"][key]=r;all_routes[key]=(q,a,r,c,i)
            out["errors"] += [key+": "+v for v in r["errors"]]
        except Exception as exc:
            out["errors"].append(key+": "+str(exc))
    def compare(a,b,label,stock_negative=False):
        if a not in all_routes or b not in all_routes:return
        x,xa,xr,xc,xi=all_routes[a];y,ya,yr,yc,yi=all_routes[b]
        physical=lambda q:[{k:r[k] for k in PHYSICAL} for r in q["actual_rows"]]
        source_keys=("actual_mapped_pattern","actual_mapped_corridor_roots","actual_procedural_connected_roots","actual_glacial_source","actual_opw_source_hashes","actual_wood_ids","actual_wildlife_ids","actual_target_ids","actual_earth_ramp")
        same_source=all(x["actual_full_source"][k]==y["actual_full_source"][k] for k in source_keys)
        same_physics=physical(x)==physical(y) and x["final"]==y["final"] and x["start_position"]==y["start_position"]
        same_raw=xa==ya
        cx=[(r["actual_owner_transform"],r["actual_owner_lens"]) for r in x["actual_rows"]]
        cy=[(r["actual_owner_transform"],r["actual_owner_lens"]) for r in y["actual_rows"]]
        same_first=(xc==yc and xi==yi)
        first_bypass=yr.get("actual_first_swept_bypass_step")
        pre_bypass_same=True if first_bypass is None else cx[:first_bypass]==cy[:first_bypass]
        row={"actual_physical_rows_and_raw_final_ledger_exact":same_physics,"actual_source_geometry_receipts_exact":same_source,"actual_original_fragment_callback_arrival_exact":same_raw,"actual_first_impact_orbit_and_evidence_exact":same_first,"actual_canonical_camera_rows_exact":cx==cy,"actual_all_camera_before_first_sidestep_exact":pre_bypass_same}
        out["comparisons"][label]=row
        if not same_source or not same_physics:out["errors"].append(label+": actual source/physical/ledger equality RED")
        if not same_raw:out["errors"].append(label+": exact raw fragment callback arrival RED (not normalized)")
        if not same_first:out["errors"].append(label+": actual original first orbit/paired cue and impact evidence RED")
        if not pre_bypass_same:out["errors"].append(label+": actual pre-sidestep camera path changed")
        if stock_negative and cx!=cy:out["errors"].append(label+": explicit negative not identical original canonical camera")
    for fps in (30,120):
        compare(f"stock-{fps}-h25",f"negative-{fps}-h25",f"stock-negative-{fps}-h25",True)
        compare(f"stock-{fps}-h25",f"positive-{fps}-h25",f"stock-positive-{fps}-h25")
    compare("positive-30-h25","positive-120-h25","positive-cross-cadence-h25")
    compare("stock-120-h0","positive-120-h0","special-default-paired-stock-positive")
    positives=[r for r in out["routes"].values() if r["arm"]=="positive" and r["heading"]==25];controls=[r for r in out["routes"].values() if r["arm"]!="positive" and r["heading"]==25]
    out["observed_positive_swept_sidestep"]=len(positives)==2 and all(r["actual_reachable_candidate_frames"]>0 and r["actual_swept_bypass_steps"]>0 for r in positives)
    out["observed_control_stuck_defect"]=any(r["max_stationary_ticks_while_tire_moves"]==81 for r in controls)
    out["positive_camera_geometry_green"]=len(positives)==2 and all(not r["canonical_ground_faults"] and not r["render_ground_faults"] and not r["canonical_geometry_faults"] and not r["render_geometry_faults"] and not r["errors"] for r in positives)
    if not(out["observed_positive_swept_sidestep"] and out["observed_control_stuck_defect"]):out["errors"].append("original reachable 81-tick stationary hold + actual new physical swept sidestep not both demonstrated; no causal improvement claim")
    out["strict_pass"]=not out["errors"] and out["positive_camera_geometry_green"]
    out["editorial_camera_accepted"]=False;out["physical_gpu_qualified"]=False
    (root/"sidestep-combined-verification.json").write_text(json.dumps(out,indent=2,sort_keys=True))
    print("STRICT",out["strict_pass"],"errors",len(out["errors"]),"positive geometry",out["positive_camera_geometry_green"])
    for err in out["errors"]:print("RED",err)
    return 0 if out["strict_pass"] else 1
if __name__=="__main__":sys.exit(main())
