#!/usr/bin/env python3
"""Actual same exported PCK, optional source grass vs stable V3; public input only."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib,time,math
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
     # The existing stationary READY human-eye camera has a deterministic
     # actual pose. Use real public C cycles to an independently settled
     # GoPro view for a second matched near/mid crop; no game state injection.
     page.screenshot(path=str(out/"01-ready.png"),timeout=120000)
     page.locator("#canvas").focus()
     current=ready
     for expected in (1,7,2):
      page.keyboard.press("c")
      current=wait(f'()=>window.__tireChaosStatus?.vegetation_review_camera?.manual==={expected} && window.__tireChaosStatus?.state==="READY"',f'actual_public_camera_{expected}')
     start_frame=current["frame"]
     fixed=wait(f'()=>window.__tireChaosStatus?.vegetation_review_camera?.manual===2 && window.__tireChaosStatus?.frame>={start_frame+20}',"actual_stationary_gopro_settled")
     page.screenshot(path=str(out/"01b-stationary-gopro.png"),timeout=120000)
     # Return with real public C cycles to default director, preserve
     # ordinary automatic low Skate launch.
     for expected in (3,4,5,6,8,0):
      page.keyboard.press("c")
      wait(f'()=>window.__tireChaosStatus?.vegetation_review_camera?.manual==={expected} && window.__tireChaosStatus?.state==="READY"',f'actual_public_camera_return_{expected}')
     page.locator("#canvas").focus();page.keyboard.press("Space")
     rolling=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4',"actual_rolling")
     if arm=="candidate":rolling=wait('()=>window.__tireChaosStatus?.regional_ground_ecology?.open_grass?.trail?.stamps>0',"actual_positive_tread")
     page.screenshot(path=str(out/"02-rolling.png"),timeout=120000)
     samples=[]
     for dist in (12,22,32):
      d=wait(f'()=>window.__tireChaosStatus?.run_id==={rolling["run_id"]} && window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>={dist}',f'actual_{dist}m')
      e=d["regional_ground_ecology"];limit=165000 if arm=="candidate" else 4200
      assert e["near_stream_removed"]==rolling["regional_ground_ecology"]["near_stream_removed"] and e["near_stream_added"]==rolling["regional_ground_ecology"]["near_stream_added"] and e["blocked_near"]==0 and e["total_instances"]<=limit and e["peak_total_instances"]<=limit and e["total_triangles"]<=590000 and e["peak_total_triangles"]<=590000,e
      if arm=="candidate":
       t=e["open_grass"]["trail"];assert t["contacts"]>0 and t["stamps"]>0 and t["airborne_writes"]==0 and t["cell_m"]==.03125 and len(t["page_index_size"])==2 and max(t["page_index_size"])<=2048,t
      samples.append(d);page.screenshot(path=str(out/f"03-{dist}m.png"),timeout=120000)
     assert not errors,errors
     summary[arm]={"ready":ready,"stationary_gopro":fixed,"rolling":rolling,"samples":samples}
    finally:
     (out/"browser-console.log").write_text("\n".join(events));(out/"browser-errors.log").write_text("\n".join(errors));page.close()
   browser.close()
 finally:server.shutdown()
for view in ("ready","stationary_gopro"):
 x,y=[summary[arm][view]["vegetation_review_camera"] for arm in ("baseline","candidate")]
 pos=math.dist(x["position"],y["position"]);forward=math.dist(x["forward"],y["forward"]);up=math.dist(x["up"],y["up"])
 assert pos<.025 and forward<.003 and up<.003 and abs(x["fov"]-y["fov"])<.05,(view,x,y)
 summary[view+"_matched_pose"]={"position_delta_m":pos,"forward_delta":forward,"up_delta":up,"fov_delta":abs(x["fov"]-y["fov"])}
(a.out/"summary.json").write_text(json.dumps(summary,indent=2))
