#!/usr/bin/env python3
"""Actual exported game in browser, same PCK, explicit camera backend only.
Public pointer/keyboard only; read-only existing ?qa status. Exact physical
parity is separately proven at fixed native/GL timestep, not claimed here.
"""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib,urllib.request,math
import numpy as np
from PIL import Image
from playwright.sync_api import sync_playwright
ap=argparse.ArgumentParser()
ap.add_argument("--dist",type=pathlib.Path,required=True)
ap.add_argument("--out",type=pathlib.Path,required=True)
ap.add_argument("--chromium",default=shutil.which("google-chrome") or shutil.which("chromium"))
ap.add_argument("--timeout",type=int,default=600)
a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
original=(a.dist/"index.html").read_text()
assert original.count("const WORLD_PREVIEW_EXPORT = true;")==1
needle='[...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]'
assert original.count(needle)==1
pck_sha=hashlib.sha256((a.dist/"index.pck").read_bytes()).hexdigest()
summary={}
arms=("baseline","guard","optics")
def visual(path):
    im=np.asarray(Image.open(path).convert("RGB"))
    h,w=im.shape[:2];roi=im[int(.33*h):int(.90*h),int(.12*w):int(.88*w)]
    fraction=float(np.mean(np.min(roi,axis=2)>245))
    assert fraction<.50,("white-clipped physical Web scene",path.name,fraction)
    return {"white_clip_fraction":fraction,"resolution":[w,h]}
with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp)
    for arm in arms:
        world=root/arm;world.mkdir()
        for f in a.dist.iterdir():
            if f.name!="index.html":(world/f.name).symlink_to(f.resolve())
        flags=['"--no-camera-cameraman-formation"'] if arm=="baseline" else ['"--camera-cameraman-formation"']
        flags.append('"--camera-formation-optics"' if arm=="optics" else '"--no-camera-formation-optics"')
        flags.append('"--career-moving-props"')
        html=original.replace(needle,needle[:-1]+", "+", ".join(flags)+"]")
        (world/"index.html").write_text(html)
    handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
    serve_thread=threading.Thread(target=server.serve_forever,name="actual-web-test-http",daemon=True)
    serve_thread.start()
    try:
        # A real bounded loopback request verifies the serving thread before
        # Chromium. Never enter browser navigation with an unserved socket.
        for arm in arms:
            url=f"http://127.0.0.1:{server.server_port}/{arm}/index.html"
            with urllib.request.urlopen(url,timeout=10) as response:
                served=response.read().decode("utf-8")
                assert response.status==200 and served==(root/arm/"index.html").read_text(),arm
            with urllib.request.urlopen(urllib.request.Request(url.replace("index.html","index.pck"),method="HEAD"),timeout=10) as response:
                assert response.status==200 and int(response.headers["Content-Length"])==(a.dist/"index.pck").stat().st_size,arm
        print("HTTP server ready: all three actual HTML arms and exact PCK size",flush=True)
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for arm in arms:
                out=a.out/arm;out.mkdir(exist_ok=True)
                page=browser.new_page(viewport={"width":1280,"height":720},device_scale_factor=1)
                page.set_default_timeout(30000)
                events=[];errors=[];observed={}
                def console(msg):
                    line=f"{msg.type}: {msg.text}"
                    events.append(line)
                    if msg.type in ("error","warning") or "WORLD TOUR PROFILE" in line or "Godot Engine" in line:print(arm,"CONSOLE",line,flush=True)
                page.on("console",console)
                page.on("pageerror",lambda error:errors.append(str(error)))
                page.on("requestfailed",lambda req:errors.append(f"{req.url}: {req.failure}"))
                def wait(expr,label,timeout=90000):
                    print(arm,"WAIT",label,flush=True)
                    page.wait_for_function(expr,timeout=timeout)
                    d=page.evaluate("window.__tireChaosStatus")
                    observed[label]=d
                    (out/"observed.json").write_text(json.dumps(observed,indent=2))
                    print(arm,"ACTUAL",label,{k:d.get(k) for k in ("state","distance","camera_mode_label","qa_camera_manual","qa_formation_backend")},flush=True);return d
                base=f"http://127.0.0.1:{server.server_port}/{arm}/"
                try:
                    page.goto(base+"?qa=1",wait_until="domcontentloaded",timeout=60000)
                    print(arm,"play",flush=True);page.locator("#play").click(timeout=15000)
                    ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0',"ready",150000)
                    assert ready.get("qa_formation_witness_version")==2 and "qa_formation_backend" in ready and "qa_lens_snapshot" in ready,("QA witness missing on real READY",ready.keys())
                    assert ready["renderer"]=="gl_compatibility" and ready["physical_units"] is False
                    assert ready["qa_camera_manual"]==0 and ready["qa_actual_camera_output"] and not ready["qa_formation_backend"]["active"] and ready["qa_formation_backend"]["backend"]=="legacy",ready
                    page.locator("#canvas").focus();page.keyboard.press("Space")
                    skate=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>1.5 && window.__tireChaosStatus?.camera_mode_label==="SKATE CAM"',"actual_default_skate")
                    assert skate["qa_actual_camera_output"] and skate["qa_actual_camera_tire_framed"] and not skate["qa_formation_backend"]["active"],skate
                    # Keep real browser responsive: no screenshots before
                    # actual key input and no arbitrary camera/physics writes.
                    page.keyboard.press("KeyC")
                    chase=wait('()=>window.__tireChaosStatus?.qa_camera_manual===1',"first_real_c")
                    page.keyboard.press("KeyC")
                    expected="legacy" if arm=="baseline" else "cameraman"
                    formation=wait('()=>window.__tireChaosStatus?.camera_mode_label==="FORMATION DRONE" && window.__tireChaosStatus?.qa_formation_backend?.active===true && window.__tireChaosStatus?.qa_formation_backend?.backend==="'+expected+'"',"second_real_c_formation")
                    start=formation["distance"]
                    sample=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>='+str(start+3.)+' && window.__tireChaosStatus?.qa_formation_backend?.active===true',"actual_moving_formation")
                    f=sample["qa_formation_backend"]
                    assert sample["camera_mode_label"]=="FORMATION DRONE" and sample["qa_actual_camera_output"] and sample["qa_actual_camera_tire_framed"] and sample["qa_camera_time_scale"]==1 and f["backend"]==expected,sample
                    if arm!="baseline":
                        c=f["cameraman"]
                        assert c["source_commit"]=="abfabd2dd07f2547b009dc0aabdbf643ecb4b6a2" and c["orbit_samples"]>0 and c["aim_samples"]>0 and c["sweep_samples"]>0 and c["fallback_count"]==0 and c["recovery_count"]==0 and c["unresolved_count"]==0 and c["sphere_clear"] and not f.get("camera_safety_rejected",False),c
                    else:assert f["cameraman"]=={},f
                    def assert_formation(current):
                        state=current["qa_formation_backend"]
                        assert current["camera_mode_label"]=="FORMATION DRONE" and current["qa_actual_camera_output"] and current["qa_actual_camera_tire_framed"] and current["qa_actual_camera_full_tire"] and current["qa_camera_time_scale"]==1 and state["backend"]==expected,current
                        if arm!="baseline":
                            counters=state["cameraman"]
                            assert counters["source_commit"]=="abfabd2dd07f2547b009dc0aabdbf643ecb4b6a2" and counters["orbit_samples"]>0 and counters["aim_samples"]>0 and counters["sweep_samples"]>0
                            assert counters["sphere_clear"] and counters["fallback_count"]==0 and counters["recovery_count"]==0 and counters["unresolved_count"]==0 and not state.get("camera_safety_rejected",False),counters
                        else:assert state["cameraman"]=={},state
                        lens=current["qa_lens_snapshot"]
                        assert abs(float(current["camera_actual_fov"])-math.degrees(2*math.atan(12.0/float(lens["focal_mm"]))))<.05,current
                        return lens
                    def shot(name):
                        try:
                            frame=out/name;page.screenshot(path=str(frame),timeout=12000);return visual(frame)
                        except Exception as exc:print(arm,"screenshot optional bounded",str(exc),flush=True);return None
                    assert_formation(sample)
                    optics_samples={}
                    if arm=="optics":
                        close=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.qa_formation_backend?.active===true && window.__tireChaosStatus?.qa_lens_snapshot?.formation_optics?.active===true && window.__tireChaosStatus?.qa_lens_snapshot?.focal_mm>36 && window.__tireChaosStatus?.qa_lens_snapshot?.aperture_f<8',"actual_close_optics")
                        close_lens=assert_formation(close)
                        assert close_lens["formation_optics"]["conservative_frame_safe"] and not close_lens["formation_optics"]["dof_renderer_available"],close_lens
                        optics_samples["close"]=close
                        optics_samples["close_image"]=shot("actual-close-formation.png")
                        close_distance=float(close["distance"])
                        wide=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.qa_formation_backend?.active===true && window.__tireChaosStatus?.qa_lens_snapshot?.formation_optics?.wide===true && window.__tireChaosStatus?.qa_lens_snapshot?.focal_mm<31.5 && window.__tireChaosStatus?.qa_lens_snapshot?.aperture_f>8 && window.__tireChaosStatus?.distance>'+str(close_distance+2.0),"actual_wide_optics",150000)
                        wide_lens=assert_formation(wide)
                        assert wide_lens["formation_optics"]["conservative_frame_safe"] and not wide_lens["formation_optics"]["dof_renderer_available"],wide_lens
                        assert float(close_lens["focal_mm"])-float(wide_lens["focal_mm"])>4.5, (close_lens,wide_lens)
                        optics_samples["wide"]=wide
                        optics_samples["wide_image"]=shot("actual-wide-formation.png")
                        screenshot=optics_samples["close_image"]
                    else:
                        assert "formation_optics" not in sample["qa_lens_snapshot"] and float(sample["qa_lens_snapshot"]["focal_mm"])<=28.01,sample
                        screenshot=shot("actual-formation.png")
                    page.keyboard.press("KeyC")
                    after=wait('()=>window.__tireChaosStatus?.qa_camera_manual!==7 && window.__tireChaosStatus?.qa_formation_backend?.active===false',"real_c_leaves_formation")
                    assert after["qa_actual_camera_output"] and after["qa_formation_backend"]["backend"]=="legacy" and "formation_optics" not in after["qa_lens_snapshot"],after
                    invalid=[s for s in events if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                    (out/"console.log").write_text("\n".join(events))
                    assert not errors and not invalid,(errors,invalid)
                    summary[arm]={"ready":ready,"default_skate":skate,"first_c":chase,"formation":formation,"sample":sample,"screenshot":screenshot,"optics":optics_samples,"manual_after":after}
                    (out/"status.json").write_text(json.dumps(summary[arm],indent=2))
                    (a.out/"actual-browser-formation-progress.json").write_text(json.dumps(summary,indent=2))
                except Exception as exc:
                    try:last_status=page.evaluate("window.__tireChaosStatus || null")
                    except Exception:last_status=None
                    (out/"failure.json").write_text(json.dumps({"error":str(exc),"observed":observed,"last_status":last_status,"console":events,"network_errors":errors},indent=2))
                    summary[arm]={"failure":str(exc)}
                    (a.out/"actual-browser-formation-progress.json").write_text(json.dumps(summary,indent=2))
                print(arm,"closing",flush=True)
                page.close()
            browser.close()
    finally:
        server.shutdown()
        serve_thread.join(timeout=10)
        server.server_close()
        assert not serve_thread.is_alive(),"QA HTTP serving thread failed to shut down"
result={"actual_exported_web":True,"pck_sha256":pck_sha,"same_pck_three_qa_html_arms":True,"exact_physical_frame_parity_claim":False,"arms":summary}
(a.out/"actual-browser-formation-proof.json").write_text(json.dumps(result,indent=2))
assert all("sample" in summary[arm] for arm in arms),summary
print("ACTUAL BOUNDED EXPORTED BROWSER FORMATION SAFETY AND OPTICS VERIFIED",pck_sha)
