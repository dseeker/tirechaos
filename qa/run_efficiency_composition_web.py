#!/usr/bin/env python3
"""One private dedicated Web PCK; actual compound R8/lake/shadow QA only."""
from __future__ import annotations
import argparse,base64,functools,hashlib,http.server,json,pathlib,subprocess,sys,threading,time
from urllib.parse import urlsplit
sys.dont_write_bytecode=True
ROOT=pathlib.Path(__file__).resolve().parents[1]
G=ROOT/"godot"
RUNTIME="4541a59da07da84aa8f54e13f78c2cd826693536"
PINS={
 "godot/scripts/career_tire_art.gd": "d31ad1826e70ece5e4ebaab61be4535744ed18e4",
 "godot/scripts/experimental_features.gd": "9b856f53827832cf4e0a1c3761d0b0e192b23d2d",
 "godot/scripts/lake_impact_uniforms_review.gd": "e2616222db270c194fde2dce77c2aa25b33fc79c",
 "godot/scripts/mountain_world.gd": "6600001bb1b2f2a89dde35121fd146cc12e061c6",
 "godot/scripts/swiss/swiss_tarns.gd": "df57f88449b240bc6854738becac8030a0ebd29e",
 "godot/scripts/web_stable_ground_shadows.gd": "17b915c31f304c2ff8915cd736d4bd7c99a8e33c",
 "godot/scripts/web_profile.gd": "8c3c03e9a484eac59b73f73bc2ee7218e8de586d",
 "godot/scripts/player_settings.gd": "8af5fcfe237ef15c3d3f26db88fccce244457305",
 "godot/scripts/swiss/swiss_terrain.gd": "fc4b45a11165a4d95e80ba76d3c1c9afee20ee47",
 "godot/shaders/lake.gdshader": "c5307517823b1553d0960714d71411b28c2414fe",
 "godot/shaders/lake_web.gdshader": "028f54decc2cc8b64a567076fb331fb3bc072371",
 "godot/shaders/web_projected_ground_shadow.gdshader": "679d9a474c4a2620726146bc5669f91209e1a5f5",
 "godot/tests/tire_height_r8_review_qa.gd": "e52d212498320c6a0c05c87e359d4bf4d6f360c3",
 "godot/tests/lake_impact_uniform_reuse_qa.gd": "c24215d37b94fdeda487c70b93fe1a4dc6ee9cd6",
 "godot/tests/web_stable_ground_shadows_qa.gd": "0c0886ffc20e4cd077cf9c053985a38ed9cd0def",
 "godot/tools/build_web.py": "16c1a9ec0457e11abfa91c1f63b079fd6a77aed6",
 "godot/tools/ipad_web_full_quality_review.py": "65b6d14ac3b62283c01d121ccdfa8aaa591f5658",
 "godot/tools/ipad_webkit_compat_review.py": "65c47595e5301d5ee74cac820d2432821b70694c",
 "godot/tests/web_exact_data_texture_qa.gd": "39baf169520fc6706a469823d6a2c1a3a090d024",
 "godot/project.godot": "ea29b8f6ef9dd252b7752f0157e5d4985cf7238f",
 "godot/export_presets.cfg": "6b242bf82aca1108f26ad76d7e183cb523a0a0f1",
 "godot/web/shell.html": "f12698c6b4edc714d3a54f00a1dfa59589bf6784",
 "qa/verify_tire_height_r8_review.py": "0b5158f0721f55e09719d9fa38fb784763ec273f",
 "godot/tests/lake_impact_uniform_web_pixels_qa.gd": "156ca2f74883c5d527a02ee853a158597f6a82a2",
 "qa/verify_lake_impact_uniform_web_probe.py": "9a92fe17122eda469d1225a3d45a797ea0fe14df",
 "godot/tests/web_shadow_ray_reuse_raster_qa.gd": "829b701b64c17f7b1b4ee18e7f4ff862202c1bc4",
 "godot/tools/test_web_shadow_ray_reuse_raster.py": "c07d5cb97f1c805ad28938d68c65839880674e0c",
 "godot/tools/web_shadow_ray_reuse_cdp_surface.py": "949f05385cb9006f7fcbe8e10ab6d41061d8fe5f",
 "godot/tools/web_touch_cdp_stream.py": "77bb754cceb9256d2a4e2adc4b0c96b11f13d6a3",
 "godot/tools/web_touch_qa_server.py": "24aea0f0d8c4c27ce1c712071a7e5b66526c4b9a"
}
DATA=("assets/career_tires/livery/sidewall_livery_masks.png","assets/career_tires/career_tread.png","assets/career_tires/career_sidewall.png","assets/career_tires/source_art/rubber_photo_residual.png","assets/career_tires/source_art/rubber_class_photo_residual.png","assets/elevation/everest/everest_survey_relief.png")
MARKER="const COMPOUND_QA_ARGS = [];"
R8="--tire-height-r8-review";LAKE="--lake-impact-uniform-reuse";SHADOW="--web-shadow-ray-reuse-review"
YES=[R8,LAKE,SHADOW]
ARMS={"stock":[],"all-positive":YES,"all-negative":[*YES,"--no-tire-height-r8-review","--no-lake-impact-uniform-reuse","--no-web-shadow-ray-reuse-review"],"mixed":[R8,"--no-lake-impact-uniform-reuse",SHADOW]}
LAKE_ROW="LAKE WEB ACTUAL ROW ";LAKE_PIXEL="LAKE WEB PIXELS ";LAKE_SUMMARY="LAKE WEB ACTUAL SUMMARY ";LAKE_ID="LAKE WEB ACTUAL IDENTITY "
R8_SUMMARY="TIRE HEIGHT R8 SOURCE QA ";R8_ID="TIRE HEIGHT R8 ACTUAL WEB PROBE "
LABELS=("dry","fixture_impact","stable_wet","expired")
COORDINATOR='''extends Node
const R8=preload("res://scripts/qa_compound_r8.gd")
const LAKE=preload("res://scripts/qa_compound_lake.gd")
const SHADOW=preload("res://scripts/qa_compound_shadow.gd")
func _ready()->void:
	assert(OS.has_feature("web") and WebProfile.ipad_full_quality_active() and RenderingServer.get_current_rendering_method()=="gl_compatibility")
	var settings:Variant=get_tree().root.get_node("PlayerSettings")
	assert(settings.values.quality==2 and get_viewport().scaling_3d_scale==1.0 and Engine.physics_ticks_per_second==120)
	var r:=R8.new();add_child(r);await r.finished
	r.queue_free();await get_tree().process_frame
	var l:=LAKE.new();add_child(l);await l.finished
	l.queue_free();await get_tree().process_frame
	# QA-only raster scene: retain actual settings/registry, hide their
	# overlay layers so the original projector fixture sees its own scene.
	for path in ["PlayerSettings","WebStatus","ModeNavigation"]:
		var layer:=get_tree().root.get_node(path) as CanvasLayer
		assert(layer!=null);layer.visible=false
		for nested in layer.find_children("*","CanvasLayer",true,false):(nested as CanvasLayer).visible=false
	await get_tree().process_frame
	var shadow:=SHADOW.new();shadow.name="ProjectorFixture";add_child(shadow)
'''
SCENE='''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://scripts/qa_compound_main.gd" id="1"]
[node name="QAOnlyCompoundEfficiency" type="Node"]
script = ExtResource("1")
'''
def blob(p):
 b=p.read_bytes();return hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()
def sha(p):
 h=hashlib.sha256()
 with p.open("rb") as f:
  for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
 return h.hexdigest()
def verify_source():
 for path,want in PINS.items():assert blob(ROOT/path)==want,(path,blob(ROOT/path),want)
def fresh(p):
 p=p.resolve();assert ROOT not in p.parents and p!=ROOT and not p.exists(),p;return p
def unique(s,old,new):
 assert s.count(old)==1,old;return s.replace(old,new,1)
def run(cmd,log,timeout):
 with log.open("w") as f:
  f.write("ACTUAL COMMAND "+repr([str(x) for x in cmd])+"\n");f.flush()
  r=subprocess.run([str(x) for x in cmd],stdout=f,stderr=subprocess.STDOUT,timeout=timeout)
 assert r.returncode==0,(cmd,r.returncode)
 assert "SCRIPT ERROR:" not in log.read_text() and "PARSE ERROR:" not in log.read_text(),log
def r8_probe():
 s=(G/"tests/tire_height_r8_review_qa.gd").read_text()
 s=unique(s,"extends SceneTree","extends Node\nsignal finished")
 s=unique(s,'func _initialize()->void:call_deferred("run")','func _ready()->void:call_deferred("run")')
 s=unique(s,"func run()->void:\n",'''func run()->void:
 assert(OS.has_feature("web") and RenderingServer.get_current_rendering_method()=="gl_compatibility" and WebProfile.ipad_full_quality_active())
 print("TIRE HEIGHT R8 ACTUAL WEB PROBE ",JSON.stringify({"actual_web":OS.has_feature("web"),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"actual_full_quality":WebProfile.ipad_full_quality_active()}))
''')
 s=unique(s,"  Art._cache.clear();mesh=null\n","  Art._cache.clear();mesh=null\n  await get_tree().process_frame\n")
 return unique(s,'print("TIRE HEIGHT R8 SOURCE QA ",JSON.stringify(report));quit(0)','print("TIRE HEIGHT R8 SOURCE QA ",JSON.stringify(report));finished.emit()')
def lake_probe():
 s=(G/"tests/lake_impact_uniform_reuse_qa.gd").read_text()
 s=unique(s,"extends SceneTree","extends Node\nsignal finished")
 s=unique(s,'func _initialize()->void:call_deferred("run")','func _ready()->void:call_deferred("run")')
 s=unique(s,'assert(DisplayServer.get_name()=="headless")', '''assert(OS.has_feature("web") and WebProfile.ipad_full_quality_active() and OS.is_userfs_persistent() and RenderingServer.get_current_rendering_method()=="gl_compatibility")
	print("LAKE WEB ACTUAL IDENTITY ",JSON.stringify({"actual_web":OS.has_feature("web"),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"full_quality":WebProfile.ipad_full_quality_active(),"quality_index":get_tree().root.get_node("PlayerSettings").values.quality,"quality_scale":get_tree().root.scaling_3d_scale,"actual_userfs":OS.is_userfs_persistent()}))''')
 assert s.count("root.add_child(")==2
 s=s.replace("root.add_child(","get_tree().root.add_child(")
 s=unique(s,'root.get_node("PlayerSettings")\n\tvar status','get_tree().root.get_node("PlayerSettings")\n\tvar status')
 s=unique(s,"assert(w.lake_fx.is_empty()) # headless does not create actual splash nodes","assert(w.lake_fx.is_empty()) # actual Web splash lifetime ended")
 s=unique(s,'print("LAKE IMPACT UNIFORM REUSE QA ",JSON.stringify({"requested":expected,','for row in rows:print("LAKE WEB ACTUAL ROW ",JSON.stringify(row))\n\tvar pixel_probe:=preload("res://scripts/qa_lake_uniform_web_pixels.gd").new()\n\tvar pixels:Dictionary=await pixel_probe.run(self)\n\tprint("LAKE WEB ACTUAL SUMMARY ",JSON.stringify({"requested":expected,"actual_pixel_proof":pixels,')
 s=unique(s,'"actual_shader_readback_rows":rows,','')
 return unique(s,"quit(0)","finished.emit()")
def stage_probe(stage):
 files={"scripts/qa_compound_r8.gd":r8_probe().encode(),"scripts/qa_compound_lake.gd":lake_probe().encode(),"scripts/qa_lake_uniform_web_pixels.gd":(G/"tests/lake_impact_uniform_web_pixels_qa.gd").read_bytes(),"scripts/qa_compound_shadow.gd":(G/"tests/web_shadow_ray_reuse_raster_qa.gd").read_bytes(),"scripts/qa_compound_main.gd":COORDINATOR.encode(),"scenes/qa_compound_main.tscn":SCENE.encode()}
 for name,data in files.items():
  p=stage/name;assert not p.exists();p.write_bytes(data)
 p=stage/"project.godot";s=unique(p.read_text(),'run/main_scene="res://scenes/descent_next_gen.tscn"','run/main_scene="res://scenes/qa_compound_main.tscn"')
 # Fixed original authoritative projector QA capture dimensions only. Real
 # dedicated Web quality scale1; never edit the production project.
 s=unique(s,"window/size/viewport_width=1600","window/size/viewport_width=960")
 s=unique(s,"window/size/viewport_height=900","window/size/viewport_height=540")
 assert "environment/defaults/default_clear_color" not in s
 s=unique(s,"[rendering]\n","[rendering]\nenvironment/defaults/default_clear_color=Color(0,0,0,1)\n");p.write_text(s)
 shell=stage/"web/shell.html";s=unique(shell.read_text(),"const previewArgs = WORLD_PREVIEW_EXPORT",MARKER+"\n    const previewArgs = WORLD_PREVIEW_EXPORT")
 shell.write_text(unique(s,'"--v04-world-preview", "--ipad-full-quality-review"]','"--v04-world-preview", "--ipad-full-quality-review", ...COMPOUND_QA_ARGS]'))
 return {name:sha(stage/name) for name in (*files,"project.godot","web/shell.html")}
def inventory_files(path):
 return {p.name:{"bytes":p.stat().st_size,"sha256":sha(p)} for p in path.iterdir() if p.is_file()}
def browser(dist,out,chromium):
 from playwright.sync_api import sync_playwright
 sys.path.insert(0,str(G/"tools"))
 from web_touch_cdp_stream import InitialResponseStream,PROTECTED
 from web_touch_qa_server import copy_paced_large,verify_initial_large_pace
 import test_web_shadow_ray_reuse_raster as shadow
 sealed=inventory_files(dist)
 for name,digest in shadow.ENGINE.items():assert sealed[name]["sha256"]==digest,(name,sealed[name])
 original=(dist/"index.html").read_text()
 with sync_playwright() as pw:
  br=pw.chromium.launch(executable_path=chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
  assert br.version=="151.0.7922.34"
  try:
   for arm,flags in ARMS.items():
    folder=out/arm;folder.mkdir()
    served=folder/"serve"/"tirechaos";served.mkdir(parents=True)
    for name in sealed:
     if name!="index.html":(served/name).symlink_to(dist/name)
    (served/"index.html").write_text(unique(original,MARKER,"const COMPOUND_QA_ARGS = "+json.dumps(flags)+";"))
    inv={**sealed,"index.html":{"bytes":(served/"index.html").stat().st_size,"sha256":sha(served/"index.html")}}
    assert inventory_files(served)==inv
    (folder/"seal.json").write_text(json.dumps(inv,indent=2)+"\n")
    paced=[]
    class Handler(shadow.ObservedHandler):
     def copyfile(self,source,outputfile):
      name=self.actual_record["name"].removeprefix("tirechaos/")
      if name in ("index.pck","index.wasm"):
       try:copy_paced_large(source,outputfile,name,inv[name],paced)
       finally:
        if paced:
         r=paced[-1];self.actual_record.update(bytes_sent=r["actual_bytes_written"],sha256=r["actual_sha256_written"],complete=r["complete"])
      else:super().copyfile(source,outputfile)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(Handler,directory=str(served.parent)))
    server.actual_arm=arm;server.actual_served=[]
    thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
    base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
    context=br.new_context(viewport={"width":960,"height":540},device_scale_factor=1,has_touch=True)
    page=context.new_page();cdp=context.new_cdp_session(page)
    requests={};responses={};finished=set()
    cdp.on("Network.requestWillBeSent",lambda e:requests.update({e["requestId"]:e["request"]["url"]}))
    cdp.on("Network.responseReceived",lambda e:responses.update({e["requestId"]:e["response"]}))
    cdp.on("Network.loadingFinished",lambda e:finished.add(e["requestId"]))
    stream=InitialResponseStream(cdp,inv,base)
    actual_bodies=[];errors=[];r8=[];r8_identity=[];lake_rows=[];lake_summaries=[];lake_id=[];photos={};captures=[];shadow_result={};worklet_actual={}
    with (folder/"console.log").open("w") as log:
     def on_console(msg):
      text=msg.text;log.write(text+"\n");log.flush()
      for line in text.splitlines():
       try:
        if line.startswith(R8_SUMMARY):r8.append(json.loads(line[len(R8_SUMMARY):]))
        if line.startswith(R8_ID):r8_identity.append(json.loads(line[len(R8_ID):]))
        if line.startswith(LAKE_ROW):lake_rows.append(json.loads(line[len(LAKE_ROW):]))
        if line.startswith(LAKE_ID):lake_id.append(json.loads(line[len(LAKE_ID):]))
        if line.startswith(LAKE_SUMMARY):lake_summaries.append(json.loads(line[len(LAKE_SUMMARY):]))
        if line.startswith(LAKE_PIXEL):
         name,data=line[len(LAKE_PIXEL):].split(" ",1);assert name in LABELS and name not in photos
         raw=base64.b64decode(data,validate=True);assert 0<len(raw)<1024*1024
         (folder/f"lake-{name}.png").write_bytes(raw);photos[name]=hashlib.sha256(raw).hexdigest()
        if "ERROR:" in line or "shader error" in line.lower() or "context lost" in line.lower():errors.append(line)
       except Exception as e:errors.append(str(e))
     page.on("console",on_console);page.on("pageerror",lambda e:errors.append(str(e)))
     try:
      page.goto(base+"index.html",wait_until="domcontentloaded",timeout=60000)
      page.locator("#play").tap(timeout=60000)
      deadline=time.monotonic()+300
      while time.monotonic()<deadline:
       snapshot=stream.snapshot()["actual_browser_response_sha256"]
       if len(snapshot)==4 and all(x["loading_finished"] for x in snapshot):break
       if stream.errors or errors:raise AssertionError((stream.snapshot(),errors))
       page.wait_for_timeout(200)
      stream.verify(actual_bodies);verify_initial_large_pace(paced,inv)
      for i in range(1,16):
       # First authoritative shadow frame follows actual R8 and lake source
       # proofs. Subsequent original fixture 30s ack remains unchanged.
       page.wait_for_function("(id)=>window.__projectorRasterReady?.id===id || !!window.__projectorRasterError",arg=i,timeout=900000 if i==1 else 30000)
       ready=page.evaluate("window.__projectorRasterReady");assert ready and ready["id"]==i
       phase=(i-1)//3;kind=("projected","repeat","without")[(i-1)%3]
       assert (ready["phase"],ready["kind"])==(phase,kind)
       stem=f"{phase}-{kind}";shadow.read_png(ready["engine_png"],folder/(stem+"-engine.png"))
       metrics=page.evaluate("()=>{const c=document.querySelector('#canvas'),r=c.getBoundingClientRect(),g=c.getContext('webgl2');return {rect:[r.x,r.y,r.width,r.height],inner:[innerWidth,innerHeight],visual:[visualViewport.width,visualViewport.height,visualViewport.offsetLeft,visualViewport.offsetTop],dpr:devicePixelRatio,backing:[c.width,c.height],gl:[g.drawingBufferWidth,g.drawingBufferHeight],renderer:g.getParameter(g.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL)}}")
       assert metrics["rect"]==[0,0,960,540] and metrics["inner"]==[960,540] and metrics["visual"]==[960,540,0,0] and metrics["dpr"]==1 and metrics["backing"]==metrics["gl"]==[960,540] and "swiftshader" in metrics["renderer"].lower()
       with shadow.screenshot_deadline(20):
        raw,proof=shadow.capture_page_surface(page,cdp,metrics["inner"],metrics["visual"],metrics["dpr"]);shadow.verify_same_target(page,cdp,proof)
       (folder/(stem+"-browser.png")).write_bytes(raw)
       captures.append({"id":i,"phase":phase,"kind":kind,"actual_metrics":metrics,"actual_target":proof,"engine_sha256":sha(folder/(stem+"-engine.png")),"browser_sha256":sha(raw)})
       page.evaluate("(id)=>{window.__projectorRasterAck=id}",i)
      page.wait_for_function("window.__projectorRasterResult || window.__projectorRasterError",timeout=30000)
      shadow_result=page.evaluate("window.__projectorRasterResult");assert shadow_result
      assert len(r8)==len(r8_identity)==len(lake_summaries)==len(lake_id)==1 and len(lake_rows)==762 and set(photos)==set(LABELS) and not errors
      assert any("WebGL 2.0" in x and "Compatibility" in x for x in (folder/"console.log").read_text().splitlines())
      # Exact original tiny-authoritative worklet membership proof, bounded
      # same-request body only when actual page CDP observes the worklet.
      worklets={"index.audio.position.worklet.js","index.audio.worklet.js"}
      for rid,response in responses.items():
       name=response["url"].rsplit("/",1)[-1]
       if name not in worklets:continue
       assert name not in worklet_actual and requests[rid]==response["url"]==base+name and rid in finished and response["status"]==200 and inv[name]["bytes"]<=1024*1024
       b=cdp.send("Network.getResponseBody",{"requestId":rid})
       raw=base64.b64decode(b["body"],validate=True) if b["base64Encoded"] else b["body"].encode()
       assert len(raw)==inv[name]["bytes"] and hashlib.sha256(raw).hexdigest()==inv[name]["sha256"]
       worklet_actual[name]=hashlib.sha256(raw).hexdigest()
      server_names={}
      required=set(PROTECTED)
      for r in server.actual_served:
       name=r["name"].removeprefix("tirechaos/")
       if name not in required|worklets:continue
       assert r["path"]==r["request_target"]=="/tirechaos/"+name and r["host"]==f"127.0.0.1:{server.server_port}" and name not in server_names
       assert r["status"]==200 and r["complete"] is True and r["bytes_sent"]==inv[name]["bytes"] and r["sha256"]==inv[name]["sha256"]
       server_names[name]=r
      assert required<=set(server_names) and set(worklet_actual)<=set(server_names)
      assert inventory_files(served)==inv
      (folder/"actual-source-transport.json").write_text(json.dumps({"actual_bodies":actual_bodies,"paced":paced,"server":server_names,"actual_worklet_page_hashes":worklet_actual,"sealed_worklets":{n:inv[n] for n in worklets}},indent=2)+"\n")
     finally:
      (folder/"r8.json").write_text(json.dumps({"identity":r8_identity,"summaries":r8,"errors":errors},indent=2)+"\n")
      (folder/"lake.json").write_text(json.dumps({"identity":lake_id,"rows":lake_rows,"summaries":lake_summaries,"actual_png_sha":photos,"errors":errors},indent=2)+"\n")
      (folder/"raw-result.json").write_text(json.dumps(shadow_result,indent=2)+"\n")
      (folder/"captures.json").write_text(json.dumps(captures,indent=2)+"\n")
      (folder/"errors.json").write_text(json.dumps(errors)+"\n")
      (folder/"actual-stream-partial.json").write_text(json.dumps(stream.snapshot(),indent=2)+"\n")
      (folder/"actual-server-requests.json").write_text(json.dumps(server.actual_served,indent=2)+"\n")
      context.close();server.shutdown();server.server_close();thread.join(timeout=5)
  finally:br.close()
 assert inventory_files(dist)==sealed
def main():
 a=argparse.ArgumentParser();a.add_argument("--stage",type=pathlib.Path,required=True);a.add_argument("--out",type=pathlib.Path,required=True);a.add_argument("--godot",required=True);a.add_argument("--chromium",required=True);x=a.parse_args()
 stage=fresh(x.stage);out=fresh(x.out);assert stage!=out and stage not in out.parents and out not in stage.parents
 out.mkdir();verify_source()
 try:
  sys.path.insert(0,str(G/"tools"));import build_web
  build_web.configure_stage(stage,reuse=False,world_preview=True,ipad_full_quality_review=True,ipad_virtual_keyboard_review=False,ipad_capability_review=False)
  assert tuple(build_web.EXACT_DATA_TEXTURES)==DATA
  run([x.godot,"--headless","--path",stage,"--editor","--import","--quit"],out/"import.log",420)
  run([x.godot,"--headless","--path",stage,"--script",G/"tests/web_exact_data_texture_qa.gd","--",*("--exact-data-texture=res://"+n for n in DATA)],out/"actual-web-exact-import.log",120)
  lines=(out/"actual-web-exact-import.log").read_text().splitlines();prefix="PASS actual staged raw and imported shader data bytes res://"
  actual=[l for l in lines if l.startswith(prefix)]
  assert tuple(l[len(prefix):].split(" source=",1)[0] for l in actual)==DATA and all(l.endswith(" no_mips=true cpu_uncompressed=true") for l in actual) and lines.count("WEB EXACT DATA QA 6/6")==1
  probe=stage_probe(stage);(out/"source-identity.json").write_text(json.dumps({"runtime":RUNTIME,"pins":PINS,"qa_only_stage":probe,"hardware_claim":False},indent=2)+"\n")
  run([x.godot,"--headless","--path",stage,"--editor","--import","--quit"],out/"qa-only-import.log",420)
  for script in ("qa_compound_main.gd","qa_compound_r8.gd","qa_compound_lake.gd","qa_compound_shadow.gd","qa_lake_uniform_web_pixels.gd"):
   run([x.godot,"--headless","--path",stage,"--check-only","--script",stage/"scripts"/script],out/(script+"-parse.log"),60)
  dist=out/"PRIVATE-QA-DIST-DO-NOT-PUBLISH";dist.mkdir()
  run([x.godot,"--headless","--path",stage,"--export-release","Web",dist/"index.html"],out/"qa-only-export.log",420)
  assert (dist/"index.pck").stat().st_size<=build_web.IPAD_REVIEW_MAX_PACK_BYTES
  (out/"qa-only-export-seal.json").write_text(json.dumps(inventory_files(dist),indent=2)+"\n")
  browser(dist,out,x.chromium)
 finally:verify_source()
if __name__=="__main__":main()
