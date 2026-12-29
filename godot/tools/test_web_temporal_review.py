"""Held focused actual Web replay, no default run or workflow integration."""
import argparse
import functools
import hashlib
import http.server
import json
from pathlib import Path
import tempfile
import threading
import time
import re

from validate_web_temporal_review import validate_capture, exact_pose_pairs, validate_engine_console, ENGINE_IDENTITY
from test_web import validate_terminal, validate_shadow_projection
from validate_web_legal_launch_route import ROUTE as LEGAL_UI_ROUTE,FLAGS as LEGAL_ROUTE_FLAGS,controls as validate_controls,validate_ui_input,validate_contact
from measure_web_temporal_raster import measure
from validate_web_temporal_clock_witness import validate_clock
from web_export_provenance import (CORE_FILES, verify_export, expected_shell,
    expected_served_files, verify_served_files, verify_transport, digest_bytes)

ARMS = {
    "circle": [
        ("stock", [], ""),
        ("positive", ["--web-stable-shape-bounds"], ""),
        ("negative", ["--web-stable-shape-bounds", "--no-web-stable-shape-bounds"], ""),
    ],
    "sampling": [
        ("stock", [], ""),
        ("positive", [], "&web-native-sampling-review=1"),
        ("negative", [], "&web-native-sampling-review=1&no-web-native-sampling-review=1"),
    ],
}


def sha(path):
    digest=hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda:f.read(1024*1024),b""):digest.update(chunk)
    return digest.hexdigest()


def stage_shell(source, target, flags):
    target.mkdir()
    for path in source.iterdir():
        if path.name!="index.html":
            (target/path.name).symlink_to(path.resolve(), target_is_directory=path.is_dir())
    (target/"index.html").write_bytes(expected_shell(source,flags))

def actual_impact(status):
    return (status.get("run_id")==1 and status.get("stage_score",0)>0
            and status.get("career_unique_hits",0)>0 and status.get("audio_events",0)>0)


def progress_row(status, elapsed):
    events=status.get("qa_descent_events",{})
    return {"elapsed_wall_s":elapsed,"run_id":status["run_id"],"state":status["state"],
            "tick":status["tick"],"distance":status["distance"],"stage_score":status["stage_score"],
            "career_unique_hits":status["career_unique_hits"],"audio_events":status["audio_events"],
            "countdown_seen":events.get("career_auto_countdown",{}).get("run_id")==1,
            "auto_return_seen":events.get("career_auto_return",{}).get("run_id")==1}


def monitor_actual_route(page,samples,path,timeout):
    """Observe actual impact and natural terminal under a single unchanged route bound.

    Record a bounded raw sample every existing 5-second poll, immediately
    flushed, so even timeout retains real progress and final status.
    No artificial hit, input, camera, clock or terminal mutation.
    """
    start=time.monotonic()
    deadline=start+max(timeout,2700)
    last_tick=-1
    last_progress=start
    count=0
    with path.open("w") as trace:
        while True:
            result=page.evaluate("window.__tireChaosStatus")
            now=time.monotonic()
            samples["route_last_status"]=result
            assert type(result) is dict and result.get("run_id")==1,"actual legal run lost"
            row=progress_row(result,now-start)
            trace.write(json.dumps(row,separators=(",",":"))+"\n")
            trace.flush()
            count+=1
            assert count<=1024,"bounded actual route progress rows"
            if "impact" not in samples and actual_impact(result):
                samples["impact"]=result
            if row["countdown_seen"]:
                samples["route_stop_reason"]="actual_natural_countdown"
                return result
            tick=row["tick"]
            if tick>last_tick:last_tick=tick;last_progress=now
            if now>deadline or now-last_progress>90:
                samples["route_stop_reason"]="actual_route_wall_timeout" if now>deadline else "actual_no_physics_progress"
                raise TimeoutError("actual natural route did not finish")
            page.wait_for_timeout(5000)


def capture_then_terminal(capture, terminal, record_capture_failure):
    """Continue an already-launched actual route even if capture is RED.

    Neither a later natural terminal nor autoREADY can turn a failed
    capture into a success manifest. Terminal timeout/failure remains RED.
    """
    capture_error=None
    witness=None
    try:
        witness=capture()
    except Exception as error:
        capture_error=error
        record_capture_failure(error)
    try:
        terminal()
    except Exception as error:
        if capture_error is not None:
            raise error from capture_error
        raise
    if capture_error is not None:
        raise RuntimeError("actual natural route terminal verified; capture gate remains RED") from capture_error
    return witness


def arm_run(browser,url,arm_dir,mode,scale,timeout,expected_circle,expected_served,aligned_launch=False,legal_ui_route=None):
    arm_dir.mkdir()
    context=browser.new_context(viewport={"width":960,"height":540},device_scale_factor=1)
    page=context.new_page()
    events=[]; failures=[]; samples={}
    page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"))
    page.on("pageerror",lambda e:failures.append(str(e)))
    page.on("requestfailed",lambda req:failures.append(str(req.failure)))
    page.on("response",lambda rsp:failures.append(f"{rsp.status} {rsp.url}") if rsp.status>=400 else None)
    def wait(expr,label,limit=timeout):
        page.wait_for_function(expr,timeout=limit*1000)
        data=page.evaluate("window.__tireChaosStatus")
        samples[label]=data
        return data
    try:
        # Independently stream every actual local HTTP output, not merely the
        # four primary files. Reserved build-manifest and temporary launcher
        # are both bound to the exact original export. Then record the
        # actual Playwright navigation response from the browser itself.
        samples["transport"]={"served_files":verify_served_files(url.split("?",1)[0],expected_served)}
        response=page.goto(url,wait_until="domcontentloaded",timeout=60000)
        assert response is not None,"missing actual browser navigation response"
        samples["transport"]["navigation"]={"status":response.status,
            "exact_url":response.url==url,"method":response.request.method,
            "body":digest_bytes(response.body())}
        verify_transport(samples["transport"],expected_served)
        page.locator("#play").click(timeout=15000)
        ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.shadow_projection?.hero_visible===true',"ready")
        assert ready["renderer"]=="gl_compatibility" and ready["physics_engine"]=="Jolt Physics"
        assert ready["settings_quality"]==2 and abs(ready["render_scale"]-scale)<1e-5
        validate_shadow_projection(ready,require_hero=True)
        samples["device"]=page.evaluate("""()=>{let canvas=document.querySelector('#canvas');let gl=canvas.getContext('webgl2');if(!gl) return null;let ext=gl.getExtension('WEBGL_debug_renderer_info');return {user_agent:navigator.userAgent,renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),vendor:ext?gl.getParameter(ext.UNMASKED_VENDOR_WEBGL):gl.getParameter(gl.VENDOR),canvas:[canvas.width,canvas.height],pixel_ratio:window.devicePixelRatio,gpu_timer_available:!!gl.getExtension('EXT_disjoint_timer_query_webgl2'),webgl2_context:gl instanceof WebGL2RenderingContext,gl_version:gl.getParameter(gl.VERSION),glsl_version:gl.getParameter(gl.SHADING_LANGUAGE_VERSION)}}""")
        assert samples["device"] and samples["device"]["renderer"]
        assert isinstance(browser.version,str) and browser.version.strip(),"actual Playwright browser.version required"
        samples["device"]["browser_version"]=browser.version
        validate_engine_console(events,samples["device"])
        if legal_ui_route is not None:
            assert legal_ui_route==LEGAL_UI_ROUTE and aligned_launch
            assert ready["world_preview_active"] is True and ready["world_preview_flags"]==LEGAL_ROUTE_FLAGS
            route=ready["qa_legal_launch_route"]
            control=validate_controls(route["controls"])
            assert not route["input"]["press"] and not route["input"]["release"] and not route["input"]["armed"]
            assert page.evaluate("window.__tireChaosTemporal.ready")==0,"actual READY capture started before legal route arm"
            # One ordinary real DOM pointer click on the engine-reported
            # range rect. No JS setters, game mutation, or launch call.
            x,y,w,h=control["power"]["rect"]
            box=page.locator("#canvas").bounding_box()
            assert box and box["width"]>0 and box["height"]>0 and w*box["width"]>20
            px=box["x"]+(x+w)*box["width"]-2
            py=box["y"]+(y+h*.5)*box["height"]
            assert x+w*.9<=(px-box["x"])/box["width"]<x+w
            samples["actual_legal_ui_dom_pointer"]={"control":control,"canvas_box":box,"position_css":[px,py],"single_click":True}
            page.mouse.click(px,py)
            wait('()=>!!window.__tireChaosTemporal?.legal_ui_route || !!window.__tireChaosTemporal?.error',"legal_ui_armed")
            assert page.evaluate("window.__tireChaosTemporal.error")==""
            legal_input=page.evaluate("window.__tireChaosTemporal.legal_ui_route")
            samples["actual_legal_ui_input"]=validate_ui_input(legal_input)
        # Explicit aligned QA only: queue a real DOM Space before completion
        # of READY capture so Godot delivers the actual pair at its final
        # recorded READY draw. Ordinary unaligned input remains unchanged.
        if aligned_launch:
            assert page.evaluate("window.__tireChaosTemporal.ready")<60,"missed actual READY input queue window"
            page.locator("#canvas").focus()
            page.keyboard.press("Space")
            wait('()=>!!window.__tireChaosTemporal?.alignment?.request_release || !!window.__tireChaosTemporal?.error',"aligned_request")
            assert page.evaluate("window.__tireChaosTemporal.error")== ""
        wait('()=>window.__tireChaosTemporal?.ready===60 || !!window.__tireChaosTemporal?.error',"ready_capture")
        assert page.evaluate("window.__tireChaosTemporal.error")== ""
        if aligned_launch:
            wait('()=>!!window.__tireChaosTemporal?.alignment?.launch || !!window.__tireChaosTemporal?.error',"aligned_launch")
            assert page.evaluate("window.__tireChaosTemporal.error")== ""
        else:
            page.locator("#canvas").focus()
            page.keyboard.press("Space")
        if legal_ui_route is not None:
            samples["actual_legal_ui_alignment"]=page.evaluate("window.__tireChaosTemporal.alignment")
        moving=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4',"moving")
        validate_shadow_projection(moving)
        def capture_phase():
            wait('()=>window.__tireChaosTemporal?.running===60 || !!window.__tireChaosTemporal?.error',"moving_capture")
            payload=page.evaluate("window.__tireChaosTemporal")
            # Save unaltered actual raw evidence even on validation failure.
            (arm_dir/"capture.json").write_text(json.dumps(payload))
            witness=validate_capture(payload,mode,scale,arm_dir,expected_circle,require_aligned=aligned_launch,expected_ui_route=legal_ui_route)
            (arm_dir/"validated.json").write_text(json.dumps(witness,indent=2))
            if mode in ("images","inspection","inspection-dust-control","inspection-shadow-contribution"):(arm_dir/"raster-diagnostics.json").write_text(json.dumps(measure(witness["rows"],arm_dir),indent=2))
            return witness
        def terminal_phase():
            result=monitor_actual_route(page,samples,arm_dir/"route-progress.jsonl",timeout)
            events_map=result["qa_descent_events"]
            samples["result"]=result
            if legal_ui_route is not None:
                samples["actual_legal_ui_contact"]=validate_contact(result,samples["actual_legal_ui_alignment"],samples["actual_legal_ui_input"])
            validate_terminal(events_map["run_complete"],events_map["career_auto_countdown"],ready)
            returned=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.shots===4 && window.__tireChaosStatus?.qa_descent_events?.career_auto_return?.run_id===1',"auto_ready")
            countdown=events_map["career_auto_countdown"]
            autoreturn=returned["qa_descent_events"]["career_auto_return"]
            assert autoreturn["frame"]>=countdown["frame"] and abs(autoreturn["data"]["delay_real_s"]-3)<.02
            assert "career_auto_cancel" not in returned["qa_descent_events"] and returned["stage_score"]==countdown["data"]["score"] and returned["career_unique_hits"]==countdown["data"]["hits"] and returned["tire_speed"]==0
            samples["terminal_physical_verified"]=True
            if legal_ui_route is not None:
                assert validate_contact(returned,samples["actual_legal_ui_alignment"],samples["actual_legal_ui_input"])==samples["actual_legal_ui_contact"],"actual first direct source witness retained after natural autoREADY"
            assert "impact" in samples and actual_impact(samples["impact"]), "actual hit/score/audio not observed during natural route"
            bad=[s for s in events if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
            assert not bad and not failures,(bad,failures)
            validate_engine_console(events,samples["device"])
            if legal_ui_route is not None:
                clock=page.evaluate("window.__tireChaosTemporalClock")
                samples["actual_clock_summary"]=validate_clock(clock,samples["actual_legal_ui_alignment"]["launch"],samples["actual_legal_ui_contact"])
            samples["terminal_verified"]=True
        def record_capture_failure(error):
            samples["capture_failure"]={"type":type(error).__name__,"message":str(error)}
            # Retain exact available raw capture before the natural route
            # continues. A dead context is not a fabricated terminal.
            if not (arm_dir/"capture.json").exists():
                try:
                    raw=page.evaluate("window.__tireChaosTemporal")
                    (arm_dir/"capture.json").write_text(json.dumps(raw))
                except Exception as recovery_error:
                    samples["capture_failure"]["raw_recovery_error"]=str(recovery_error)
            (arm_dir/"capture-failure.json").write_text(json.dumps(samples["capture_failure"],indent=2))
        samples["terminal_verified"]=False
        samples["terminal_physical_verified"]=False
        # The real RUNNING and distance>4 witness above is mandatory before
        # attempting this continuation. No relaunch, pause or body/clock change.
        witness=capture_then_terminal(capture_phase,terminal_phase,record_capture_failure)
        return witness,samples["device"],samples["transport"]
    finally:
        try:
            clock=page.evaluate("window.__tireChaosTemporalClock")
            if clock is not None:(arm_dir/"actual-callback-clock.json").write_text(json.dumps(clock))
        except Exception as clock_error:
            samples["actual_clock_readback_error"]=str(clock_error)
        try:
            if not (arm_dir/"capture.json").exists():
                payload=page.evaluate("window.__tireChaosTemporal")
                (arm_dir/"capture.json").write_text(json.dumps(payload))
        except Exception as error:
            failures.append(str(error))
        try:
            samples["last_observed_status"]=page.evaluate("window.__tireChaosStatus")
        except Exception as error:
            samples["last_observed_status_error"]=str(error)
        (arm_dir/"status.json").write_text(json.dumps(samples,indent=2))
        (arm_dir/"console.json").write_text(json.dumps({"events":events,"failures":failures},indent=2))
        context.close()


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--dist",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--pck-sha256",required=True)
    parser.add_argument("--experiment",choices=ARMS,required=True)
    parser.add_argument("--mode",choices=("images","timing","inspection","inspection-dust-control","inspection-shadow-contribution"),required=True)
    parser.add_argument("--device",choices=("software","hardware"),required=True)
    parser.add_argument("--chromium")
    parser.add_argument("--timeout",type=int,default=300)
    parser.add_argument("--order",choices=("forward","reverse"),default="forward")
    parser.add_argument("--arm",choices=("stock","positive","negative"),help="isolated one-arm QA only")
    parser.add_argument("--source-sha",help="exact checked-out QA source, required with --arm")
    parser.add_argument("--aligned-launch",action="store_true",help="explicit isolated circle image QA input delivery at final READY draw")
    parser.add_argument("--legal-ui-route",choices=(LEGAL_UI_ROUTE,),help="explicit real public UI original destructive route")
    args=parser.parse_args()
    if args.arm and (not args.source_sha or re.fullmatch(r"[0-9a-f]{40}",args.source_sha) is None):
        parser.error("--arm requires exact lowercase --source-sha")
    if args.aligned_launch and (not args.arm or args.mode not in ("images","inspection","inspection-dust-control","inspection-shadow-contribution") or (args.mode=="images" and args.experiment!="circle")):
        parser.error("--aligned-launch requires an isolated circle image arm or separate inspection experiment")
    if args.mode in ("inspection","inspection-dust-control","inspection-shadow-contribution") and not args.aligned_launch:parser.error("--mode inspection requires explicit aligned launch")
    if args.legal_ui_route is not None and (not args.aligned_launch or not args.arm or args.mode not in ("images","inspection","inspection-shadow-contribution")):parser.error("--legal-ui-route requires explicit isolated aligned original image/inspection arm")
    args.out.mkdir(parents=True,exist_ok=False)
    export_provenance=verify_export(args.dist)
    export_hashes={name:export_provenance["files"][name]["sha256"] for name in CORE_FILES}
    assert export_hashes["index.pck"]==args.pck_sha256
    from playwright.sync_api import sync_playwright
    results={}; devices={}; transports={}; served={}
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)
        for arm,flags,_ in ARMS[args.experiment]:
            stage_shell(args.dist,folder/arm,flags)
            assert sha(folder/arm/"index.pck")==args.pck_sha256
            shell=expected_shell(args.dist,flags)
            assert (folder/arm/"index.html").read_bytes()==shell
            served[arm]=expected_served_files(export_provenance,shell)
        server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
        threading.Thread(target=server.serve_forever,daemon=True).start()
        try:
            with sync_playwright() as pw:
                options=["--no-sandbox","--disable-dev-shm-usage"]
                if args.device=="software":options+=["--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"]
                browser=pw.chromium.launch(executable_path=args.chromium,headless=True,args=options)
                arms=ARMS[args.experiment]
                if args.order=="reverse":arms=list(reversed(arms))
                if args.arm:arms=[x for x in arms if x[0]==args.arm]
                for arm,_,query in arms:
                    scale=1.0 if args.experiment=="sampling" and arm=="positive" else .8
                    aligned_query="&temporal-aligned-launch=1" if args.aligned_launch else ""
                    route_query="&temporal-ui-route="+args.legal_ui_route if args.legal_ui_route is not None else ""
                    url=f"http://127.0.0.1:{server.server_port}/{arm}/?qa=1&temporal-review={args.mode}{query}{aligned_query}{route_query}"
                    results[arm],devices[arm],transports[arm]=arm_run(browser,url,args.out/arm,args.mode,scale,args.timeout,args.experiment=="circle" and arm=="positive",served[arm],aligned_launch=args.aligned_launch,legal_ui_route=args.legal_ui_route)
                browser.close()
        finally:server.shutdown()
    if args.arm:
        # Single-arm success witness. Missing manifest on a failed arm is RED
        # and all available raw arm logs remain in the artifact directory.
        arm=args.arm
        root=args.out/arm
        files={str(p.relative_to(root)):sha(p) for p in sorted(root.iterdir()) if p.is_file()}
        actual_versions=sorted({row["engine_version"] for row in results[arm]["rows"]})
        actual_identity=results[arm]["rows"][0]["engine_identity"]
        assert actual_identity==ENGINE_IDENTITY and all(row["engine_identity"]==actual_identity for row in results[arm]["rows"])
        manifest={"source_sha":args.source_sha,"experiment":args.experiment,"mode":args.mode,
            "device_kind":args.device,"arm":arm,"pck_sha256":args.pck_sha256,"export_hashes":export_hashes,
            "export_provenance":export_provenance,"transport":transports[arm],
            "device":devices[arm],"engine_versions":actual_versions,"engine_identity":actual_identity,
            "aligned_launch":args.aligned_launch,"alignment":results[arm].get("alignment"),"files":files,
            "temporal_quality_accepted":False,"hardware_performance_accepted":False}
        if args.legal_ui_route is not None:manifest["legal_ui_route"]=results[arm]["legal_ui_route"]
        (args.out/"arm-manifest.json").write_text(json.dumps(manifest,indent=2))
        return
    assert devices["stock"]==devices["positive"]==devices["negative"],"actual devices differ"
    if args.device=="hardware":
        assert not any(x in devices["stock"]["renderer"].lower() for x in ("swiftshader","llvmpipe","software")), "hardware request fell back to software"
    # Exact-pose match counts only. Unmatched raw rows are not paired comparisons.
    pairs={arm:len(exact_pose_pairs(results["stock"]["rows"],results[arm]["rows"])) for arm in ("positive","negative")}
    report={"pck_sha256":args.pck_sha256,"device_kind":args.device,"devices":devices,"mode":args.mode,"exact_pose_pairs":pairs,
            "export_provenance":export_provenance,"transports":transports,
            "timing_diagnostics":{k:r["timing_diagnostics"] for k,r in results.items()},
            "temporal_quality_accepted":False,"hardware_performance_accepted":False,
            "note":"No automatic appearance or performance acceptance; paired frame/geometry review and independent device repeats required. GPU timer availability is not an actual GPU timing sample."}
    (args.out/"summary.json").write_text(json.dumps(report,indent=2))


if __name__=="__main__":
    main()
