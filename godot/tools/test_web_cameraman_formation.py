#!/usr/bin/env python3
"""Actual exported game in browser, same PCK, explicit camera backend only.
Public pointer/keyboard only; read-only existing ?qa status. Exact physical
parity is separately proven at fixed native/GL timestep, not claimed here.
"""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib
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
def visual(path):
    im=np.asarray(Image.open(path).convert("RGB"))
    h,w=im.shape[:2];roi=im[int(.33*h):int(.90*h),int(.12*w):int(.88*w)]
    fraction=float(np.mean(np.min(roi,axis=2)>245))
    assert fraction<.50,("white-clipped physical Web scene",path.name,fraction)
    return {"white_clip_fraction":fraction,"resolution":[w,h]}
with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp)
    for arm in ("baseline","candidate"):
        world=root/arm;world.mkdir()
        for f in a.dist.iterdir():
            if f.name!="index.html":(world/f.name).symlink_to(f.resolve())
        flags=['"--no-camera-cameraman-formation"'] if arm=="baseline" else ['"--camera-cameraman-formation"']
        flags.append('"--career-moving-props"')
        html=original.replace(needle,needle[:-1]+", "+", ".join(flags)+"]")
        (world/"index.html").write_text(html)
    handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for arm in ("baseline","candidate"):
                out=a.out/arm;out.mkdir(exist_ok=True)
                page=browser.new_page(viewport={"width":1280,"height":720},device_scale_factor=1)
                events=[];errors=[]
                page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"))
                page.on("pageerror",lambda error:errors.append(str(error)))
                page.on("requestfailed",lambda req:errors.append(f"{req.url}: {req.failure}"))
                def wait(expr,label):
                    page.wait_for_function(expr,timeout=min(a.timeout,150)*1000)
                    d=page.evaluate("window.__tireChaosStatus")
                    print(arm,label,json.dumps(d),flush=True);return d
                base=f"http://127.0.0.1:{server.server_port}/{arm}/"
                try:
                    page.goto(base+"?qa=1",wait_until="domcontentloaded",timeout=60000)
                    page.locator("#play").click(timeout=15000)
                    ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && !!window.__tireChaosStatus?.qa_formation_backend',"ready")
                    assert ready["renderer"]=="gl_compatibility" and ready["physical_units"] is False
                    assert ready["qa_camera_manual"]==0 and ready["qa_actual_camera_output"] and not ready["qa_formation_backend"]["active"] and ready["qa_formation_backend"]["backend"]=="legacy",ready
                    page.screenshot(path=str(out/"01-ready.png"),timeout=120000)
                    page.locator("#canvas").focus();page.keyboard.press("Space")
                    skate=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>2 && window.__tireChaosStatus?.camera_mode_label==="SKATE CAM"',"actual_default_skate")
                    assert skate["qa_actual_camera_output"] and skate["qa_actual_camera_tire_framed"] and not skate["qa_formation_backend"]["active"] and skate["qa_formation_backend"]["backend"]=="legacy",skate
                    page.screenshot(path=str(out/"02-default-skate.png"),timeout=120000)
                    page.locator("#canvas").focus();page.keyboard.press("c")
                    chase=wait('()=>window.__tireChaosStatus?.qa_camera_manual===1',"first_real_c")
                    page.keyboard.press("c")
                    expected="cameraman" if arm=="candidate" else "legacy"
                    formation=wait('()=>window.__tireChaosStatus?.camera_mode_label==="FORMATION DRONE" && window.__tireChaosStatus?.qa_formation_backend?.active===true && window.__tireChaosStatus?.qa_formation_backend?.backend==="'+expected+'"',"second_real_c_formation")
                    start=formation["distance"];samples=[]
                    for offset in (2.,8.,14.,20.):
                        sample=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>='+str(start+offset)+' && window.__tireChaosStatus?.qa_formation_backend?.active===true',"actual_formation_"+str(offset))
                        f=sample["qa_formation_backend"]
                        assert sample["camera_mode_label"]=="FORMATION DRONE" and sample["qa_actual_camera_output"] and sample["qa_actual_camera_tire_framed"] and sample["qa_camera_time_scale"]==1 and f["backend"]==expected,sample
                        if arm=="candidate":
                            c=f["cameraman"]
                            assert c["source_commit"]=="abfabd2dd07f2547b009dc0aabdbf643ecb4b6a2" and c["orbit_samples"]>0 and c["aim_samples"]>0 and c["sweep_samples"]>0 and c["fallback_count"]==0 and c["sphere_clear"],c
                        else:assert f["cameraman"]=={},f
                        samples.append(sample)
                        frame=out/f"formation-{int(offset)}m.png";page.screenshot(path=str(frame),timeout=120000);visual(frame)
                    page.keyboard.press("c")
                    after=wait('()=>window.__tireChaosStatus?.qa_camera_manual!==7 && window.__tireChaosStatus?.qa_formation_backend?.active===false',"real_c_leaves_formation")
                    assert after["qa_actual_camera_output"] and after["qa_formation_backend"]["backend"]=="legacy",after
                    invalid=[s for s in events if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                    (out/"console.log").write_text("\n".join(events))
                    assert not errors and not invalid,(errors,invalid)
                    summary[arm]={"ready":ready,"default_skate":skate,"first_c":chase,"formation":formation,"samples":samples,"manual_after":after}
                    (out/"status.json").write_text(json.dumps(summary[arm],indent=2))
                except Exception as exc:
                    try:last_status=page.evaluate("window.__tireChaosStatus")
                    except Exception:last_status=None
                    (out/"failure.json").write_text(json.dumps({"error":str(exc),"last_status":last_status,"console":events,"network_errors":errors},indent=2))
                    try:page.screenshot(path=str(out/"failure-last-frame.png"),timeout=120000)
                    except Exception:pass
                    summary[arm]={"failure":str(exc)}
                page.close()
            browser.close()
    finally:server.shutdown()
result={"actual_exported_web":True,"pck_sha256":pck_sha,"same_pck_two_qa_html_arms":True,"exact_physical_frame_parity_claim":False,"arms":summary}
(a.out/"actual-browser-formation-proof.json").write_text(json.dumps(result,indent=2))
assert all("samples" in summary[arm] for arm in ("baseline","candidate")),summary
print("ACTUAL EXPORTED BROWSER CAMERAMAN MANUAL FORMATION BACKEND VERIFIED",pck_sha)
