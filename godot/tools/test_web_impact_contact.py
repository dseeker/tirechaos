#!/usr/bin/env python3
"""Actual exported game in browser; same PCK, two QA-only HTML arg arms.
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
        flags=['"--legacy-decorative-contact-mesh"','"--legacy-impact-flecks"'] if arm=="baseline" else ['"--surface-fx-textured"']
        html=original.replace(needle,needle[:-1]+", "+", ".join(flags)+"]")
        (world/"index.html").write_text(html)
    handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
    threading.Thread(target=server.serve_forever,daemon=True).start()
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
                    page.wait_for_function(expr,timeout=a.timeout*1000)
                    d=page.evaluate("window.__tireChaosStatus")
                    print(arm,label,json.dumps(d),flush=True);return d
                base=f"http://127.0.0.1:{server.server_port}/{arm}/"
                page.goto(base+"?qa=1",wait_until="domcontentloaded",timeout=60000)
                page.locator("#play").click(timeout=15000)
                ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0',"ready")
                assert ready["renderer"]=="gl_compatibility" and ready["physical_units"] is False
                assert ready["impact_contact_texture_enabled"] is (arm=="candidate") and ready["shots"]==5
                ready_path=out/"01-ready.png";page.screenshot(path=str(ready_path),timeout=120000)
                page.locator("#canvas").focus();page.keyboard.press("Space")
                rolling=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4',"rolling")
                if arm=="candidate":
                    rolling=wait('()=>window.__tireChaosStatus?.source_surface_texture?.positive_solver_ticks>0 && window.__tireChaosStatus?.source_surface_texture?.emitted_dust>0',"actual_source_texture")
                rolling_path=out/"02-rolling.png";page.screenshot(path=str(rolling_path),timeout=120000)
                impact=wait('()=>window.__tireChaosStatus?.stage_score>0 && !!window.__tireChaosStatus?.qa_descent_events?.impact_spectacle?.data?.actual_bound_chip_mesh',"actual_impact")
                data=impact["qa_descent_events"]["impact_spectacle"]
                mesh=data["data"]["actual_bound_chip_mesh"]
                assert data["run_id"]==1 and impact["career_unique_hits"]>0
                if arm=="candidate":
                    assert mesh["type"]=="QuadMesh" and mesh["texture_only"] and not mesh["shadow_casting"] and mesh["sprite_shader"].endswith("impact_contact_sprite_web.gdshader") and mesh["source_atlas"].endswith("contact_chips.png")
                else: assert mesh["type"]=="BoxMesh" and mesh["texture_only"] is False
                impact_path=out/"03-impact.png";page.screenshot(path=str(impact_path),timeout=120000)
                invalid=[s for s in events if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                (out/"console.log").write_text("\n".join(events))
                assert not errors and not invalid,(errors,invalid)
                summary[arm]={"ready":ready,"rolling":rolling,"impact":impact,"actual_impact_mesh":mesh,"ready_visual":visual(ready_path),"rolling_visual":visual(rolling_path),"impact_visual":visual(impact_path)}
                (out/"status.json").write_text(json.dumps(summary[arm],indent=2))
                page.close()
            browser.close()
    finally:server.shutdown()
result={"actual_exported_web":True,"pck_sha256":pck_sha,"same_pck_two_qa_html_arms":True,"exact_physical_frame_parity_claim":False,"arms":summary}
(a.out/"actual-browser-proof.json").write_text(json.dumps(result,indent=2))
print("ACTUAL EXPORTED BROWSER CONTACT SOURCE VERIFIED",pck_sha)
