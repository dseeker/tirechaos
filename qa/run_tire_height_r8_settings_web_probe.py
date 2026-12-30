#!/usr/bin/env python3
"""Actual Chromium raw-pointer Settings/reload proof, QA-only export."""
from __future__ import annotations
import argparse,functools,hashlib,http.server,json,math,os,pathlib,subprocess,sys,threading,time
sys.dont_write_bytecode=True
ROOT=pathlib.Path(__file__).resolve().parents[1]
G=ROOT/"godot"
RUNTIME="2eb9d115645995931abfdd02b914a58570bc3c65"
PINS={
 "godot/scripts/career_tire_art.gd":"d31ad1826e70ece5e4ebaab61be4535744ed18e4",
 "godot/scripts/experimental_features.gd":"6ba1a544acacc7612523a7374037e23dd4baa2f0",
 "godot/scripts/player_settings.gd":"8af5fcfe237ef15c3d3f26db88fccce244457305",
 "godot/scripts/web_status.gd":"2ec81ee9dd5861f8e3640628fea23f4d0e6b13af",
 "godot/scripts/web_profile.gd":"8c3c03e9a484eac59b73f73bc2ee7218e8de586d",
 "godot/tools/build_web.py":"16c1a9ec0457e11abfa91c1f63b079fd6a77aed6",
 "godot/tools/ipad_web_full_quality_review.py":"65b6d14ac3b62283c01d121ccdfa8aaa591f5658",
 "godot/tools/ipad_webkit_compat_review.py":"65c47595e5301d5ee74cac820d2432821b70694c",
 "godot/tests/web_exact_data_texture_qa.gd":"39baf169520fc6706a469823d6a2c1a3a090d024",
 "godot/project.godot":"ea29b8f6ef9dd252b7752f0157e5d4985cf7238f",
 "godot/export_presets.cfg":"6b242bf82aca1108f26ad76d7e183cb523a0a0f1",
 "godot/web/shell.html":"f12698c6b4edc714d3a54f00a1dfa59589bf6784",
}
DATA=("assets/career_tires/livery/sidewall_livery_masks.png","assets/career_tires/career_tread.png","assets/career_tires/career_sidewall.png","assets/career_tires/source_art/rubber_photo_residual.png","assets/career_tires/source_art/rubber_class_photo_residual.png","assets/elevation/everest/everest_survey_relief.png")
FIXTURE=G/"tests/tire_height_r8_settings_web_probe.gd"
MARKER="const R8_QA_ARGS = [];"
ARGS={"stock":[],"negative":["--no-tire-height-r8-review"],"positive":["--tire-height-r8-review"],"both":["--tire-height-r8-review","--no-tire-height-r8-review"]}
EXPECTED=[("fresh-write-on","stock",False,False,False,True),("saved-on-cli-negative","negative",True,False,True,None),("saved-on-write-off","stock",True,True,False,False),("saved-off","reload",False,False,False,None),("saved-off-cli-positive","positive",False,True,True,None),("saved-off-cli-both","both",False,False,True,None)]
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
def state(p):
 return p.evaluate("""()=>{const c=document.querySelector('canvas'),r=c?.getBoundingClientRect();return {q:window.__tcR8SettingsQA||null,canvas:r?{css:[r.left,r.top,r.width,r.height],backing:[c.width,c.height]}:null,dom:window.__tcR8DOM||[]}}""")
def wait(p,condition,timeout=90):
 end=time.monotonic()+timeout
 while time.monotonic()<end:
  x=state(p)
  if x["q"] and condition(x):return x
  p.wait_for_timeout(200)
 raise AssertionError(("actual Web state timeout",state(p)))
def geom(x,key):
 q=x["q"];row=q["targets"][key];assert row and row["clip"][2]>0 and row["clip"][3]>0,(key,row)
 css=x["canvas"]["css"];bw,bh=x["canvas"]["backing"]
 assert [bw,bh]==q["backing"] and bw>0 and bh>0
 a,b,c,d,ox,oy=q["transform"]
 assert abs(b)+abs(c)<1e-6 and min(a,d)>0
 l,t,w,h=row["clip"]
 u=l+w/2;v=t+h/2
 px=css[0]+(a*u+ox)*css[2]/bw;py=css[1]+(d*v+oy)*css[3]/bh
 assert css[0]<=px<css[0]+css[2] and css[1]<=py<css[1]+css[3]
 return {"logical":[u,v],"css":[px,py],"clip_logical":row["clip"],"clipped_css_size":[a*w*css[2]/bw,d*h*css[3]/bh],"name":row["name"]}
def pointer_click(p,key,actions):
 x=state(p);g=geom(x,key);before=x["q"]["input"];last_input=before[-1]["seq"] if before else 0;dom_before=len(x["dom"])
 p.mouse.click(*g["css"])
 def matching(y):
  new=[r for r in y["q"]["input"] if r["seq"]>last_input]
  good=[r for r in new if r["button"]==1 and math.dist(r["xy"],g["logical"])<=3.0]
  dom=[r for r in y["dom"][dom_before:] if r["trusted"] and r["pointerType"]=="mouse" and r["type"] in ("pointerdown","pointerup") and math.dist(r["xy"],g["css"])<=2.0]
  return len(good)>=2 and good[0]["pressed"] is True and good[-1]["pressed"] is False and len(dom)==2 and [r["type"] for r in dom]==["pointerdown","pointerup"]
 y=wait(p,matching,20)
 actions.append({"target":key,"mapping":g,"actual_engine":[r for r in y["q"]["input"] if r["seq"]>last_input],"trusted_dom":y["dom"][dom_before:]})
 return y
def open_feature(p,actions):
 wait(p,lambda x:bool(x["q"]["targets"]["settings"]))
 pointer_click(p,"settings",actions)
 wait(p,lambda x:x["q"]["settings_visible"] and bool(x["q"]["targets"]["experimental"]))
 pointer_click(p,"experimental",actions)
 x=wait(p,lambda x:x["q"]["experimental_visible"])
 if x["q"]["targets"]["surface_tab"]:
  pointer_click(p,"surface_tab",actions)
  wait(p,lambda y:y["q"]["category"]==2)
 for i in range(12):
  x=state(p);r=x["q"]["targets"]["r8"]
  if r and r["clip"][3]>=r["rect"][3]-.5 and r["clip"][2]>=r["rect"][2]-.5:return x
  g=geom(x,"scroll");old=x["q"]["scroll_y"]
  p.mouse.move(*g["css"]);p.mouse.wheel(0,440)
  y=wait(p,lambda z:z["q"]["scroll_y"]>old,10)
  actions.append({"target":"scroll","actual_wheel_css":g["css"],"scroll_before":old,"scroll_after":y["q"]["scroll_y"]})
 raise AssertionError(("actual checkbox not fully visible",state(p)))
def check_start(q,saved,active,locked):
 assert q["actual_web"] is True and q["renderer"]=="gl_compatibility" and q["driver"] and q["full_quality"] is True
 assert q["quality_index"]==2 and q["quality_scale"]==1 and q["hardware_claim"] is False
 s=q["startup"];assert s["saved"]==saved and s["runtime_effective"]==active and s["cli_locked"]==locked and not s["pending_restart"]
 assert q["status"]==s
 assert q["cache"]["cache_same"] and q["cache"]["other_settings_career_unchanged"]
 assert q["cache"]["cpu_bytes"]==(5898240 if active else 23592960)
 assert q["cache"]["source_rgba"]=="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba"
 assert q["cache"]["red"]=="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
def browser(dist,out,chromium):
 from playwright.sync_api import sync_playwright
 original=(dist/"index.html").read_text()
 for key,args in ARGS.items():
  (dist/f"{key}.html").write_text(unique(original,MARKER,"const R8_QA_ARGS = "+json.dumps(args)+";"))
 handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist))
 server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
 thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
 completed=[]
 try:
  with sync_playwright() as pw:
   br=pw.chromium.launch(executable_path=chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
   context=br.new_context(viewport={"width":1600,"height":900},device_scale_factor=1)
   context.add_init_script("""window.__tcR8DOM=[];for(const type of ['pointerdown','pointerup']){document.addEventListener(type,e=>window.__tcR8DOM.push({type,xy:[e.clientX,e.clientY],trusted:e.isTrusted,pointerType:e.pointerType}),true)}""")
   p=context.new_page()
   errors=[];console=[];requests=[]
   p.on("console",lambda msg:(console.append(msg.text),errors.append(msg.text) if "SCRIPT ERROR:" in msg.text or "PARSE ERROR:" in msg.text else None))
   p.on("pageerror",lambda e:errors.append(str(e)))
   p.on("response",lambda r:requests.append([r.url,r.status]))
   try:
    for phase,path,saved,active,locked,write in EXPECTED:
     actions=[];errors.clear();console.clear();requests.clear();before={};after={}
     try:
      if path=="reload":p.reload(wait_until="domcontentloaded",timeout=60000)
      else:p.goto(f"http://127.0.0.1:{server.server_port}/{path}.html",wait_until="domcontentloaded",timeout=60000)
      p.locator("#play").click(timeout=60000)
      x=wait(p,lambda z:z["q"]["seq"]>=2,180);before=x["q"];check_start(before,saved,active,locked)
      if phase=="fresh-write-on":assert not before["config_key_present"] and before["journal_key"] is None
      else:
       assert before["config_key_present"] and before["config_key"]==saved and before["journal_key"]==saved
       assert before["persistence"]["config_matches_preferences"] and before["persistence"]["browser_journal_saved"]
      x=open_feature(p,actions);q=x["q"]
      assert q["targets"]["r8"]["disabled"]==locked and q["toggle_pressed"]==(active if locked else saved)
      pointer_click(p,"r8",actions) if locked or write is not None else None
      if write is not None:
       x=wait(p,lambda z:z["q"]["status"]["saved"]==write and z["q"]["config_key"]==write and z["q"]["journal_key"]==write and z["q"]["persistence"]["config_matches_preferences"] and z["q"]["persistence"]["browser_journal_saved"])
       assert x["q"]["status"]["pending_restart"] and "RESTART REQUIRED" in x["q"]["toggle_label"]
       p.wait_for_timeout(2500) # supported journal + force_fs_sync; actual next process rechecks disk
      else:p.wait_for_timeout(400)
      after=state(p)["q"]
      want=saved if write is None else write
      assert after["status"]["saved"]==want and after["status"]["runtime_effective"]==active
      assert after["cache"]==before["cache"] and after["quality_scale"]==before["quality_scale"] and after["ordinary_values"]==before["ordinary_values"] and after["career_hash"]==before["career_hash"]
      assert (after["config_hash"]==before["config_hash"])==(write is None)
      assert (after["status"]["pending_restart"]==True)==(write is not None)
      if locked:assert "Locked" in after["toggle_label"]
      assert not errors,errors
      completed.append({"phase":phase,"before":before,"after":after,"actions":actions,"actual_pointer_transport":"trusted browser mouse, actual Godot MouseButton; not touch or physical iPad"})
      (out/"completed.json").write_text(json.dumps(completed,indent=2)+"\n")
      p.screenshot(path=str(out/f"{phase}.png"))
     finally:
      try:last=state(p)
      except Exception as e:last={"readback_error":str(e)}
      (out/f"{phase}.json").write_text(json.dumps({"phase":phase,"before":before,"after":after,"actions":actions,"last_state":last,"requests":requests,"errors":errors},indent=2)+"\n")
      (out/f"{phase}.log").write_text("\n".join(console)+"\n")
   finally:context.close();br.close()
 finally:server.shutdown();server.server_close();thread.join(timeout=5)
 assert len(completed)==len(EXPECTED)
 assert len({r["before"]["cache"]["mesh_sha"] for r in completed})==1
 print("ACTUAL WEB R8 SETTINGS 6/6 startups, 2 trusted UI toggle writes, same full640 mesh/source/cache, no quality change")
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
  gd=stage/"scripts/qa_r8_settings_web_probe.gd";scene=stage/"scenes/qa_r8_settings_web_probe.tscn"
  assert not gd.exists() and not scene.exists()
  gd.write_bytes(FIXTURE.read_bytes())
  scene.write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://scripts/qa_r8_settings_web_probe.gd" id="1"]\n[node name="QAOnlyR8SettingsProbe" type="Node"]\nscript = ExtResource("1")\n')
  p=stage/"project.godot";p.write_text(unique(p.read_text(),'run/main_scene="res://scenes/descent_next_gen.tscn"','run/main_scene="res://scenes/qa_r8_settings_web_probe.tscn"'))
  shell=stage/"web/shell.html";s=unique(shell.read_text(),"const previewArgs = WORLD_PREVIEW_EXPORT",MARKER+"\n    const previewArgs = WORLD_PREVIEW_EXPORT")
  shell.write_text(unique(s,'"--v04-world-preview", "--ipad-full-quality-review"]','"--v04-world-preview", "--ipad-full-quality-review", ...R8_QA_ARGS]'))
  (out/"source-identity.json").write_text(json.dumps({"runtime":RUNTIME,"pins":PINS,"qa_only_stage":{str(p.relative_to(stage)):sha(p) for p in (gd,scene,p,shell)},"hardware_claim":False},indent=2)+"\n")
  run([x.godot,"--headless","--path",stage,"--editor","--import","--quit"],out/"qa-only-import.log",420)
  dist=out/"PRIVATE-QA-DIST-DO-NOT-PUBLISH";dist.mkdir()
  run([x.godot,"--headless","--path",stage,"--export-release","Web",dist/"index.html"],out/"qa-only-export.log",420)
  assert (dist/"index.pck").stat().st_size<=build_web.IPAD_REVIEW_MAX_PACK_BYTES
  (out/"qa-only-export-seal.json").write_text(json.dumps({name:sha(dist/name) for name in ("index.html","index.js","index.wasm","index.pck")},indent=2)+"\n")
  browser(dist,out,x.chromium)
 finally:verify_source()
if __name__=="__main__":main()
