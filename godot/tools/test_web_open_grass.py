#!/usr/bin/env python3
"""Actual same exported PCK, optional source grass vs stable V3; public input only."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib,time
from playwright.sync_api import sync_playwright
ap=argparse.ArgumentParser();ap.add_argument("--dist",type=pathlib.Path,required=True);ap.add_argument("--out",type=pathlib.Path,required=True);ap.add_argument("--timeout",type=int,default=600);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
original=(a.dist/"index.html").read_text()
needle='[...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]';assert original.count(needle)==1
pck_sha=hashlib.sha256((a.dist/"index.pck").read_bytes()).hexdigest();summary={"same_pck_sha256":pck_sha}
with tempfile.TemporaryDirectory() as tmp:
 root=pathlib.Path(tmp)
 for arm in ("baseline","candidate"):
  dest=root/arm;dest.mkdir()
  for f in a.dist.iterdir():
   if f.name!="index.html":(dest/f.name).symlink_to(f.resolve())
  flags=' , "--stable-regional-ground-stream"'+(', "--open-grass-tread"' if arm=="candidate" else "")
  (dest/"index.html").write_text(original.replace(needle,needle[:-1]+flags+"]"))
 handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp)
 server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler);threading.Thread(target=server.serve_forever,daemon=True).start()
 try:
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=shutil.which("google-chrome") or shutil.which("chromium"),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
   for arm in ("baseline","candidate"):
    out=a.out/arm;out.mkdir(exist_ok=True);page=browser.new_page(viewport={"width":1280,"height":720},device_scale_factor=1)
    events=[];errors=[];page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"));page.on("pageerror",lambda e:errors.append(str(e)))
    def wait(expr,label):
     page.wait_for_function(expr,timeout=a.timeout*1000)
     d=page.evaluate("window.__tireChaosStatus");print(arm,label,json.dumps(d),flush=True);return d
    try:
     page.goto(f"http://127.0.0.1:{server.server_port}/{arm}/?qa=1",wait_until="domcontentloaded",timeout=60000)
     page.locator("#play").click(timeout=15000)
     ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.regional_ground_ecology?.total_instances>0',"actual_ready")
     assert ready["renderer"]=="gl_compatibility" and not ready["physical_units"]
     ec=ready["regional_ground_ecology"];assert ec["stable_stream"] and ec["low"]
     assert bool(ec.get("open_grass",{}).get("enabled",False))==(arm=="candidate")
     page.screenshot(path=str(out/"01-ready.png"),timeout=120000)
     page.locator("#canvas").focus();page.keyboard.press("Space")
     rolling=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4',"actual_rolling")
     if arm=="candidate":rolling=wait('()=>window.__tireChaosStatus?.regional_ground_ecology?.open_grass?.trail?.stamps>0',"actual_positive_tread")
     page.screenshot(path=str(out/"02-rolling.png"),timeout=120000)
     samples=[]
     for dist in (12,22,32):
      d=wait(f'()=>window.__tireChaosStatus?.run_id==={rolling["run_id"]} && window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>={dist}',f'actual_{dist}m')
      e=d["regional_ground_ecology"];limit=45000 if arm=="candidate" else 4200
      assert e["near_stream_removed"]==0 and e["total_instances"]<=limit and e["peak_total_instances"]<=limit and e["total_triangles"]<=590000 and e["peak_total_triangles"]<=590000,e
      if arm=="candidate":
       t=e["open_grass"]["trail"];assert t["contacts"]>0 and t["stamps"]>0 and t["airborne_writes"]==0 and t["cell_m"]==.03125,t
      samples.append(d);page.screenshot(path=str(out/f"03-{dist}m.png"),timeout=120000)
     assert not errors,errors
     summary[arm]={"ready":ready,"rolling":rolling,"samples":samples}
    finally:
     (out/"browser-console.log").write_text("\n".join(events));(out/"browser-errors.log").write_text("\n".join(errors));page.close()
   browser.close()
 finally:server.shutdown()
(a.out/"summary.json").write_text(json.dumps(summary,indent=2))
