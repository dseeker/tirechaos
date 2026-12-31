#!/usr/bin/env python3
"""Actual unscaled 120Hz canonical camera/physical owner and independent raw interpolated render verification."""
from __future__ import annotations
import argparse,hashlib,json,math,pathlib,re,struct,sys
from verify_fragment_contact_sidecar import verify_rows,decode as decode_rows
PHYSICAL=("position","orientation","velocity","angular","sleeping","game_s")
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
    owner={r["actual_fixed_camera"]["actual_absolute_rig_tick"]:r["actual_fixed_camera"] for r in owner_rows if r["actual_fixed_camera"]}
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
        actual=owner.get(r["actual_rig_tick"])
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
def route(base,arm,fps,mode):
    p=base/arm/f"fps{fps}"/mode/"h0"
    need((p/"exit").read_text().strip()=="0","actual driver exit")
    q=read_one(p/"run.log","IRISH_FIXED_CAMERA_ROUTE ")
    need(q["arm"]==arm and q["case"]==mode and q["fps_label"]==fps and q["heading"]==0 and q["actual_clock_owner"] is True and q["actual_camera_owner"] is (arm=="positive") and q["actual_physics_hz"]==120 and q["failures"]==0,"actual independent source/context")
    need((p/"profile-before-files.txt").read_text().strip()=="" and not (p/"save-files"/"tirechaos-settings.cfg").exists(),"actual fresh isolated profile")
    save=p/"save-files"/"descent_career_v2.cfg"
    need((hashlib.sha256(save.read_bytes()).hexdigest() if save.exists() else "absent")==q["save_after"],"actual career save digest")
    traces=decode_rows(p/"trace.jsonl");raw=decode_rows(p/"trace.fragment-callback-order.jsonl");side=verify_rows(traces,raw)
    launch=[r for r in traces if r["event"]=="launch"];need(len(launch)==1,"one actual legal launch")
    launch_tick=launch[0]["physics_tick"]
    clock=[{"relative_tick":r["physics_tick"]-launch_tick,**r["data"]} for r in traces if r["event"]=="cinematic_physics_clock_sample"]
    rows=q["actual_rows"]
    need(len(rows)==1201 and q["actual_physics_ticks"]>=1199 and abs(q["actual_process_frames"]-fps*10)<=max(4,fps*.12),"actual distinct fixed-render cadence, not only command label")
    need(all(r["time_scale"]==1 for r in rows),"global engine scale untouched")
    active={}
    for r in rows:
        step=r["active_step"]
        if step in active:need(all(r[k]==active[step][k] for k in PHYSICAL),"actual withheld tick changed rigid state or gameplay time")
        else:active[step]=r
    need(rows[-1]["active_step"]+rows[-1]["skips"]==1200,"actual permitted and withheld total")
    need(rows[-1]["skips"]>0 if mode=="auto" else rows[-1]["skips"]==0,"actual cinematic pulse only")
    need(all(active[i]["active_step"]==i for i in range(len(active))),"no missing actual active tick")
    if mode=="auto":
        cues=[r for r in traces if r["event"]=="first_career_impact_feedback" and r["data"].get("evidence_type")=="solver_manifold" and r["data"].get("direct")]
        need(len(cues)==1,"actual genuine first source solver impact")
        ident=cues[0]["data"]["target"];first=[r for r in clock if r["kind"]=="impact" and r["id"]==ident]
        need(len(first)==198 and first[-1]["completed"] and math.isclose(first[-1]["elapsed_real_s"],1.65,abs_tol=1e-8),"actual 198-tick first sequence")
        need(all(r["clock_owner"]=="fixed_space_gate" and r["next_engine_scale"]==1 and math.isclose(r["elapsed_real_s"],(i+1)/120,abs_tol=1e-8) for i,r in enumerate(first)),"actual canonical envelope and fixed engine")
        need(math.isclose(min(x["factor"] for x in first),.52,abs_tol=1e-8),"actual original minimum authored factor")
    else:need(not any(r["kind"]=="impact" for r in clock),"actual manual camera leaves automatic impact clock inactive")
    render=None
    if arm=="positive":
        need(all(r["actual_fixed_camera"]["actual_relative_rig_tick"]==r["step"] and not r["actual_fixed_camera"]["actual_owner_is_current"] and r["actual_fixed_camera"]["actual_render_view_is_current"] for r in rows),"actual canonical camera exact unscaled ticks, separate current view")
        render=render_rows(p/"trace.camera-render-order.jsonl",rows,mode=="auto")
    else:need(not (p/"trace.camera-render-order.jsonl").exists() and all(not r["actual_fixed_camera"] for r in rows),"stock/negative explicit original render owner")
    return {"receipt":q,"clock":clock,"actual_sidecar":side,"trace":traces,"raw":raw_arrival(raw,launch_tick),"active":active,"render":render}
def physical_rows(rows):return [{k:v for k,v in x.items() if k!="actual_fixed_camera"} for x in rows]
def png_receipts(q,root):
    expected={"ready_actual","actual_impact_close","actual_impact_orbit","actual_return_skate"}
    need({r["key"] for r in q["actual_native_receipts"]}==expected,"actual native pixel cases")
    out=[]
    for r in q["actual_native_receipts"]:
        p=root/pathlib.Path(r["file"]).name;data=p.read_bytes()
        need(data[:8]==b"\x89PNG\r\n\x1a\n" and data[12:16]==b"IHDR","actual native PNG")
        w,h=struct.unpack(">II",data[16:24]);need((w,h)==(r["actual_width"],r["actual_height"]) and w>=960 and h>=540,"actual native pixel dimensions")
        out.append({"key":r["key"],"sha256":hashlib.sha256(data).hexdigest(),"width":w,"height":h,"actual_render_pose":r["actual_render_pose"]})
    return out
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path);p.add_argument("--native-root",type=pathlib.Path);p.add_argument("--minimal",action="store_true");a=p.parse_args()
    fps=(30,120) if a.minimal else (30,60,120)
    cases=[("positive",f,m) for f in fps for m in ("auto","manual_before")]+([] if a.minimal else [(arm,120,"auto") for arm in ("stock","negative")])
    data={};errors=[];raw_errors=[];cadence={};reference={}
    for case in cases:
        try:data[case]=route(a.root,*case)
        except Exception as e:errors.append(str(case)+": "+str(e))
    for mode in ("auto","manual_before"):
        try:
            rs=[data[("positive",f,mode)] for f in fps];keys=("actual_start_position","actual_rows","score","ledger","state","save_after")
            need(all(all(x["receipt"][k]==rs[0]["receipt"][k] for k in keys) and x["clock"]==rs[0]["clock"] for x in rs),"actual cross-cadence fixed physical camera/score/clock mismatch")
            cadence[mode]={"exact_owner_tick_and_physical_rows":True,"actual_render_counts":[x["render"]["actual_raw_render_count"] for x in rs],"actual_render_cadence_evidence_each_valid":True}
            if not all(x["raw"]==rs[0]["raw"] for x in rs):raw_errors.append(f"original raw fragment callback arrival order {mode}")
            if not all(normalized_trace(x["trace"])==normalized_trace(rs[0]["trace"]) for x in rs):raw_errors.append(f"existing canonical complete actual trace {mode}")
        except Exception as e:errors.append(f"cadence {mode}: "+str(e))
    for f in fps:
        try:
            auto=data[("positive",f,"auto")];manual=data[("positive",f,"manual_before")]
            n=min(len(auto["active"]),len(manual["active"]))
            need(n>800 and all(all(auto["active"][i][k]==manual["active"][i][k] for k in PHYSICAL+("score","hits","state")) for i in range(n)),"actual auto gated trajectory and legal full-rate manual control exact by active step")
            reference[str(f)]={"actual_common_active_steps":n-1,"actual_physical_score_exact":True}
        except Exception as e:errors.append(f"full rate control {f}: "+str(e))
    if not a.minimal:
        try:
            x=data[("stock",120,"auto")];y=data[("negative",120,"auto")];z=data[("positive",120,"auto")]
            keys=("actual_start_position","actual_rows","score","ledger","state","save_after")
            need(all(x["receipt"][k]==y["receipt"][k] for k in keys) and normalized_trace(x["trace"])==normalized_trace(y["trace"]),"stock and explicit negative complete canonical original parity")
            need(physical_rows(x["receipt"]["actual_rows"])==physical_rows(z["receipt"]["actual_rows"]) and x["receipt"]["ledger"]==z["receipt"]["ledger"] and x["receipt"]["score"]==z["receipt"]["score"],"actual camera source only, physical gameplay retained")
            if x["raw"]!=y["raw"]:raw_errors.append("original raw fragment stock-negative arrival order")
        except Exception as e:errors.append("original and explicit negative parity: "+str(e))
    native=[]
    if a.native_root:
        for f in (30,120):
            try:
                x=route(a.native_root,"positive",f,"auto")
                q=x["receipt"];need(q["renderer"]=="forward_plus" and q["display"]!="headless","actual native Forward+ context")
                native.append({"fps":f,"raw_render_evidence":x["render"],"actual_pixels":png_receipts(q,a.native_root/"positive"/f"fps{f}"/"auto"/"h0"/"native")})
            except Exception as e:errors.append(f"native {f}: "+str(e))
    valid=not errors and len(cadence)==2 and len(reference)==len(fps)
    result={"actual_partial_diagnostic_only":a.minimal,"actual_physical_and_canonical_rig_semantics_valid":valid,"actual_complete_raw_and_canonical_strict_valid":valid and not raw_errors and not a.minimal,"actual_camera_cadence":cadence,"actual_equal_active_full_rate":reference,"actual_native_render_evidence":native,"actual_rendered_pixel_equality_across_fps_claimed":False,"actual_user_gpu_qualified":False,"route_count":len(data),"errors":errors,"strict_errors":raw_errors,"public_release_eligible":False}
    out=json.dumps(result,indent=2,allow_nan=False);print(out)
    if a.output:a.output.write_text(out+"\n")
    return 0 if result["actual_complete_raw_and_canonical_strict_valid"] else 1
if __name__=="__main__":sys.exit(main())
