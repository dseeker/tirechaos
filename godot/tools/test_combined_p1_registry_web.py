#!/usr/bin/env python3
"""Actual ordinary packaged Web settings route, not native-only or renderer claims."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib
from playwright.sync_api import sync_playwright
KEYS=("menu_destination_brief","creator_camera_handoff","resisted_impact_foley")
ALL={"proton_scatter_bake","avalanche_summit","terrain3d_swiss","terrain3d_caldera","voxel_native","photogrammetry_detail","everest_survey_relief","surveyed_cinema_lighting","standalone_daylight","outdoor_contact_grade","surface_fx_textured","resisted_impact_foley","material_shard_tier","stable_regional_ground_stream","hud_motion_review","real_carton_material","career_launch_instrument","career_stock_compact_ready","trial_run_hud_review","ring_compact_loft_hud","menu_destination_brief","creator_camera_handoff","swiss_impact_orbit"}
def main():
 p=argparse.ArgumentParser();p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);p.add_argument("--browser",required=True);a=p.parse_args()
 a.out.mkdir(parents=True,exist_ok=False)
 assert "const WORLD_PREVIEW_EXPORT = true;" in (a.dist/"index.html").read_text()
 manifest={x.name:{"size":x.stat().st_size,"sha256":hashlib.sha256(x.read_bytes()).hexdigest()} for x in a.dist.iterdir() if x.is_file()}
 rows={};errors=[];console=[];scroll_trace=[]
 with tempfile.TemporaryDirectory() as tmp:
  pathlib.Path(tmp,"tirechaos").symlink_to(a.dist.resolve(),target_is_directory=True)
  server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
  threading.Thread(target=server.serve_forever,daemon=True).start();base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=a.browser,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
   context=browser.new_context(viewport={"width":960,"height":540},device_scale_factor=1);page=context.new_page()
   page.on("pageerror",lambda e:errors.append(str(e)));page.on("console",lambda m:console.append(m.type+": "+m.text))
   def wait(pred,label,timeout=300000):
    page.wait_for_function(pred,timeout=timeout);d=page.evaluate("window.__tireChaosStatus");rows[label]=d;return d
   def click(point):
    rect=page.locator("#canvas").bounding_box();u,v=point;assert 0<u<1 and 0<v<1
    page.mouse.click(rect["x"]+u*rect["width"],rect["y"]+v*rect["height"])
   def boot(label):
    page.goto(base+"?qa=1",wait_until="domcontentloaded",timeout=60000);page.locator("#play").click(timeout=15000)
    d=wait('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.experimental_features',label)
    assert d["renderer"]=="gl_compatibility" and d["physics_engine"]=="Jolt Physics" and d["physics_hz"]==120 and d["physical_units"] is False
    f=d["experimental_features"];assert set(f)==ALL and len(f)==23
    assert "tire_height_r8_review" not in f and "lake_impact_uniform_reuse" not in f
    assert not f["swiss_impact_orbit"]["available"] and not f["swiss_impact_orbit"]["saved"] and not f["swiss_impact_orbit"]["runtime_effective"]
    assert all(f[k]["available"] and not f[k]["default_on"] and not f[k]["cli_locked"] for k in KEYS)
    return d
   def menu(d,label):
    click(d["settings_button_center"]);s=wait('()=>window.__tireChaosStatus?.settings_visible && !!window.__tireChaosStatus?.settings_experimental_button_center',label+"-settings");assert s["settings_tree_paused"]
    click(s["settings_experimental_button_center"]);s=wait('()=>window.__tireChaosStatus?.experimental_page_visible && !!window.__tireChaosStatus?.experimental_feature_centers',label+"-experiments")
    assert s["experimental_control_disabled"]["swiss_impact_orbit"]
    return s
   def find(s,key):
    # Actual geometry-directed wheel only. Never assign scroll or force visibility.
    last_direction=0;cap=320
    for attempt in range(48):
     c=s["qa_desktop_p0_experimental_controls"][key];layout=s["experimental_layout"];r=layout["list"];v=layout["viewport"]
     assert c["exists"] and c["visible"] and c["enabled"] and not s["experimental_control_disabled"][key],("actual target unavailable",key,c)
     if c["fully_visible"] and key in s["experimental_feature_centers"]:return s
     x,y,w,h=c["bounds"]
     assert r[0]<=x and x+w<=r[0]+r[2] and h<=r[3],("actual target cannot fit scroll list",key,c,r)
     delta=(y+h/2)-(r[1]+r[3]/2)
     direction=1 if delta>0 else -1
     if last_direction and direction!=last_direction:cap=max(40,cap//2)
     amount=direction*max(40,min(cap,round(abs(delta)*.5)))
     last_direction=direction
     rect=page.locator("#canvas").bounding_box()
     point=(rect["x"]+(r[0]+r[2]/2)/v[0]*rect["width"],rect["y"]+(r[1]+r[3]/2)/v[1]*rect["height"])
     old_frame=s["frame"];old_scroll=layout["scroll"]
     before={"key":key,"attempt":attempt,"frame":old_frame,"scroll":old_scroll,"bounds":c["bounds"],"clipped":c["clipped"],"focus":layout["focus"],"wheel":amount,"point":point}
     scroll_trace.append({"before":before});rows[f"scroll-before-{key}-{old_frame}"]=s
     page.mouse.move(*point);page.mouse.wheel(0,amount)
     predicate=f'()=>window.__tireChaosStatus?.frame>{old_frame} && window.__tireChaosStatus?.experimental_page_visible && window.__tireChaosStatus?.experimental_layout?.scroll!=={old_scroll}'
     try:s=wait(predicate,f"scroll-after-{key}-{old_frame}",60000)
     except Exception:
      latest=page.evaluate("window.__tireChaosStatus");rows[f"scroll-failure-{key}-{old_frame}"]=latest
      raise
     after=s["experimental_layout"];c1=s["qa_desktop_p0_experimental_controls"][key]
     scroll_trace[-1]["after"]={"frame":s["frame"],"scroll":after["scroll"],"bounds":c1["bounds"],"clipped":c1["clipped"],"focus":after["focus"],"fully_visible":c1["fully_visible"]}
     assert direction*(after["scroll"]-old_scroll)>0,("actual signed wheel moved wrong way",scroll_trace[-1])
    raise AssertionError(("actual fully visible control not reached",key,scroll_trace[-1]))
   def toggle(s,key,on,runtime):
    s=find(s,key);assert not s["experimental_control_disabled"][key] and s["qa_desktop_p0_experimental_controls"][key]["fully_visible"]
    click(s["experimental_feature_centers"][key]);s=wait(f'()=>window.__tireChaosStatus?.experimental_features?.{key}?.saved==={str(on).lower()}',key+"-saved-"+str(on))
    x=s["experimental_features"][key];assert x["runtime_effective"] is runtime and x["pending_restart"]
    assert s["experimental_persistence"]["browser_journal_saved"] and s["experimental_persistence"]["config_matches_preferences"]
    return s
   def same(s,d):
    assert all(s[k]==d[k] for k in ("world_instance_id","shots","stage_score","renderer","render_scale"))
    assert s.get("actual_career_file_sha256")==d.get("actual_career_file_sha256")
   def assert_state(d,value):
    f=d["experimental_features"];assert all(f[k]["saved"] is value and f[k]["runtime_effective"] is value and not f[k]["pending_restart"] for k in KEYS)
   try:
    d=boot("fresh-default");assert_state(d,False);saved_other={k:x["saved"] for k,x in d["experimental_features"].items() if k not in KEYS};s=menu(d,"fresh")
    for key in KEYS:s=toggle(s,key,True,False)
    same(s,d);assert {k:x["saved"] for k,x in s["experimental_features"].items() if k not in KEYS}==saved_other
    page.keyboard.press("Escape");wait('()=>window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.experimental_page_visible',"return-experiments");page.keyboard.press("Escape")
    same(wait('()=>!window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.settings_tree_paused',"return-game"),d)
    d=boot("actual-restart-on");assert_state(d,True);s=menu(d,"disable")
    for key in KEYS:s=toggle(s,key,False,True)
    same(s,d);assert {k:x["saved"] for k,x in s["experimental_features"].items() if k not in KEYS}==saved_other
    d=boot("actual-restart-off");assert_state(d,False)
    assert {k:x["saved"] for k,x in d["experimental_features"].items() if k not in KEYS}==saved_other
    invalid=[x for x in console if any(k in x.lower() for k in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
    assert not errors and not invalid,(errors,invalid)
    print("ACTUAL ORDINARY WEB P1 / FOLEY SAVED ON OFF, RESTART, UNSUPPORTED SWISS, NO NATIVE EFFICIENCY KEYS; NO ACTUAL BACKEND OR RASTER CLAIM")
   finally:
    (a.out/"actual-browser-status.json").write_text(json.dumps(rows,indent=2));(a.out/"browser-console.log").write_text("\n".join(console));(a.out/"actual-scroll-trace.json").write_text(json.dumps(scroll_trace,indent=2))
    (a.out/"sealed-dist-manifest.json").write_text(json.dumps(manifest,indent=2));browser.close();server.shutdown()
 return 0
if __name__=="__main__":raise SystemExit(main())
