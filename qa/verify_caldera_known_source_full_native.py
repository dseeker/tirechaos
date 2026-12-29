#!/usr/bin/env python3
"""Actual known-source full route + independent matched native pixel review.
No tolerance in solver/source/camera equality or automatic visual acceptance."""
import argparse,base64,hashlib,json,pathlib,re,statistics,struct,sys,zlib
from PIL import Image,ImageChops
NAMES=("01-wide-crater-ready","02-legal-moving-heat","03-legal-sustained-heat")
CONTACTS=(1120,1169)
KNOWN_PRIOR_SOLVER="d83e86c5f2180d3e46f48ba5f5bea49c6836095753351112ae763c9502a91aca"
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_text())
def gpu_selection(r):
    selected=(r/"vulkan-selected.txt").read_text();sel=re.search(r"(?m)^GPU_INDEX=(\d+)$",selected);assert sel
    vulkan=(r/"vulkan-selected-device.log").read_text();gpu=None
    for m in re.finditer(r"(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)",vulkan):
        if m.group(1)==sel.group(1):
            block=m.group(2);assert re.search(r"deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b",block)
            name=re.search(r"(?m)^\s*deviceName\s*=\s*(.+?)\s*$",block);assert name;gpu=name.group(1).strip();break
    assert gpu and any(k in gpu.lower() for k in ("llvmpipe","lavapipe"))
    return int(sel.group(1)),gpu

def actual_route(root,mode,arm,ref,expected_solver,qualification_sha,platform_sha):
    d=root/(mode+"-"+arm);q=read(d/"report.json")
    assert (d/"exit-status.txt").read_text().strip()=="0"
    assert q["arm"]==arm and q["mode"]==mode and q["actual_legal_contact_only"] and not q["shared_particle_mode"] and q["thermal_material_actual"]==(arm=="positive")
    assert q["source_qualification_sha256"]==qualification_sha and q["platform_sha256"]==platform_sha
    assert q["physics_hz"]==120 and q["shader"]=="res://shaders/mountain.gdshader" and q["tire_inertia"]==ref["binding_inertia"]
    assert q["save_before"]=="missing" and q["solver_rows"]==1561 and q["solver_raw_sha256"]==sha(d/"solver-rows.jsonl")
    rows=[json.loads(line) for line in (d/"solver-rows.jsonl").read_text().splitlines()]
    assert len(rows)==1561 and [v["solver"]["step"] for v in rows]==list(range(1561))
    # Exact entire actual historical raw solver dictionary, not two samples.
    mismatches=[i for i,(current,historical) in enumerate(zip(rows,expected_solver)) if current["solver"]!=historical]
    assert not mismatches,(mode,arm,"historical solver row mismatch",mismatches[:20])
    assert q["physical_result"]==ref["physical_result"],(mode,arm,"full historical physical result changed")
    assert q["physical_result"]["state"]=="RESULTS" and q["physical_result"]["score"]==350 and q["physical_result"]["hits"]==["B3-EXP-00-02"]
    assert q["physical_result"]["rest"]["supported"] and q["physical_result"]["rest"]["rest_seconds"]>=1.99
    b=q["boundaries"];assert [x["label"] for x in b]==["READY",NAMES[1],NAMES[2],"RESULTS"]
    for row,i in zip(b[1:],(1120,1169,1560)):
        assert row["actual"]==rows[i] and row["physical_shapes"]["tiles"]>0
    assert b[0]["actual"]["solver"]["frozen"] and b[0]["actual"]["solver"]["state"]=="READY" and b[0]["actual"]["solver"]["score"]==0 and b[0]["physical_shapes"]["tiles"]>0
    trace=[json.loads(line) for line in (d/"game.jsonl").read_text().splitlines()]
    selected=[{"event":t["event"],"trial":t["trial"],"data":t["data"]} for t in trace if t["event"] in ref["physical_trace_event_names"]]
    assert selected==ref["physical_trace_events"],(mode,arm,"actual prior selected physical trace evidence differs")
    log=(d/"godot.log").read_text(errors="replace")
    assert not re.search(r"(?im)script error:|shader (?:compilation|compile|parser|parse) (?:failed|error)|shader error|error:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)",log)
    if mode=="headless":
        assert q["display"]=="headless" and q["draw_frames_each"]==0 and q["rows"]==[]
    return {"report":q,"solver":rows,"selected_physical_trace_sha256":hashlib.sha256(json.dumps(selected,sort_keys=True,separators=(",",":")).encode()).hexdigest(),"trace_raw_sha256":sha(d/"game.jsonl"),"raw_solver_sha256":sha(d/"solver-rows.jsonl")}

def physical_only(row):
    # Renderer-dependent cosmetic FX still retained in all raw rows and
    # matched exactly within each phase. Cross-phase comparisons deliberately
    # use physical state; visibility doesn't represent a collider or force.
    v=dict(row);v.pop("fx");v["target"]={k:x for k,x in row["target"].items() if k!="visible"}
    return v

def boundary_physical(b):
    return {"label":b["label"],"actual":physical_only(b["actual"]),"physical_shapes":b["physical_shapes"]}

def verify_native_images(root,arm,q,gpu_idx,gpu):
    d=root/("native-"+arm);assert q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and q["display"]!="headless" and q["adapter"].strip().lower()==gpu.lower() and q["draw_frames_each"]==12 and q["requested_cpu_index"]==gpu_idx
    log=(d/"godot.log").read_text(errors="replace")
    device=re.search(r"(?m)^Vulkan [^\n]*? - Forward\+ - Using Device #(\d+): [^\n]*? - (.+?)\s*$",log)
    assert device and int(device.group(1))==gpu_idx and device.group(2).strip().lower()==gpu.lower()
    assert [v["label"] for v in q["rows"]]==list(NAMES)
    images={}
    for i,v in enumerate(q["rows"]):
        path=d/(v["label"]+".png");b=path.read_bytes()
        assert b[:8]==b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",b[16:24])==(960,540) and (v["width"],v["height"])==(960,540) and sha(path)==v["sha256"]
        with Image.open(path) as png:png.verify()
        with Image.open(path) as png:png.load();images[v["label"]]=png.convert("RGB")
        ox,oy,lx,ly=v["logical_viewport"];sx,sy=v["raster_to_logical_scale"]
        assert lx>0 and ly>0 and abs(sx-lx/960)<1e-10 and abs(sy-ly/540)<1e-10
        boundary=q["boundaries"][i]
        assert v["solver"]==boundary["actual"]["solver"] and v["physical_shapes"]==boundary["physical_shapes"]
        if i:
            assert v["solver"]["step"]==CONTACTS[i-1] and v["solver"]["actual_terrain_contact"] and v["solver"]["state"]=="RUNNING" and v["solver"]["source_sdf"]<-.5
            for c in ("positive_skin","opaque_crust_control","dry_control"):assert v["source_roi_counts"][c]>=5
            assert len(v["source_roi"])==sum(v["source_roi_counts"].values())
            for s in v["source_roi"]:
                x,y=s["pixel"];assert 0<=x<960 and 0<=y<540
                actual=s["logical_ray_at"];reproject=s["logical_reprojected"]
                assert abs(actual[0]-(ox+(x+.5)*sx))<.001 and abs(actual[1]-(oy+(y+.5)*sy))<.001
                assert ((actual[0]-reproject[0])**2+(actual[1]-reproject[1])**2)**.5<.1 and s["logical_roundtrip_error_px"]<.1
                cls=s["class"];ns=s["neighbor_sdf"];nf=s["neighbor_field_x"]
                if cls=="dry_control":assert s["source_sdf"]>2.5 and all(v>2 for v in ns) and s["new_model_luma"]==0
                elif cls=="opaque_crust_control":assert s["source_sdf"]<-.5 and s["field_x"]==0 and nf==[0,0] and s["old_model_luma"]==s["new_model_luma"]==0
                else:assert cls=="positive_skin" and s["source_sdf"]<-.5 and s["field_x"]>.22 and all(v>.12 for v in nf) and s["new_model_luma"]>s["old_model_luma"]*2+100
    return images

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root",type=pathlib.Path,required=True)
    p.add_argument("--prior",type=pathlib.Path,required=True)
    p.add_argument("--phase",choices=["headless","native"],required=True)
    p.add_argument("--out",type=pathlib.Path,required=True)
    a=p.parse_args();root=a.root;report={"source_qualified":False,"full_physical_guard_pass":False,"strict_effect_gate_pass":False,"visual_acceptance":False,"comparisons":[],"errors":[]}
    try:
        qualifier=read(root/"qualified-source.json");assert qualifier["qualified_known_source"] and not qualifier["cross_host_exact"] and qualifier["current_strict_comparator_exit"]==2
        platform=read(root/"platform.json");ps=sha(root/"platform.json");qs=sha(root/"qualified-source.json")
        assert qualifier["platform_file_sha256"]==ps and qualifier["platform"]==platform
        report.update({"source_qualified":True,"platform_sha256":ps,"source_qualification_sha256":qs})
        ref=read(a.prior);prior=zlib.decompress(base64.b64decode(ref["solver_zlib_b64"],validate=True));assert len(prior)==ref["actual_solver_raw_bytes"]==761136 and hashlib.sha256(prior).hexdigest()==ref["prior_full_actual_solver_raw_sha256"]==KNOWN_PRIOR_SOLVER
        expected=[json.loads(line) for line in prior.splitlines()];assert len(expected)==1561
        modes=("headless",) if a.phase=="headless" else ("headless","native")
        allq={}
        for mode in modes:
            assert sha(root/("platform-before-"+mode+".json"))==ps
            x,y=[actual_route(root,mode,arm,ref,expected,qs,ps) for arm in ("baseline","positive")]
            assert x["solver"]==y["solver"],(mode,"full same-host raw scene/solver rows changed")
            assert x["report"]["boundaries"]==y["report"]["boundaries"],(mode,"actual shape/state boundaries changed")
            assert x["report"]["save_after"]==y["report"]["save_after"],(mode,"actual isolated save bytes changed")
            allq[mode]=(x,y)
        report["actual_route_arms"]={mode:{arm:{k:v[k] for k in ("raw_solver_sha256","trace_raw_sha256","selected_physical_trace_sha256")} for arm,v in zip(("baseline","positive"),q)} for mode,q in allq.items()}
        if a.phase=="native":
            h,n=allq["headless"],allq["native"]
            for x,y in zip(h,n):
                assert [physical_only(r) for r in x["solver"]]==[physical_only(r) for r in y["solver"]],"actual headless/native complete physical scene mismatch"
                assert [boundary_physical(b) for b in x["report"]["boundaries"]]==[boundary_physical(b) for b in y["report"]["boundaries"]],"actual headless/native physical shape boundaries mismatch"
                assert x["report"]["save_after"]==y["report"]["save_after"],"actual headless/native save mismatch"
            report["actual_cross_phase_physical_rows_exact"]=True
        report["full_physical_guard_pass"]=True
        if a.phase=="native":
            gpu_idx,gpu=gpu_selection(root);report.update({"actual_cpu_gpu_index":gpu_idx,"actual_cpu_gpu_name":gpu})
            x,y=(v["report"] for v in allq["native"])
            assert x["initial_native_environment"]==y["initial_native_environment"] and x["terminal_native_environment"]==y["terminal_native_environment"]
            im0=verify_native_images(root,"baseline",x,gpu_idx,gpu);im1=verify_native_images(root,"positive",y,gpu_idx,gpu)
            luma=lambda v:.2126*v[0]+.7152*v[1]+.0722*v[2]
            for i,(r0,r1) in enumerate(zip(x["rows"],y["rows"])):
                assert {k:v for k,v in r0.items() if k!="sha256"}=={k:v for k,v in r1.items() if k!="sha256"},r0["label"]
                b,c=im0[r0["label"]],im1[r1["label"]];diff=ImageChops.difference(b,c);whole=sum(max(p)>=8 for p in diff.getdata())/(960*540)
                entry={"label":r0["label"],"same_exact_pose_physical_source_clock_and_roi":True,"baseline_sha256":r0["sha256"],"candidate_sha256":r1["sha256"],"whole_fraction_ge8":whole,"controls":[]}
                if i:
                    for cls in ("positive_skin","dry_control","opaque_crust_control"):
                        points=[s for s in r0["source_roi"] if s["class"]==cls];pairs=[(b.getpixel(tuple(s["pixel"])),c.getpixel(tuple(s["pixel"]))) for s in points]
                        delta=[max(abs(a-b) for a,b in zip(u,v)) for u,v in pairs];gain=[luma(v)-luma(u) for u,v in pairs]
                        fraction=sum(d>=8 and g>=5 for d,g in zip(delta,gain))/len(delta);median=statistics.median(delta)
                        # Original exact visual qualification; no tolerance changed.
                        passed=fraction>=.30 if cls=="positive_skin" else median<=3
                        entry["controls"].append({"class":cls,"n":len(points),"fraction_changed_ge8_luma_gain_ge5":fraction,"median_channel_change":median,"median_display_luma_gain":statistics.median(gain),"pass":passed})
                    entry["effect_gate_pass"]=all(c["pass"] for c in entry["controls"])
                else:entry["effect_gate_pass"]=whole>0
                report["comparisons"].append(entry)
            report["strict_effect_gate_pass"]=all(e["effect_gate_pass"] for e in report["comparisons"])
    except Exception as e:
        report["errors"].append(repr(e))
    report["hold_reason"]="Exact known host source and full legal route are independent of pixel effect. No aesthetic/GPU approval or runtime promotion."
    a.out.write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
    print(json.dumps(report,indent=2,allow_nan=False))
    return 0 if not report["errors"] and report["full_physical_guard_pass"] and (a.phase=="headless" or report["strict_effect_gate_pass"]) else 1
if __name__=="__main__":sys.exit(main())
