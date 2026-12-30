#!/usr/bin/env python3
"""Aggregate independent actual tablet routes; partial GREEN never full GREEN."""
import argparse,hashlib,json,math,pathlib,struct
from PIL import Image
from web_touch_avalanche_reset import verify_planning_return, verify_fresh_countdown
from web_touch_settings_scroll import measured_scrollbar, verify_scroll_arbitration
RUNTIME="5e0d514239a48ffb754d41165f42832e9685fe7e"
RTREE="55fc5f03c57701e8f558e773384cccd6bd5d91fe"
GROUPS={"core":(),"playgrounds":("02","05","06","12"),"precision":("03","04","08","09"),"adrenaline":("07","10","11"),"preferences":(),"layout-default":(),"layout-negative":(),"geographic-swiss":(),"geographic-everest":()}
assert sorted(n for ids in GROUPS.values() for n in ids)==[f"{i:02d}" for i in range(2,13)]
PROTECTED={"index.html","index.js","index.pck","index.wasm"}
def sha_file(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
    return h.hexdigest()
def screen_manifest(rows,folder,geographic=False,native_screen=None,independent=False):
    assert rows,"no actual route screenshots"
    assert not independent or geographic
    prior_session=0;outer_sessions=set()
    for r in rows:
        path=pathlib.PurePosixPath(r["path"]);assert len(path.parts)==1 and path.suffix==".png"
        f=folder/path.name;assert f.is_file() and sha_file(f)==r["sha256"]
        with f.open("rb") as stream:h=stream.read(24)
        assert h[:8]==b"\x89PNG\r\n\x1a\n" and h[12:16]==b"IHDR"
        assert list(struct.unpack(">II",h[16:24]))==r["pixel_size"]
        with Image.open(f) as im:assert im.format=="PNG" and list(im.size)==r["pixel_size"];im.verify()
        with Image.open(f) as im:im.load()
        cap=r["actual_surface_capture"];before=r["actual_readback"];after=r["actual_readback_after"]
        assert cap["status"]=="GREEN" and cap["actual_capture_method"]==("CDP Page.startScreencast PNG; browser Target.detachFromTarget" if independent else ("CDP Page.startScreencast PNG" if geographic else "CDP Page.captureScreenshot fromSurface")) and cap["target_id"] and cap["url"]
        if geographic:
            # Partial phase evidence proves receipt only. Full GREEN requires
            # actual stop acknowledgment and original same-target post-frame.
            phase_path=pathlib.PurePosixPath(cap["actual_capture_phase_sidecar"])
            assert len(phase_path.parts)==1 and phase_path.name==cap["label"]+"-capture-phases.json"
            sidefile=folder/phase_path.name;assert sidefile.is_file() and sha_file(sidefile)==cap["actual_capture_phase_sidecar_sha256"]
            side=json.loads(sidefile.read_text());phases=side["phases"]
            assert side["status"]=="UNQUALIFIED_PHASE_EVIDENCE" and side["label"]==cap["label"] and side["actual_native_screen_initial"]==native_screen
            assert side["source_before_seq"]==cap["before_seq"] and side["source_before_frame"]==cap["before_frame"]
            assert phases==cap["actual_capture_phase_trace"] and cap["actual_capture_last_phase"]=="post_frame_verified" and "actual_capture_failure_phase" not in cap
            times=[v["elapsed_seconds"] for v in phases];assert all(math.isfinite(v) and 0<=v<=120.5 for v in times) and times==sorted(times)
            if independent:
                # The actual tiny-qualified helper reports actual first
                # frame, child ACK, server detach/stale rejection, main target.
                # No renderer stop command or fake stop-success marker.
                assert [v["phase"] for v in phases]==["native_frame_validated","frame_acknowledged","browser_detach_verified","same_main_target_verified","post_frame_verified"]
                snapshots=[v["actual_capture"] for v in phases[:4]]
                keys=("actual_capture_method","target_id","url","actual_device_dpr","expected_pixel_size","actual_pixel_size","actual_screencast_metadata","actual_screencast_session_id","actual_screencast_start_epoch","actual_outer_capture_session_id","actual_browser_attach_event","actual_raw_sha256")
                assert all(all(v[k]==cap[k] for k in keys) for v in snapshots)
                assert cap["actual_raw_sha256"]==r["sha256"]
                flags=[(v["actual_native_frame_validated"],v["actual_frame_acknowledged"],v["actual_browser_detached"],v.get("actual_main_session_still_live",False)) for v in snapshots]
                assert flags==[(True,False,False,False),(True,True,False,False),(True,True,True,False),(True,True,True,True)]
                assert all(v["actual_frame_ack_response"]=={} for v in snapshots[1:])
                outer=cap["actual_outer_capture_session_id"];assert isinstance(outer,str) and outer and outer not in outer_sessions;outer_sessions.add(outer)
                attach=cap["actual_browser_attach_event"];assert attach["sessionId"]==outer and attach["targetInfo"]["targetId"]==cap["target_id"] and attach["targetInfo"]["type"]=="page" and attach["waitingForDebugger"] is False
                for v in snapshots[2:]:
                    assert v["actual_browser_detach_command"]=="Target.detachFromTarget" and v["actual_browser_detach_response"]=={}
                    assert v["actual_detached_event"]["sessionId"]==outer and v["actual_detached_event"]["targetId"]==cap["target_id"] and "No session with given id" in v["actual_stale_session_protocol_error"]
                assert all(cap[k]==snapshots[-1][k] for k in ("actual_native_frame_validated","actual_frame_acknowledged","actual_frame_ack_response","actual_browser_detached","actual_browser_detach_command","actual_browser_detach_response","actual_detached_event","actual_stale_session_protocol_error","actual_main_session_still_live","actual_main_target_after","actual_browser_target_after"))
                assert all(v["type"]=="page" and v["targetId"]==cap["target_id"] and v["url"]==cap["url"] for v in (cap["actual_main_target_after"],cap["actual_browser_target_after"]))
                assert phases[4]["target_id"]==cap["target_id"] and phases[4]["actual_after_seq"]==cap["after_seq"] and phases[4]["actual_after_frame"]==cap["after_frame"]
            else:
                assert [v["phase"] for v in phases]==["stream_start_requested","stream_start_acknowledged","native_frame_validated","frame_ack_requested","frame_acknowledged","stream_stop_requested","stream_stop_acknowledged","same_target_verified","post_frame_verified"]
                frame=phases[2];assert frame["raw_sha256"]==r["sha256"] and frame["raw_bytes"]==f.stat().st_size
                assert all(frame["actual_capture"][k]==cap[k] for k in ("actual_capture_method","target_id","url","actual_device_dpr","expected_pixel_size","actual_pixel_size","actual_screencast_metadata","actual_screencast_session_id","actual_screencast_start_epoch"))
                assert phases[3]["actual_screencast_session_id"]==phases[4]["actual_screencast_session_id"]==cap["actual_screencast_session_id"]
                assert phases[7]["target_id"]==phases[8]["target_id"]==cap["target_id"] and phases[8]["actual_after_seq"]==cap["after_seq"] and phases[8]["actual_after_frame"]==cap["after_frame"]
            assert native_screen==cap["actual_native_screen"] and len(native_screen)==1 and native_screen[0]["devicePixelRatio"]==2 and [native_screen[0]["width"],native_screen[0]["height"]]==[1180,820]
            session=cap["actual_screencast_session_id"];assert type(session) is int and session>(0 if independent else prior_session)
            if not independent:prior_session=session
            meta=cap["actual_screencast_metadata"];assert abs(meta["deviceWidth"]-1180)<=1.5 and abs(meta["deviceHeight"]-820)<=1.5
            assert all(math.isfinite(meta[k]) for k in ("deviceWidth","deviceHeight","pageScaleFactor","offsetTop","scrollOffsetX","scrollOffsetY","timestamp"))
            assert abs(meta["pageScaleFactor"]-1.)<=1e-5 and all(abs(meta[k])<=1.5 for k in ("offsetTop","scrollOffsetX","scrollOffsetY"))
            assert math.isfinite(cap["actual_screencast_start_epoch"]) and 0<=meta["timestamp"]-cap["actual_screencast_start_epoch"]<=120.5
            vis=cap["actual_screencast_visible"];assert vis and all(r.get("visible") is True for r in vis)
            assert before["viewport"]["inner"]==after["viewport"]["inner"]==[1180,820] and before["viewport"]["dpr"]==after["viewport"]["dpr"]==2 and before["canvas"]["backing"]==after["canvas"]["backing"]==[2360,1640]
            b=before["q"]["state"];a=after["q"]["state"]
            assert all(b.get(k)==a.get(k) for k in ("actual_geographic_stage","career_mode","body_instance_id","state","explore_visible","launch_serial","camera_manual_view","body_frozen","renderer","physics_engine","physics_hz","actual_render_scale_3d","settings_values"))
            assert b["actual_render_scale_3d"]==1.0 and b["settings_values"]["quality"]==2 and b["renderer"]=="gl_compatibility" and b["physics_engine"]=="Jolt Physics" and b["physics_hz"]==120
            if cap["label"].endswith("-map-ready"):assert b["state"]=="READY" and b["explore_visible"] and b["body_frozen"]
            elif cap["label"].endswith("-launch-panel"):assert b["state"]=="READY" and not b["explore_visible"] and b["body_frozen"]
            elif cap["label"].endswith("-actual-run"):assert b["state"]=="RUNNING" and not b["body_frozen"] and b["launch_serial"]==1
            else:raise AssertionError(("unexpected geographic pixel evidence",cap["label"]))
        assert cap["actual_pixel_size"]==cap["expected_pixel_size"]==r["pixel_size"]==[round(n*cap["actual_device_dpr"]) for n in before["viewport"]["inner"]]
        assert cap["actual_device_dpr"]==2 and cap["image_sha256"]==r["sha256"] and cap["original_timeout_seconds"]==120 and cap["actual_capture_elapsed_seconds"]<=120.5
        assert cap["fresh_seq"]>cap["before_seq"] and cap["fresh_frame"]>cap["before_frame"] and cap["fresh_seq"]==before["q"]["seq"] and cap["fresh_frame"]==before["q"]["state"]["frame"]
        assert cap["after_seq"]==after["q"]["seq"] and cap["after_frame"]==after["q"]["state"]["frame"] and cap["after_seq"]>=cap["fresh_seq"] and cap["after_frame"]>=cap["fresh_frame"]
        assert before["viewport"]["inner"]==after["viewport"]["inner"] and before["canvas"]["backing"]==after["canvas"]["backing"]
        assert all(before["q"]["state"].get(k)==after["q"]["state"].get(k) for k in ("scene_instance_id","world_instance_id"))
def verify_route(folder,group,seal,qa):
    route_report=folder/"browser/actual-touch-e2e.json";x=json.loads(route_report.read_text());ids=list(GROUPS[group])
    assert x["status"]=="GREEN" and x["actual_group_complete"] is True and x["route_group"]==group and x["profile"]=="dedicated-ipad"
    assert x["runtime_commit"]==RUNTIME and x["runtime_tree"]==RTREE and x["qa_commit"]==qa
    assert x["layout_arm"]=={"layout-default":"default","layout-negative":"negative"}.get(group,"both")
    assert x["source_export_exact_after"] is True and x["actual_hardware_ipad"] is False and x["public_media_eligible"] is False
    geographic_expected={"geographic-swiss":[4],"geographic-everest":[5]}.get(group,[])
    assert x["actual_completed_geographic_stages"]==geographic_expected
    independent=group=="geographic-swiss"
    assert x["actual_capture_profile"]==("native-display-dpr2-independent-capture" if independent else ("native-display-dpr2-screencast" if geographic_expected else "existing-from-surface"))
    assert (x["actual_native_screen_initial"] is not None)==bool(geographic_expected)
    assert sorted(x["requested_mode_ids"])==sorted(ids) and sorted(x["actual_completed_mode_ids"])==sorted(ids)
    assert x["actual_touch_core"]==(group=="core") and x["actual_same_origin_persistence"]==(group=="preferences") and not x["actual_all_modes"]
    body=x["actual_browser_response_sha256"];assert len(body)==4 and {r["path"] for r in body}==PROTECTED
    assert x.get("actual_cdp_stream_report",{}).get("stream_errors")==[]
    for r in body:
        n=r["path"];expected=seal["files"][n]
        assert r["expected"]==expected and r["actual_sha256"]==expected["sha256"] and r["actual_bytes"]==expected["bytes"] and r["actual_status"]==200
        assert r["loading_finished"] and not r["loading_failed"] and not r["cached"]
        if n in ("index.html","index.js"):assert r["small_body_retrieved"] and r["small_body_hard_cap"]==1024*1024 and r["streamed_bytes"]==0 and r["actual_bytes"]<=1024*1024
        else:assert not r["small_body_retrieved"] and r["stream_enabled"] and r["streamed_bytes"]>0 and r["stream_events"]>0
    paced=x["actual_initial_paced_large_responses"];assert len(paced)==2 and {r["path"] for r in paced}=={"index.pck","index.wasm"}
    for r in paced:
        expected=seal["files"][r["path"]];n=expected["bytes"];chunks=(n+65535)//65536
        assert r["complete"] is True and r["actual_bytes_written"]==n and r["actual_sha256_written"]==expected["sha256"]
        assert r["chunk_bytes"]==65536 and r["requested_inter_chunk_delay_seconds"]==.002 and r["chunks"]==chunks and r["delay_calls"]==chunks-1
        assert r["qa_transport_pace_only"] and r["not_real_load_or_gpu_performance"]
    assert x["actual_actions"] and x["actual_measured_touch_targets"] and x["actual_state_evidence"] and x["actual_dom_cancel_witnesses"]
    assert all(r["qualifies"] for r in x["actual_measured_touch_targets"])
    labels={w["label"] for w in x["actual_state_evidence"]}
    copy_witnesses=[w["actual_touch_copy_proof"] for w in x["actual_state_evidence"] if w["label"]=="actual-touch-copy-runtime-ready"]
    assert len(copy_witnesses)>=1
    for p in copy_witnesses:
        expected=group not in ("layout-default","layout-negative")
        assert p["expected"]==expected and p["actual_feature"]["runtime_effective"]==expected and not p["actual_feature"]["saved"] and not p["actual_feature"]["default_on"]
        assert ("[F8]" not in p["actual_existing_main_menu_label"])==expected
    for w in x["actual_state_evidence"]:
        state=w["actual"]["q"]["state"]
        assert state["renderer"]=="gl_compatibility" and state["physics_engine"]=="Jolt Physics" and state["physics_hz"]==120 and state["settings_values"]["quality"]==2 and state["actual_render_scale_3d"]==1.0,(group,w["label"],state)
    bindings=x["actual_device_metrics_bindings"]
    assert bindings and bindings[0]["phase"]=="initial-before-navigation" and bindings[0]["url_at_binding"]=="about:blank"
    assert all(v["method"]=="CDP Emulation.setDeviceMetricsOverride" and v["actual_same_target_after_binding"] and v["target_id"]==bindings[0]["target_id"] for v in bindings)
    assert bindings[0]["requested"]=={"width":1180,"height":820,"deviceScaleFactor":2,"mobile":True,"screenWidth":1180,"screenHeight":820,"screenOrientation":{"type":"landscapePrimary","angle":90}}
    assert all(row["actual_surface_capture"]["target_id"]==bindings[0]["target_id"] for row in x["actual_screenshots"])
    rotation=x["actual_rotation_witnesses"]
    assert len(bindings)==len(rotation)+1
    for binding,rot in zip(bindings[1:],rotation):
        w,h=rot["requested_css_size"];assert binding["phase"]=="actual-rotation" and binding["requested"]=={"width":w,"height":h,"deviceScaleFactor":2,"mobile":True,"screenWidth":w,"screenHeight":h,"screenOrientation":{"type":"landscapePrimary" if w>h else "portraitPrimary","angle":90 if w>h else 0}}
    for rot in rotation:
        assert rot["accepted"] is True and rot["first_settled_seq"]>rot["before_seq"] and rot["final_settled_seq"]>rot["first_settled_seq"] and rot["final_frame"]>rot["before_frame"]
        good=[v for v in rot["samples"] if v["consistent"]]
        assert len(good)>=2 and good[-1]["seq"]>good[-2]["seq"] and good[-1]["frame"]>good[-2]["frame"] and good[-1]["inner"]==rot["requested_css_size"]
        owner_witness=good[-1]["actual_responsive_owner"];owner=owner_witness["actual_owner"]
        if group in ("layout-default","layout-negative"):assert not owner_witness["requested"] and owner_witness["expected_layout"]=="legacy" and not owner
        else:
            assert owner_witness["requested"] and owner["active"] and owner["portrait_enabled"] and owner["landscape_enabled"] and owner["fault"]=="" and owner["layout"]==owner_witness["expected_layout"]
            before=rot["actual_owner_before"];after=rot["actual_owner_after"]
            if before and after and before["layout"]!=after["layout"]:assert after["transitions"]==before["transitions"]+1 and after["live_cancellations"]==before["live_cancellations"]+1
        assert good[-1]["actual_minimum_target"]==good[-1]["expected_minimum_logical"] and good[-1]["backing"]==good[-1]["root_backing"]==good[-1]["shell_backing"]
    for w in x["actual_action_sheet_scroll_witnesses"]:
        assert w["actual_scroll_path"].endswith("/TouchActionsScroll") and w["actual_scroll_before"]!=w["actual_scroll_after"] and w["same_scene_no_action"] and w["actual_scroll_drag_events_delta"]>0
    if group=="core":
        assert len(rotation)>=8 and any(rot["requested_css_size"]==[1280,720] and rot["actual_owner_after"]["layout"]=="legacy" for rot in rotation),("missing actual core rotation settle witnesses",len(rotation))
        needed={"actual-ready","actual-open-mode-hub","actual-hub-visible","actual-rotation-820x1180","actual-rotation-1180x820","actual-career-selection","actual-career-return","actual-garage","actual-tire-inspection","actual-detail-view","actual-true-scale","actual-choice-sheet","actual-stage-selected","actual-stage-loaded","actual-portrait-settings-scroll-capacity","actual-slider-vertical-scroll-arbitration","actual-category-selected-WORLD","actual-category-selected-LIGHTING","actual-category-selected-FX / HUD","actual-category-selected-TOUCH","actual-settings-responsive-return","owned-launch-gui-actual-dom-cancel","two-finger-owned-launch-actual-dom-cancel","actual-rotation-cancels-owner","actual-post-rotation-no-stuck-owner","actual-touch-slider-changed-scene/aim_slider","actual-touch-slider-restored-scene/aim_slider","actual-touch-slider-changed-scene/power_slider","actual-touch-slider-restored-scene/power_slider","actual-natural-motion","actual-natural-scored-hit","actual-touch-camera","actual-touch-retry","actual-return-ready"}
        assert needed<=labels,("missing actual core witness",sorted(needed-labels))
        portraits=[w for w in x["actual_state_evidence"] if w["label"]=="actual-portrait-settings-scroll-capacity"];assert len(portraits)==1
        portrait=portraits[0];cap=measured_scrollbar(portrait["actual"]);assert cap==portrait["actual_scrollbar"] and portrait["actual"]["viewport"]["inner"]==[820,1180]
        sw=[w for w in x["actual_state_evidence"] if w["label"]=="actual-slider-vertical-scroll-arbitration"];assert len(sw)==1
        w=sw[0];proof=verify_scroll_arbitration(w["actual_settings_scroll_before"],w["actual"]);assert proof==w["actual_settings_scroll_arbitration"]
        if cap["capacity"]<=.1:
            short=[w for w in x["actual_state_evidence"] if w["label"]=="actual-settings-short-overflow"];assert len(short)==1 and measured_scrollbar(short[0]["actual"])==short[0]["actual_scrollbar"] and short[0]["actual_scrollbar"]["capacity"]>.1
            assert proof["actual_viewport_css"]==[960,540] and any(r["path"]=="07a-settings-portrait-full-fit.png" for r in x["actual_screenshots"]) and any(r["path"]=="07a-settings-short-scroll.png" for r in x["actual_screenshots"])
            original=portrait["actual"]["q"]["state"];short_state=short[0]["actual"]["q"]["state"]
            assert all(original[k]==short_state[k] for k in ("settings_values","settings_file_sha256","career_save_sha256","actual_render_scale_3d"))
        else:assert proof["actual_viewport_css"]==[820,1180] and any(r["path"]=="07a-settings-portrait-scroll.png" for r in x["actual_screenshots"])
    elif group=="preferences":
        assert {"actual-absent-default-on","actual-same-origin-restart-explicitFalse","actual-same-origin-restart-explicitTrue","actual-same-origin-restart-inheritNone","actual-legacy-settings-entry","actual-legacy-experiments-open","actual-legacy-category-touch","actual-legacy-category-ready","actual-legacy-save-preference-explicitTrue","actual-legacy-experiment-back","actual-legacy-settings-back","actual-legacy-settings-return","actual-legacy-settings-closed"}<=labels,labels
        legacy=x["actual_legacy_settings_witnesses"]
        expected=["settings/web_entry","settings/experimental_button","settings/category/3","settings/experiment/touch_first_controls","settings/experimental_back","settings/return_button"]
        assert [r["key"] for r in legacy]==expected
        for r in legacy:
            p=r["actual_legacy_owner"];t=r["original_target"];g=p["geometry"]
            assert p["legacy_layout_active"] and p["legacy_entry_same_original"] and not p["actual_direct_adapter_present"] and not p["actual_direct_requested"] and p["actual_mouse_from_touch"] and not p["actual_touch_from_mouse"]
            assert p["actual_quality"]==2 and p["actual_render_scale"]==1.0 and g["qualified"] and g["touch_points"]>0
            assert t["id"] and t["path"] and t["actionable_44_css"] and t["full_logical"] and min(t["clipped_css"][2:])>=44 and min(r["independent_driver_css"][2:])>=44
            assert max(abs(a-b) for a,b in zip(t["clipped_css"],r["independent_driver_css"]))<=.75
            ds=r["trusted_dom_start"];de=r["trusted_dom_end"];ep=r["engine_press"];er=r["engine_release"];em=r["engine_mouse"]
            assert len(ds)==len(de)==len(ep)==len(er)==1 and ds[0]["trusted"] and de[0]["trusted"]
            assert len(ds[0]["changed"])==len(de[0]["changed"])==1 and ds[0]["changed"][0]["identifier"]==de[0]["changed"][0]["identifier"]==ep[0]["index"]==er[0]["index"]
            assert len(em)==2 and [v["pressed"] for v in em]==[True,False] and all(v["button"]==1 for v in em)
            assert all(v["error_logical"]<=2.5 for v in r["actual_pointer_mapping"]) and len(r["actual_pointer_mapping"])==2
        by={w["label"]:w["actual"]["q"]["legacy_settings_actual"] for w in x["actual_state_evidence"] if w["label"] in ("actual-absent-default-on","actual-same-origin-restart-explicitFalse","actual-same-origin-restart-explicitTrue","actual-same-origin-restart-inheritNone")}
        for label,p in by.items():
            direct=label!="actual-same-origin-restart-explicitFalse"
            assert p["actual_direct_requested"]==p["actual_direct_adapter_present"]==direct and p["legacy_layout_active"]==(not direct) and p["actual_mouse_from_touch"]==(not direct)
        assert len(by)==4
        for w in x["actual_state_evidence"]:
            if w["label"] in by:
                proof=w["actual_touch_copy_proof"];expected=w["label"]!="actual-same-origin-restart-explicitFalse"
                assert proof["expected"]==proof["actual_feature"]["runtime_effective"]==expected and not proof["actual_feature"]["saved"] and ("[F8]" not in proof["actual_existing_main_menu_label"])==expected
    elif group in ("layout-default","layout-negative"):
        assert len(rotation)==2 and {"actual-responsive-owner-ready","actual-control-hub-open","actual-control-hub-visible","actual-rotation-820x1180","actual-rotation-1180x820","actual-control-career-selection","actual-control-career-return"}<=labels
    elif group in ("geographic-swiss","geographic-everest"):
        index=geographic_expected[0];tag="geographic-"+str(index)
        required={tag+"-"+s for s in ("hub","hub-open","explore-loaded","map-open","stage-list","stage-list-open","select","stage-selected","true-scale-ready","map-close","actual-launch-panel","held-launch-actual-owner-start","held-launch-actual-dom-cancel","normal-launch","actual-motion","actual-camera","natural-result","actual-retry","map-reopened","map-closed","ready-back","return-hub","hub-return")}
        required|={"actual-touch-slider-changed-scale_launch/aim_slider","actual-touch-slider-restored-scale_launch/aim_slider","actual-touch-slider-changed-scale_launch/power_slider","actual-touch-slider-restored-scale_launch/power_slider"}
        assert required<=labels,(group,sorted(required-labels))
        # One original trusted tap per heavyweight destination. The existing
        # shared 300s load budget covers raw receipt and semantic result.
        # Old split tap labels are superseded by these stronger paired witnesses.
        for transition_label in (tag+"-explore-loaded",tag+"-true-scale-ready"):
            matches=[w for w in x["actual_state_evidence"] if w["label"]==transition_label]
            assert len(matches)==1
            witness=matches[0];receipt=witness["actual_transition_raw_receipt"];page=witness["actual"];packet=page["raw_receipt"];q=page["q"]
            elapsed=witness["actual_transition_elapsed_seconds"];assert 0<=elapsed<=300
            assert receipt["actual_raw_receipt_schema"]==packet["schema"]==1 and receipt["actual_full_input_match"] and receipt["actual_counter_match"]
            events=receipt["actual_events"];prev=receipt["prior_full_input_seq"]
            assert len(events)==2 and [v["seq"] for v in events]==[prev+1,prev+2] and receipt["after_raw_seq"]==packet["seq"]==prev+2
            assert [v["kind"] for v in events]==["touch_press","touch_release"] and events[0]["index"]==events[1]["index"] and [v["pressed"] for v in events]==[True,False] and all(not v["canceled"] for v in events)
            assert [v for v in packet["rows"] if v["seq"]>prev]==events and packet["counters"]==q["input_counters"]
            assert [{k:v for k,v in row.items() if k!="engine_monotonic_ms"} for row in events]==[row for row in q["input_history"] if row["seq"]>prev]
            assert all(type(v["engine_monotonic_ms"]) is int and v["engine_monotonic_ms"]>=0 for v in events) and events[1]["engine_monotonic_ms"]>=events[0]["engine_monotonic_ms"]
            normal=[w for w in x["actual_dom_cancel_witnesses"] if w["label"]==transition_label and w.get("kind")=="ordinary genuine release"];assert len(normal)==1
            n=normal[0];assert n["dom_identifier"]==events[0]["index"] and n["engine_press"]==[{k:v for k,v in events[0].items() if k!="engine_monotonic_ms"}] and n["engine_release"]==[{k:v for k,v in events[1].items() if k!="engine_monotonic_ms"}]
            assert len(n["actual_pointer_mapping"])==2 and all(v["error_logical"]<=2.5 for v in n["actual_pointer_mapping"])
        by={w["label"]:w["actual"]["q"]["state"] for w in x["actual_state_evidence"]}
        actual_panel=next(w["actual"]["q"]["controls"] for w in x["actual_state_evidence"] if w["label"]==tag+"-actual-launch-panel")
        assert actual_panel["scale_launch/tip"]["visible"] and "TAP LAUNCH" in actual_panel["scale_launch/tip"]["text"] and not any(k in actual_panel["scale_launch/tip"]["text"].upper() for k in ("F7","A/D","W/S","SPACE RELEASE","SPACE LAUNCH"))
        assert actual_panel["scale_launch/garage_button"]["text"].strip()=="MAP" and not actual_panel.get("swiss_career_launch/launch_button",{}).get("visible",False)
        start=by[tag+"-true-scale-ready"];press=by[tag+"-held-launch-actual-owner-start"];cancel=by[tag+"-held-launch-actual-dom-cancel"];motion=by[tag+"-actual-motion"];result=by[tag+"-natural-result"];reset=by[tag+"-actual-retry"]
        expected_path="swiss_nextgen_stage.tscn" if index==4 else "everest_nextgen_stage.tscn"
        assert start["scene"].endswith(expected_path) and all(t["actual_geographic_stage"]==index and t["career_mode"]==3 for t in (start,press,cancel,motion,result,reset))
        assert start["shots_left"]==press["shots_left"]==cancel["shots_left"]==5 and start["launch_serial"]==press["launch_serial"]==cancel["launch_serial"]==0 and start["actual_geographic_launch_events"]==press["actual_geographic_launch_events"]==cancel["actual_geographic_launch_events"]==0
        assert start["body_instance_id"]==press["body_instance_id"]==cancel["body_instance_id"]==motion["body_instance_id"]==result["body_instance_id"]
        assert start["body_frozen"] and cancel["body_frozen"] and not motion["body_frozen"] and result["body_frozen"] and reset["body_frozen"]
        assert motion["state"]=="RUNNING" and motion["shots_left"]==4 and motion["launch_serial"]==motion["actual_geographic_launch_events"]==1 and motion["physics_tick"]>cancel["physics_tick"]
        cam=by[tag+"-actual-camera"];assert cam["camera_manual_view"]==(motion["camera_manual_view"]+1)%4 and cam["launch_serial"]==1
        assert result["state"] in ("RUN COMPLETE","OFF MAP") and result["launch_serial"]==1 and result["path_length"]>.25
        assert reset["state"]=="READY" and reset["shots_left"]==5 and reset["body_instance_id"]!=result["body_instance_id"] and reset["stage_score"]==reset["hit_ids"]==0
        assert len({t["career_save_sha256"] for t in (start,press,cancel,motion,result,reset,by[tag+"-hub-return"])})==1
    else:
        specific={
            "02":{"actual-world-dom-cancel-avalanche","actual-world-drag-cancel-avalanche","actual-once-world-placement-avalanche","matrix-real-storm-release","matrix-storm-camera","matrix-storm-reset","matrix-storm-fresh-countdown","matrix-storm-retry-planning"},
            "05":{"actual-world-dom-cancel-creator","actual-world-drag-cancel-creator","actual-once-world-placement-creator","matrix-creator-running","matrix-creator-camera","matrix-creator-stop"},
            "06":{"matrix-lab-motion","matrix-lab-camera","matrix-lab-reset"},
            "12":{"matrix-real-explore-map","actual-map-pinch-zoom","actual-map-pair-dom-cancel","actual-map-pan","matrix-explore-running","matrix-explore-camera"}}
        for n in ids:
            needed={"matrix-select-"+n,"matrix-loaded-"+n,"matrix-return-confirmed-"+n}
            needed|=specific.get(n,{"matrix-real-trial-motion-"+n,"matrix-trial-camera-"+n,"matrix-trial-reset-"+n})
            if n=="03":needed.add("actual-held-bowling-charge-actual-dom-cancel")
            assert needed<=labels,(n,"missing actual mode witness",sorted(needed-labels))
            if n=="02":
                for label,check in (("matrix-storm-reset",verify_planning_return),("matrix-storm-fresh-countdown",verify_fresh_countdown),("matrix-storm-retry-planning",verify_planning_return)):
                    rows=[w for w in x["actual_state_evidence"] if w["label"]==label];assert len(rows)==1
                    w=rows[0];assert check(w["actual_avalanche_before"],w["actual"])==w["actual_avalanche_lifecycle"]
                first=next(w["actual_avalanche_lifecycle"] for w in x["actual_state_evidence"] if w["label"]=="matrix-storm-reset")
                assert first["before_released"]>0
    screen_manifest(x["actual_screenshots"],route_report.parent,bool(geographic_expected),x["actual_native_screen_initial"],independent)
    if geographic_expected:
        prefix="geographic-"+str(geographic_expected[0]);assert [r["path"] for r in x["actual_screenshots"]]==[prefix+s+".png" for s in ("-map-ready","-launch-panel","-actual-run")]
    attempts=x["actual_screenshot_attempts"]
    assert len(attempts)==len(x["actual_screenshots"]) and all(r["status"]=="GREEN" for r in attempts)
    assert len({r["label"] for r in attempts})==len(attempts)
    assert {r["label"]+".png" for r in attempts}=={r["path"] for r in x["actual_screenshots"]}
    return {"group":group,"status":"GREEN","completed_mode_ids":x["actual_completed_mode_ids"],"actual_geographic_stages":x["actual_completed_geographic_stages"],"actual_core":x["actual_touch_core"],"actual_persistence":x["actual_same_origin_persistence"],"actual_pck_sha256":next(r["actual_sha256"] for r in body if r["path"]=="index.pck"),"actual_route_report_sha256":sha_file(route_report),"actual_screenshots":len(x["actual_screenshots"])}
def main():
    p=argparse.ArgumentParser();p.add_argument("--seal",type=pathlib.Path,required=True);p.add_argument("--routes",type=pathlib.Path,required=True);p.add_argument("--qa",required=True);p.add_argument("--build-result",required=True);p.add_argument("--routes-result",required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    result={"runtime":RUNTIME,"runtime_tree":RTREE,"qa":a.qa,"actual_hardware_ipad":False,"public_media_eligible":False,"status":"RED","build_job_result":a.build_result,"routes_job_result":a.routes_result,"groups":[]}
    try:
        seal=json.loads(a.seal.read_text());assert seal["runtime_commit"]==RUNTIME and seal["runtime_tree"]==RTREE and seal["qa_commit"]==a.qa
        assert seal["build_profile"]=="dedicated-ipad" and seal["artifact_manifest_verified"] and seal["qa_only"] and not seal["public_media_eligible"]
        assert seal["only_overlay_paths"]==["godot/project.godot","godot/scripts/web_touch_e2e_readback_qa.gd","godot/scripts/web_touch_legacy_settings_actual_probe_qa.gd"]
        assert seal["qa_legacy_probe_source_blob"]==seal["runtime_pins"]["godot/tests/legacy_tablet_settings_actual_probe.gd"] and len(seal["qa_legacy_probe_sha256"])==64
        expected_names={"tablet-web-touch-partition-"+g+"-raw" for g in GROUPS}
        actual_names={p.name for p in a.routes.iterdir() if p.is_dir()}
        if actual_names!=expected_names:result["artifact_set_mismatch"]={"actual":sorted(actual_names),"expected":sorted(expected_names)}
        for group in GROUPS:
            try:result["groups"].append(verify_route(a.routes/("tablet-web-touch-partition-"+group+"-raw"),group,seal,a.qa))
            except Exception as exc:result["groups"].append({"group":group,"status":"RED","error":repr(exc)})
        assert a.build_result=="success" and a.routes_result=="success",("official build/route jobs not all green",a.build_result,a.routes_result)
        assert "artifact_set_mismatch" not in result
        assert all(r["status"]=="GREEN" for r in result["groups"])
        assert len({r["actual_pck_sha256"] for r in result["groups"]})==1
        assert sorted(n for r in result["groups"] for n in r["completed_mode_ids"])==[f"{i:02d}" for i in range(2,13)]
        assert sorted(n for r in result["groups"] for n in r["actual_geographic_stages"])==[4,5]
        assert sum(r["actual_core"] for r in result["groups"])==sum(r["actual_persistence"] for r in result["groups"])==1
        result.update(status="GREEN",actual_full_partitioned_touch_matrix=True,actual_mode_count=11,actual_geographic_explore_stages=[4,5],actual_pck_sha256=seal["files"]["index.pck"]["sha256"])
    except Exception as exc:
        result["aggregate_error"]=repr(exc)
    finally:
        a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps(result,indent=2));assert result["status"]=="GREEN"
if __name__=="__main__":main()
