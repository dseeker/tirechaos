#!/usr/bin/env python3
"""Actual Web lake uniform QA-only export, exact native fixture adapted."""
from __future__ import annotations
import argparse,base64,functools,hashlib,http.server,json,pathlib,subprocess,sys,threading,time
sys.dont_write_bytecode=True
ROOT=pathlib.Path(__file__).resolve().parents[1]
G=ROOT/"godot"
RUNTIME="5267a33491860aa6a564b930ed429b5e2135d4f7"
PINS={
 "godot/scripts/lake_impact_uniforms_review.gd":"e2616222db270c194fde2dce77c2aa25b33fc79c",
 "godot/scripts/swiss/swiss_tarns.gd":"df57f88449b240bc6854738becac8030a0ebd29e",
 "godot/scripts/mountain_world.gd":"6600001bb1b2f2a89dde35121fd146cc12e061c6",
 "godot/scripts/experimental_features.gd":"1ef796d9e172d3d13fceb1766710f8274a46d59d",
 "godot/scripts/player_settings.gd":"8af5fcfe237ef15c3d3f26db88fccce244457305",
 "godot/scripts/swiss/swiss_terrain.gd":"fc4b45a11165a4d95e80ba76d3c1c9afee20ee47",
 "godot/scripts/web_profile.gd":"8c3c03e9a484eac59b73f73bc2ee7218e8de586d",
 "godot/shaders/lake.gdshader":"c5307517823b1553d0960714d71411b28c2414fe",
 "godot/shaders/lake_web.gdshader":"028f54decc2cc8b64a567076fb331fb3bc072371",
 "godot/tests/lake_impact_uniform_reuse_qa.gd":"c24215d37b94fdeda487c70b93fe1a4dc6ee9cd6",
 "qa/verify_lake_impact_uniform_reuse.py":"fc38a9c95750f03e805a952ea5bc83a1fe03e53d",
 "godot/tests/web_exact_data_texture_qa.gd":"39baf169520fc6706a469823d6a2c1a3a090d024",
 "godot/tools/build_web.py":"16c1a9ec0457e11abfa91c1f63b079fd6a77aed6",
 "godot/tools/ipad_web_full_quality_review.py":"65b6d14ac3b62283c01d121ccdfa8aaa591f5658",
 "godot/tools/ipad_webkit_compat_review.py":"65c47595e5301d5ee74cac820d2432821b70694c",
 "godot/project.godot":"ea29b8f6ef9dd252b7752f0157e5d4985cf7238f",
 "godot/export_presets.cfg":"6b242bf82aca1108f26ad76d7e183cb523a0a0f1",
 "godot/web/shell.html":"f12698c6b4edc714d3a54f00a1dfa59589bf6784",
}
DATA=("assets/career_tires/livery/sidewall_livery_masks.png","assets/career_tires/career_tread.png","assets/career_tires/career_sidewall.png","assets/career_tires/source_art/rubber_photo_residual.png","assets/career_tires/source_art/rubber_class_photo_residual.png","assets/elevation/everest/everest_survey_relief.png")
MARKER="const LAKE_QA_ARGS = [];"
ARGS={"stock":[],"positive":["--lake-impact-uniform-reuse"],"negative":["--lake-impact-uniform-reuse","--no-lake-impact-uniform-reuse"]}
ROW="LAKE WEB ACTUAL ROW "
PIXEL="LAKE WEB PIXELS "
SUMMARY="LAKE WEB ACTUAL SUMMARY "
IDENTITY="LAKE WEB ACTUAL IDENTITY "
LABELS=("dry","fixture_impact","stable_wet","expired")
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
def stage_probe(stage):
 native=(G/"tests/lake_impact_uniform_reuse_qa.gd").read_text()
 s=unique(native,"extends SceneTree","extends Node")
 s=unique(s,'func _initialize()->void:call_deferred("run")','func _ready()->void:call_deferred("run")')
 s=unique(s,"assert(DisplayServer.get_name()==\"headless\")",'''assert(OS.has_feature("web") and WebProfile.ipad_full_quality_active() and OS.is_userfs_persistent() and RenderingServer.get_current_rendering_method()=="gl_compatibility")
	print("LAKE WEB ACTUAL IDENTITY ",JSON.stringify({"actual_web":OS.has_feature("web"),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"full_quality":WebProfile.ipad_full_quality_active(),"quality_index":get_tree().root.get_node("PlayerSettings").values.quality,"quality_scale":get_tree().root.scaling_3d_scale,"actual_userfs":OS.is_userfs_persistent()}))''')
 assert s.count("root.add_child(")==2
 s=s.replace("root.add_child(","get_tree().root.add_child(")
 s=unique(s,'root.get_node("PlayerSettings")\n\tvar status','get_tree().root.get_node("PlayerSettings")\n\tvar status')
 s=unique(s,"assert(w.lake_fx.is_empty()) # headless does not create actual splash nodes","assert(w.lake_fx.is_empty()) # actual Web splash lifetime ended")
 # Preserve each actual native source test/readback and summary field, but
 # emit one row per line to avoid a 700KiB single browser console message.
 s=unique(s,'print("LAKE IMPACT UNIFORM REUSE QA ",JSON.stringify({"requested":expected,','for row in rows:print("LAKE WEB ACTUAL ROW ",JSON.stringify(row))\n\tvar pixel_probe:=preload("res://scripts/qa_lake_uniform_web_pixels.gd").new()\n\tvar pixels:Dictionary=await pixel_probe.run(self)\n\tprint("LAKE WEB ACTUAL SUMMARY ",JSON.stringify({"requested":expected,"actual_pixel_proof":pixels,')
 s=unique(s,'"actual_shader_readback_rows":rows,','')
 s=unique(s,"quit(0)","get_tree().quit(0)")
 gd=stage/"scripts/qa_lake_uniform_web_probe.gd";pixel=stage/"scripts/qa_lake_uniform_web_pixels.gd";scene=stage/"scenes/qa_lake_uniform_web_probe.tscn"
 assert not gd.exists() and not pixel.exists() and not scene.exists()
 gd.write_text(s);pixel.write_bytes((G/"tests/lake_impact_uniform_web_pixels_qa.gd").read_bytes())
 scene.write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://scripts/qa_lake_uniform_web_probe.gd" id="1"]\n[node name="QAOnlyLakeWebProbe" type="Node"]\nscript = ExtResource("1")\n')
 p=stage/"project.godot";p.write_text(unique(p.read_text(),'run/main_scene="res://scenes/descent_next_gen.tscn"','run/main_scene="res://scenes/qa_lake_uniform_web_probe.tscn"'))
 shell=stage/"web/shell.html";s=unique(shell.read_text(),"const previewArgs = WORLD_PREVIEW_EXPORT",MARKER+"\n    const previewArgs = WORLD_PREVIEW_EXPORT")
 shell.write_text(unique(s,'"--v04-world-preview", "--ipad-full-quality-review"]','"--v04-world-preview", "--ipad-full-quality-review", ...LAKE_QA_ARGS]'))
 return {str(p.relative_to(stage)):sha(p) for p in (gd,pixel,scene,p,shell)}
def browser(dist,out,chromium):
 from playwright.sync_api import sync_playwright
 original=(dist/"index.html").read_text()
 for key,args in ARGS.items():(dist/f"{key}.html").write_text(unique(original,MARKER,"const LAKE_QA_ARGS = "+json.dumps(args)+";"))
 handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist));server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
 thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
 try:
  with sync_playwright() as pw:
   br=pw.chromium.launch(executable_path=chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
   try:
    for arm in ARGS:
     ctx=br.new_context(viewport={"width":1180,"height":820})
     p=ctx.new_page();rows=[];photos={};summaries=[];identity=[];errors=[];requests=[]
     with (out/f"{arm}.log").open("w") as log:
      def on_console(msg):
       text=msg.text;log.write(text+"\n");log.flush()
       for line in text.splitlines():
        try:
         if line.startswith(ROW):rows.append(json.loads(line[len(ROW):]))
         if line.startswith(IDENTITY):identity.append(json.loads(line[len(IDENTITY):]))
         if line.startswith(SUMMARY):summaries.append(json.loads(line[len(SUMMARY):]))
         if line.startswith(PIXEL):
          name,data=line[len(PIXEL):].split(" ",1);assert name in LABELS and name not in photos
          raw=base64.b64decode(data,validate=True);assert 0<len(raw)<1024*1024
          path=out/f"{arm}-{name}.png";path.write_bytes(raw);photos[name]=hashlib.sha256(raw).hexdigest()
         if "SCRIPT ERROR:" in line or "PARSE ERROR:" in line:errors.append(line)
        except Exception as e:errors.append(("readback decode",str(e)))
      def on_error(e):
       errors.append(str(e));log.write("PAGEERROR "+str(e)+"\n");log.flush()
      p.on("console",on_console);p.on("pageerror",on_error);p.on("response",lambda r:requests.append([r.url,r.status]))
      try:
       p.goto(f"http://127.0.0.1:{server.server_port}/{arm}.html",wait_until="domcontentloaded",timeout=60000)
       p.locator("#play").click(timeout=60000)
       deadline=time.monotonic()+900
       while time.monotonic()<deadline and not summaries and not errors:p.wait_for_timeout(200)
       assert len(rows)==762 and len(identity)==len(summaries)==1 and set(photos)==set(LABELS) and not errors,(arm,len(rows),len(identity),len(summaries),photos,errors)
      finally:
       (out/f"{arm}.json").write_text(json.dumps({"identity":identity,"rows":rows,"summaries":summaries,"actual_png_sha":photos,"errors":errors,"requests":requests},indent=2)+"\n")
       ctx.close()
   finally:br.close()
 finally:server.shutdown();server.server_close();thread.join(timeout=5)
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
  run([x.godot,"--headless","--path",stage,"--check-only","--script",stage/"scripts/qa_lake_uniform_web_probe.gd"],out/"qa-only-parse.log",60)
  dist=out/"PRIVATE-QA-DIST-DO-NOT-PUBLISH";dist.mkdir()
  run([x.godot,"--headless","--path",stage,"--export-release","Web",dist/"index.html"],out/"qa-only-export.log",420)
  assert (dist/"index.pck").stat().st_size<=build_web.IPAD_REVIEW_MAX_PACK_BYTES
  (out/"qa-only-export-seal.json").write_text(json.dumps({name:sha(dist/name) for name in ("index.html","index.js","index.wasm","index.pck")},indent=2)+"\n")
  browser(dist,out,x.chromium)
 finally:verify_source()
if __name__=="__main__":main()
