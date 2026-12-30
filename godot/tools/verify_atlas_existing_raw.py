#!/usr/bin/env python3
"""Verify immutable prior actual Atlas touch raw, no new browser or runtime."""
import argparse,hashlib,io,json,math,pathlib,zipfile
RUNTIME="1e68cca89e59e87dab9ff0f1462e967f7d7f3942"
RTREE="670eeddc85307123d7fb4d472418e55b08ac379f"
QA="e99e8672940e737e240d72dbbdcde2d392d7f084"
WORKFLOW="6973f730a3f9484eafaf8307c7b355204f5ac946"
RUN="52805739731"
BUILD_SHA="f447e14e078d298f05f3f97ebbf1bc21e6473ba0aff8e91db1a2a907eadcb18e"
ROUTE_SHA="47d9e03d6d3b5f1d2f0dc0e9848792c79c8eb00a929bb8463b8fc78ecf7e89cf"
def unique(pairs):
    out={}
    for k,v in pairs:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(raw):
    return json.loads(raw,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def archive(data,size,sha):
    assert len(data)==size and hashlib.sha256(data).hexdigest()==sha,"immutable artifact bytes"
    z=zipfile.ZipFile(io.BytesIO(data))
    names=z.namelist()
    assert len(names)==len(set(names)) and all(not n.startswith("/") and ".." not in pathlib.PurePosixPath(n).parts for n in names)
    assert z.testzip() is None,"actual ZIP CRC"
    return z
def verify(build_bytes,route_bytes,verifier_bytes,official_jobs):
    result={"runtime":RUNTIME,"runtime_tree":RTREE,"qa":QA,"workflow":WORKFLOW,"original_official_run":RUN,"scope":"Irish Atlas UI only; actual engine GUI readback, not visual screenshot or gameplay","status":"RED","actual_hardware_ipad":False,"public_media_eligible":False,"actual_full_partitioned_touch_matrix":False,"historical_original_verifier_red_preserved":True}
    try:
        jobs={int(r["id"]):r for r in official_jobs["jobs"]}
        assert len(jobs)==len(official_jobs["jobs"])==3
        assert jobs[163454379415]["name"]=="build" and jobs[163454379415]["status"]=="completed" and jobs[163454379415]["conclusion"]=="success"
        assert jobs[163455677013]["name"]=="routes (atlas-modal-ui, 1800)" and jobs[163455677013]["status"]=="completed" and jobs[163455677013]["conclusion"]=="success"
        assert jobs[163459431153]["name"]=="atlas_verify" and jobs[163459431153]["status"]=="completed" and jobs[163459431153]["conclusion"]=="failure"
        original=archive(verifier_bytes,1189,"2bbf151e2bbaac06b87ae55ef2083c7ebac14a50e5e080716ec950ca3a277c51")
        previous=load(original.read("atlas-ui-only.json"))
        assert previous["status"]=="RED" and previous["verification_error"]=="KeyError('key')" and previous["build_job_result"]==previous["routes_job_result"]=="success"
        build=archive(build_bytes,235842,BUILD_SHA)
        route=archive(route_bytes,1014188,ROUTE_SHA)
        seal=load(build.read("export-seal.json"))
        assert seal==load(route.read("export-seal.json")),"same exact artifact seal across independently archived build/route"
        identity=load(route.read("identity.json"))
        x=load(route.read("browser/actual-touch-e2e.json"))
        green=load(route.read("actual-route-green.json"))
        assert green["status"]=="GREEN" and x["status"]=="GREEN"
        assert identity["runtime"]==seal["runtime_commit"]==x["runtime_commit"]==RUNTIME
        assert identity["runtime_tree"]==seal["runtime_tree"]==x["runtime_tree"]==RTREE
        assert identity["qa"]==seal["qa_commit"]==x["qa_commit"]==QA
        assert str(identity["run_id"])==RUN and identity["workflow_sha"]==WORKFLOW
        assert seal["build_profile"]=="dedicated-ipad" and seal["artifact_manifest_verified"] and seal["qa_only"] and not seal["public_media_eligible"]
        assert seal["only_overlay_paths"]==["godot/project.godot","godot/scripts/web_touch_e2e_readback_qa.gd","godot/scripts/web_touch_legacy_settings_actual_probe_qa.gd","godot/scripts/web_atlas_modal_layout_probe_qa.gd"]
        assert seal["qa_atlas_probe_source_blob"]=="c4cb3dec491a90c5c3e898ea6491b02748308644" and len(seal["qa_atlas_probe_sha256"])==64
        assert x["status"]=="GREEN" and x["actual_group_complete"] and x["actual_atlas_modal_ui_only"] and x["source_export_exact_after"] and x["route_group"]=="atlas-modal-ui"
        assert not x["actual_hardware_ipad"] and not x["public_media_eligible"] and not x["actual_screenshots"] and not x["actual_screenshot_attempts"] and not x["actual_completed_geographic_stages"] and not x["actual_completed_mode_ids"]
        assert load(route.read("browser/browser-errors.json"))==[]
        responses={r["path"]:r for r in x["actual_browser_response_sha256"]}
        assert len(responses)==len(x["actual_browser_response_sha256"])==4 and set(responses)=={"index.html","index.js","index.pck","index.wasm"}
        for name,r in responses.items():
            assert r["actual_sha256"]==seal["files"][name]["sha256"] and r["actual_bytes"]==seal["files"][name]["bytes"] and r["actual_status"]==200 and r["loading_finished"] and not r["loading_failed"] and not r["cached"]
            if name in ("index.wasm","index.pck"):assert r["stream_enabled"] and r["streamed_bytes"]>0 and not r["small_body_retrieved"]
        closed=[e for e in x["actual_state_evidence"] if e["label"]=="actual-atlas-foreground"]
        nested=[e for e in x["actual_state_evidence"] if e["label"]=="actual-atlas-foreground-nested"]
        assert len(closed)==7 and len(nested)==5
        first=closed[0]["actual"];body=first["q"]["state"];entry=first["q"]["atlas_actual"]["settings_entry"]["id"]
        for e in closed+nested:
            z=e["actual"];q=z["q"];s=q["state"];p=q["atlas_actual"];entry_row=q["controls"]["settings/web_entry"]
            assert p["actual_web"] and p["qa"] and p["atlas_owns_view"] and p["atlas"]["visible"] and p["choice_overlay_visible"]==(e["label"]=="actual-atlas-foreground-nested")
            assert not p["settings_entry"]["visible"] and p["settings_entry"]["id"]==entry and p["settings_entry"]["clip"][2:]==[0,0] and not entry_row["visible"] and not entry_row["enabled"] and not p["settings_visible"]
            for key in ("stage_arrow","tire_arrow"):
                g=p[key];assert g["valid"] and g["ends_with_covered_arrow"] and g["no_old_tofu_codepoint"] and g["glyph_index"]>0 and g["advance"]>0
            assert s["actual_render_scale_3d"]==1.0 and s["body_frozen"] is True and s["scene"].endswith("descent_explore.tscn") and s["career_mode"]==3
            for key in ("scene_instance_id","world_instance_id","body_instance_id","body_position","career_save_sha256","run_id","shots","stage_score","career_selected_tire"):assert s.get(key)==body.get(key)
            assert s["map"]["selected"]==body["map"]["selected"] and q["input_counters"]["key"]==q["input_counters"]["mouse_button"]==0 and z["viewport"]["dpr"]==2
        witnesses=x["actual_dom_cancel_witnesses"]
        assert any(w["label"]=="atlas-ui-real-passive-former-settings-tap" for w in witnesses)
        assert all(m["error_logical"]<=2.5 for w in witnesses for m in w.get("actual_pointer_mapping",[]))
        # Historical verifier incorrectly indexed the DOM HTML Play row with
        # an engine control key. Distinguish exact DOM evidence from exact
        # engine rows; do not skip arbitrary unkeyed targets or dimensions.
        measured=set();dom=[];engine=[]
        for m in x["actual_measured_touch_targets"]:
            assert m["kind"]=="actionable" and m["qualifies"] is True and m["device_dpr"]==2 and m["minimum_css"]==44
            assert all(math.isfinite(m[k]) and m[k]>=44 for k in ("clipped_css_width","clipped_css_height"))
            if "key" not in m:
                assert m["path"]=="#play" and m["document"]=="initial" and "readback_seq" not in m
                dom.append(m)
            else:
                assert isinstance(m["key"],str) and m["key"] and m["path"].startswith("/root/") and m["readback_seq"]>0
                measured.add(m["key"]);engine.append(m)
        assert len(dom)==1 and len(engine)==15 and len(x["actual_measured_touch_targets"])==16
        assert {"explore/stage_open","explore/tire_open","explore/choice_back","explore/choice_row/0","explore/choice_row/1","explore/cancel_button","settings/web_entry","settings/return_button"}<=measured
        final=x["last_actual_state"];p=final["q"]["atlas_actual"];assert not p["atlas_owns_view"] and p["settings_entry"]["visible"] and p["settings_entry"]["id"]==entry and not p["settings_visible"]
        assert len([e for e in x["actual_state_evidence"] if e["label"]=="actual-atlas-modal-ui-only-completed"])==1
        result.update(status="GREEN",actual_closed_modal_samples=len(closed),actual_nested_modal_samples=len(nested),actual_settings_id=entry,actual_pck_sha256=responses["index.pck"]["actual_sha256"],actual_dom_play_css=[dom[0]["clipped_css_width"],dom[0]["clipped_css_height"]],actual_engine_targets=len(engine),minimum_engine_target_css=min(min(m["clipped_css_width"],m["clipped_css_height"]) for m in engine),measured_keys=sorted(measured))
    except Exception as exc:result["verification_error"]=repr(exc)
    return result
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--build-raw",type=pathlib.Path,required=True);p.add_argument("--route-raw",type=pathlib.Path,required=True);p.add_argument("--original-verifier-raw",type=pathlib.Path,required=True);p.add_argument("--official-jobs-json",type=pathlib.Path,required=True)
    a=p.parse_args()
    result=verify(a.build_raw.read_bytes(),a.route_raw.read_bytes(),a.original_verifier_raw.read_bytes(),load(a.official_jobs_json.read_bytes()))
    print(json.dumps(result,indent=2));raise SystemExit(result["status"]!="GREEN")
