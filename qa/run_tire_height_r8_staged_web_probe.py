#!/usr/bin/env python3
"""Isolated QA-only exact full-quality Web stage and browser R8 source probe.

Never publish/export to production dist. Original source fixture/comparator
remain unchanged. Browser probe exists only inside explicitly fresh QA stage.
"""
from __future__ import annotations
import argparse, functools, hashlib, http.server, json, os, pathlib, subprocess, sys, threading, time
sys.dont_write_bytecode=True
ROOT=pathlib.Path(__file__).resolve().parents[1]
G=ROOT/"godot"
PINS={
 "godot/scripts/career_tire_art.gd":"c88ec47d51ec21021bfbb0de4d5217ea1aa40b16",
 "godot/tests/tire_height_r8_review_qa.gd":"e52d212498320c6a0c05c87e359d4bf4d6f360c3",
 "qa/verify_tire_height_r8_review.py":"0b5158f0721f55e09719d9fa38fb784763ec273f",
 "godot/tools/build_web.py":"16c1a9ec0457e11abfa91c1f63b079fd6a77aed6",
 "godot/tools/ipad_web_full_quality_review.py":"65b6d14ac3b62283c01d121ccdfa8aaa591f5658",
 "godot/tools/ipad_webkit_compat_review.py":"65c47595e5301d5ee74cac820d2432821b70694c",
 "godot/tests/web_exact_data_texture_qa.gd":"39baf169520fc6706a469823d6a2c1a3a090d024",
 "godot/scripts/web_profile.gd":"8c3c03e9a484eac59b73f73bc2ee7218e8de586d",
 "godot/assets/career_tires/career_tread.png.import":"c57c234712c5a1313d546df11ff183518a9e1762",
 "godot/project.godot":"ea29b8f6ef9dd252b7752f0157e5d4985cf7238f",
 "godot/export_presets.cfg":"6b242bf82aca1108f26ad76d7e183cb523a0a0f1",
 "godot/web/shell.html":"f12698c6b4edc714d3a54f00a1dfa59589bf6784",
}
ARMS={"stock":[],"positive":["--tire-height-r8-review"],"negative":["--tire-height-r8-review","--no-tire-height-r8-review"]}
FIXTURE=G/"tests/tire_height_r8_review_qa.gd"
COMPARATOR=ROOT/"qa/verify_tire_height_r8_review.py"
MARKER="TIRE HEIGHT R8 SOURCE QA "
WEB_MARKER="TIRE HEIGHT R8 ACTUAL WEB PROBE "
ARGS_MARKER="const R8_QA_ARGS = [];"
SOURCE_BASE="b1534841f8add586765cab3618abc4c41c539106"
def git_blob(p):
 b=p.read_bytes()
 return hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def verify_source():
 for path,expected in PINS.items():
  actual=git_blob(ROOT/path)
  assert actual==expected,(path,actual,expected)
def unique(s,old,new):
 assert s.count(old)==1,("missing/ambiguous stage-only marker",old)
 return s.replace(old,new,1)
def outside_fresh(p):
 p=p.resolve()
 assert p!=ROOT and ROOT not in p.parents,("QA path must be outside source",p)
 assert not p.exists() or (p.is_dir() and not any(p.iterdir())),("not a fresh QA directory",p)
 return p
def run(cmd,log,timeout,env=None):
 log.parent.mkdir(parents=True,exist_ok=True)
 with log.open("w") as f:
  f.write("ACTUAL COMMAND "+repr([str(x) for x in cmd])+"\n");f.flush()
  r=subprocess.run([str(x) for x in cmd],stdout=f,stderr=subprocess.STDOUT,timeout=timeout,env=env)
 assert r.returncode==0,(cmd,r.returncode,log)
 assert "SCRIPT ERROR:" not in log.read_text() and "PARSE ERROR:" not in log.read_text(),log
def isolated_env(out,name):
 env=os.environ.copy()
 for key,suffix in (("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
  p=out/"isolated"/name/suffix;p.mkdir(parents=True,exist_ok=True);p.chmod(0o700);env[key]=str(p)
 return env
def stage_probe(stage):
 # Original source proof remains byte-identical. Adapt only entry plumbing,
 # actual Web/full-quality identity assertion and a yield after each mesh.
 s=FIXTURE.read_text()
 s=unique(s,"extends SceneTree","extends Node")
 s=unique(s,'func _initialize()->void:call_deferred("run")','func _ready()->void:call_deferred("run")')
 s=unique(s,"func run()->void:\n",'''func run()->void:
 assert(OS.has_feature("web") and RenderingServer.get_current_rendering_method()=="gl_compatibility" and WebProfile.ipad_full_quality_active())
 print("TIRE HEIGHT R8 ACTUAL WEB PROBE ",JSON.stringify({"actual_web":OS.has_feature("web"),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"actual_full_quality":WebProfile.ipad_full_quality_active()}))
''')
 s=unique(s,"  Art._cache.clear();mesh=null\n","  Art._cache.clear();mesh=null\n  await get_tree().process_frame\n")
 s=unique(s,'print("TIRE HEIGHT R8 SOURCE QA ",JSON.stringify(report));quit(0)','print("TIRE HEIGHT R8 SOURCE QA ",JSON.stringify(report));get_tree().quit(0)')
 gd=stage/"scripts/qa_r8_runtime_probe.gd";scene=stage/"scenes/qa_r8_runtime_probe.tscn"
 assert not gd.exists() and not scene.exists()
 gd.write_text(s)
 scene.write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://scripts/qa_r8_runtime_probe.gd" id="1"]\n[node name="QAOnlyR8Probe" type="Node"]\nscript = ExtResource("1")\n')
 p=stage/"project.godot"
 p.write_text(unique(p.read_text(),'run/main_scene="res://scenes/descent_next_gen.tscn"','run/main_scene="res://scenes/qa_r8_runtime_probe.tscn"'))
 shell=stage/"web/shell.html";s=shell.read_text()
 # Exact existing full-quality preview args retained; only this ephemeral
 # QA shell adds fixed flags. No URL-controlled arbitrary engine args.
 s=unique(s,"const previewArgs = WORLD_PREVIEW_EXPORT",ARGS_MARKER+"\n    const previewArgs = WORLD_PREVIEW_EXPORT")
 s=unique(s,'"--v04-world-preview", "--ipad-full-quality-review"]','"--v04-world-preview", "--ipad-full-quality-review", ...R8_QA_ARGS]')
 shell.write_text(s)
 return {str(gd.relative_to(stage)):sha(gd),str(scene.relative_to(stage)):sha(scene),str(p.relative_to(stage)):sha(p),str(shell.relative_to(stage)):sha(shell)}
def browser_arms(dist,out,chromium,timeout):
 from playwright.sync_api import sync_playwright
 original=(dist/"index.html").read_text()
 assert original.count(ARGS_MARKER)==1
 pages={}
 for name,flags in ARMS.items():
  p=dist/f"qa-{name}.html"
  p.write_text(unique(original,ARGS_MARKER,"const R8_QA_ARGS = "+json.dumps(flags)+";"));pages[name]=p.name
 handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist))
 server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
 thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
 try:
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
   try:
    for arm in ARMS:
     context=browser.new_context(viewport={"width":1180,"height":820})
     p=context.new_page();log=out/f"{arm}.log";errors=[];seen=[];web=[]
     with log.open("w") as f:
      def on_console(msg):
       text=msg.text;f.write(text+"\n");f.flush()
       for line in text.splitlines():
        if line.startswith(MARKER):seen.append(line)
        if line.startswith(WEB_MARKER):web.append(line)
        if "SCRIPT ERROR:" in line or "PARSE ERROR:" in line:errors.append(line)
      def on_error(error):
       errors.append(str(error));f.write("PAGEERROR "+str(error)+"\n");f.flush()
      p.on("console",on_console);p.on("pageerror",on_error)
      deadline=time.monotonic()+timeout
      try:
       p.goto(f"http://127.0.0.1:{server.server_port}/{pages[arm]}",wait_until="domcontentloaded",timeout=60000)
       p.locator("#play").click(timeout=60000)
       while time.monotonic()<deadline and not seen and not errors:p.wait_for_timeout(500)
       assert len(seen)==len(web)==1 and not errors,(arm,seen,web,errors)
       identity=json.loads(web[0][len(WEB_MARKER):])
       assert identity["actual_web"] is True and identity["renderer"]=="gl_compatibility" and identity["actual_full_quality"] is True and identity["driver"],identity
       (out/f"{arm}-actual-web-identity.json").write_text(json.dumps(identity,indent=2)+"\n")
      finally:context.close()
   finally:browser.close()
 finally:server.shutdown();server.server_close();thread.join(timeout=5)
def main():
 a=argparse.ArgumentParser()
 a.add_argument("--stage",type=pathlib.Path,required=True);a.add_argument("--out",type=pathlib.Path,required=True)
 a.add_argument("--godot",required=True);a.add_argument("--chromium")
 a.add_argument("--staged-only",action="store_true",help="Run actual staged import/source parity only, no browser export.")
 a.add_argument("--source-timeout",type=int,default=420);a.add_argument("--browser-timeout",type=int,default=900)
 x=a.parse_args();assert 1<=x.source_timeout<=900 and 1<=x.browser_timeout<=1800
 assert x.staged_only or x.chromium,"Actual browser proof requires explicit Chromium binary"
 stage=outside_fresh(x.stage);out=outside_fresh(x.out)
 assert stage!=out and stage not in out.parents and out not in stage.parents
 out.mkdir(parents=True,exist_ok=True);verify_source()
 sys.path.insert(0,str(G/"tools"));import build_web
 try:
  build_web.configure_stage(stage,reuse=False,world_preview=True,ipad_full_quality_review=True,ipad_virtual_keyboard_review=False,ipad_capability_review=False)
  assert "iPad full-quality review" in (stage/".tire-chaos-web-staging").read_text()
  assert git_blob(stage/"scripts/career_tire_art.gd")==PINS["godot/scripts/career_tire_art.gd"]
  (out/"source-identity.json").write_text(json.dumps({"actual_pinned_b153_source":SOURCE_BASE,"source_blob_pins":PINS,"scope":"QA-only dedicated full-quality Compatibility staged import; no release or hardware claim"},indent=2)+"\n")
  run([x.godot,"--headless","--path",stage,"--editor","--import","--quit"],out/"import.log",420)
  run([x.godot,"--headless","--path",stage,"--script",G/"tests/web_exact_data_texture_qa.gd","--",*("--exact-data-texture=res://"+name for name in build_web.EXACT_DATA_TEXTURES)],out/"actual-web-exact-import.log",120)
  # Exact current builder has six data paths (contact-alpha has its own
  # separate two-path source test; it is not a seventh data texture).
  expected_data_paths=(
   "assets/career_tires/livery/sidewall_livery_masks.png",
   "assets/career_tires/career_tread.png",
   "assets/career_tires/career_sidewall.png",
   "assets/career_tires/source_art/rubber_photo_residual.png",
   "assets/career_tires/source_art/rubber_class_photo_residual.png",
   "assets/elevation/everest/everest_survey_relief.png",
  )
  assert tuple(build_web.EXACT_DATA_TEXTURES)==expected_data_paths
  exact_log=(out/"actual-web-exact-import.log").read_text().splitlines()
  prefix="PASS actual staged raw and imported shader data bytes res://"
  actual_passes=[line for line in exact_log if line.startswith(prefix)]
  assert len(actual_passes)==len(expected_data_paths)
  assert tuple(line[len(prefix):].split(" source=",1)[0] for line in actual_passes)==expected_data_paths
  assert all(line.endswith(" no_mips=true cpu_uncompressed=true") for line in actual_passes)
  assert exact_log.count("WEB EXACT DATA QA 6/6")==1
  staged=out/"staged-arms";staged.mkdir()
  for name,flags in ARMS.items():
   run([x.godot,"--headless","--path",stage,"--script",FIXTURE,"--",*flags],staged/f"{name}.log",x.source_timeout,isolated_env(out,"staged-"+name))
  run([sys.executable,COMPARATOR,staged],out/"actual-staged-comparator.log",30)
  if x.staged_only:return
  probe=stage_probe(stage);(out/"qa-only-stage-probe-hashes.json").write_text(json.dumps(probe,indent=2)+"\n")
  run([x.godot,"--headless","--path",stage,"--editor","--import","--quit"],out/"qa-only-probe-import.log",420)
  dist=out/"PRIVATE-QA-ONLY-DO-NOT-PUBLISH";dist.mkdir()
  run([x.godot,"--headless","--path",stage,"--export-release","Web",dist/"index.html"],out/"qa-only-probe-export.log",420)
  for name in ("index.html","index.js","index.wasm","index.pck"):assert (dist/name).is_file()
  assert (dist/"index.pck").stat().st_size<=build_web.IPAD_REVIEW_MAX_PACK_BYTES
  (out/"qa-only-export-hashes.json").write_text(json.dumps({name:sha(dist/name) for name in ("index.html","index.js","index.wasm","index.pck")},indent=2)+"\n")
  web=out/"actual-browser-arms";web.mkdir()
  browser_arms(dist,web,x.chromium,x.browser_timeout)
  run([sys.executable,COMPARATOR,web],out/"actual-browser-comparator.log",30)
 finally:verify_source()
if __name__=="__main__":main()
