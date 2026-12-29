#!/usr/bin/env python3
"""Actual tiny Godot layer API check, optionally exact official Web engine raster.
Separate fixture only; never a game or visual-quality witness.
"""
import argparse,base64,functools,hashlib,http.server,json,os,shutil,subprocess,tempfile,threading
from io import BytesIO
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
GDSCRIPT=r'''
extends Node3D
const DustQA=preload("res://dust_control.gd")
var checks:=0
var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func mat(color:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=color
	return m
func stats(im:Image)->Dictionary:
	var red:=0
	var green:=0
	for y in im.get_height():
		for x in im.get_width():
			var c:=im.get_pixel(x,y)
			if c.r>.75 and c.g<.15 and c.b<.15:red+=1
			if c.g>.75 and c.r<.15 and c.b<.15:green+=1
	return {"red":red,"green":green}
func _ready()->void:
	var root_view:=get_viewport()
	var game:=Camera3D.new();add_child(game);game.position=Vector3(0,0,3);game.make_current()
	var f:=SubViewport.new();f.size=Vector2i(96,96);add_child(f);f.world_3d=root_view.find_world_3d();f.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var full:=Camera3D.new();f.add_child(full);full.global_transform=game.global_transform;full.make_current()
	var dust:=CPUParticles3D.new();dust.emitting=false;dust.amount=7;dust.seed=783;dust.use_fixed_seed=false;dust.fixed_fps=0;dust.speed_scale=1.;dust.fract_delta=true
	dust.lifetime=5.;dust.gravity=Vector3.ZERO;dust.initial_velocity_min=0.;dust.initial_velocity_max=0.;dust.explosiveness=1.;dust.local_coords=true
	var quad:=QuadMesh.new();quad.size=Vector2(.6,.6);quad.material=mat(Color.RED);dust.mesh=quad;add_child(dust);dust.position=Vector3(.55,0,0)
	var other:=MeshInstance3D.new();var other_quad:=QuadMesh.new();other_quad.size=Vector2(.6,.6);other_quad.material=mat(Color.GREEN);other.mesh=other_quad;add_child(other);other.position=Vector3(-.55,0,0)
	var q:=DustQA.new()
	var original:=game.global_transform
	var full_pose:=full.global_transform
	other.layers=DustQA.DUST_LAYER
	check(not q.begin(self,dust,root_view,f,game,full) and dust.layers==1,"actual existing dedicated layer collision rejected")
	other.layers=1
	check(q.begin(self,dust,root_view,f,game,full),"actual additive isolation attached")
	check(dust.layers==DustQA.DUST_LAYER and other.layers==1,"only exact dust render layer remapped")
	check((game.cull_mask&dust.layers)!=0 and (full.cull_mask&dust.layers)!=0,"actual gameplay/full inspection still include dust")
	check((q.isolated_camera.cull_mask&dust.layers)==0 and (q.isolated_camera.cull_mask&other.layers)!=0,"extra actual camera excludes only dust layer")
	check(q.matches() and q.isolated_view.find_world_3d()==root_view.find_world_3d(),"actual world and camera pose exact")
	var w:=q.witness()
	check(not w.is_empty() and w.actual_seed==783 and not w.actual_use_fixed_seed and w.actual_fixed_fps==0 and w.actual_speed_scale==1. and w.actual_fractional_delta and w.actual_amount==7,"actual read-only emitter state/seed/timing witness")
	check(game.global_transform==original and full.global_transform==full_pose and not dust.emitting and dust.is_visible_in_tree(),"actual gameplay camera, emitter visibility and emission unchanged")
	dust.emitting=true
	check(q.sync() and dust.emitting,"actual ongoing emitter remains enabled")
	var result:Dictionary={}
	if OS.has_feature("web"):
		# Actual engine draws the same shared world through all three cameras.
		# Tiny distinct red dust/green non-dust quads isolate culling only.
		for i in 12:
			await get_tree().process_frame
			if not q.sync():break
			await RenderingServer.frame_post_draw
		var root_im:=root_view.get_texture().get_image()
		var full_im:=f.get_texture().get_image()
		var isolated_im:=q.isolated_view.get_texture().get_image()
		var a:=stats(root_im);var b:=stats(full_im);var c:=stats(isolated_im)
		check(a.red>0 and a.green>0,"actual root rendered dust and unrelated green object")
		check(b.red>0 and b.green>0,"actual full inspection rendered dust and unrelated green object")
		check(c.red==0 and c.green==b.green and c.green>0,"actual additive viewport removed only dust raster")
		result={"game":a,"full":b,"isolated":c,"actual_witness":q.witness(),
			"game_png":Marshalls.raw_to_base64(root_im.save_png_to_buffer()),
			"full_png":Marshalls.raw_to_base64(full_im.save_png_to_buffer()),
			"isolated_png":Marshalls.raw_to_base64(isolated_im.save_png_to_buffer())}
	other.layers=DustQA.DUST_LAYER
	check(not q.sync(),"actual new conflicting layer detected")
	other.layers=1
	q.finish()
	check(dust.layers==1 and dust.emitting and dust.seed==783 and other.layers==1 and game.global_transform==original and full.global_transform==full_pose,"actual detach restores only own dust layer")
	print("ADDITIVE DUST ISOLATION FIXTURE ",checks-bad,"/",checks," failures=",bad)
	if OS.has_feature("web"):
		result["checks"]=checks;result["failures"]=bad;result["engine"]=str(Engine.get_version_info().hash);result["renderer"]=RenderingServer.get_current_rendering_method()
		JavaScriptBridge.eval("window.__dustIsolationQA="+JSON.stringify(result))
	else:get_tree().quit(int(bad>0))
'''
PROJECT='''config_version=5
[application]
config/name="Tiny actual additive dust isolation QA"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=320
window/size/viewport_height=180
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0,0,0,1)
'''
SCENE='''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://main.gd" id="1"]
[node name="DustIsolationFixture" type="Node3D"]
script = ExtResource("1")
'''
PRESET='''[preset.0]
name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="../dist/index.html"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2
[preset.0.options]
custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=true
'''
HTML='''<!doctype html><meta charset="utf-8"><title>Tiny dust isolation fixture</title>
<button id="play">Start</button><canvas id="canvas" width="320" height="180"></canvas><script src="index.js"></script>
<script>
const engine=new Engine({args:[],canvasResizePolicy:0,emscriptenPoolSize:8,ensureCrossOriginIsolationHeaders:false,executable:"index",experimentalVK:false,focusCanvas:true,gdextensionLibs:[],godotPoolSize:4});
document.getElementById("play").onclick=async()=>{try{await engine.startGame({canvas:document.getElementById("canvas")})}catch(e){window.__dustError=String(e)}};
</script>'''

def run(args,root):
    project=root/"project";project.mkdir()
    for name,content in (("project.godot",PROJECT),("main.gd",GDSCRIPT),("main.tscn",SCENE),("export_presets.cfg",PRESET)):(project/name).write_text(content)
    shutil.copyfile(ROOT/"scripts/web_temporal_dust_control_qa.gd",project/"dust_control.gd")
    env=dict(os.environ)
    for k in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_RUNTIME_DIR","XDG_CACHE_HOME"):
        d=root/k;d.mkdir(mode=0o700);env[k]=str(d)
    def godot(*cmd):
        r=subprocess.run([args.godot,"--path",str(project),*cmd],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=60)
        print(r.stdout,end="")
        assert r.returncode==0 and "SCRIPT ERROR:" not in r.stdout and "Parse Error" not in r.stdout,r
        return r.stdout
    godot("--headless","--editor","--import","--quit")
    assert "ADDITIVE DUST ISOLATION FIXTURE 11/11 failures=0" in godot("--headless")
    if args.engine_dir is None:return
    dist=root/"dist";dist.mkdir()
    exact={"index.wasm":"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0",
           "index.js":"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16"}
    for n in ("index.js","index.wasm","index.audio.position.worklet.js","index.audio.worklet.js"):
        shutil.copyfile(args.engine_dir/n,dist/n)
        if n in exact:assert hashlib.sha256((dist/n).read_bytes()).hexdigest()==exact[n],n
    (dist/"index.html").write_text(HTML)
    godot("--headless","--export-pack","Web",str(dist/"index.pck"))
    from playwright.sync_api import sync_playwright
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(args.browser),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            page=browser.new_page(viewport={"width":400,"height":260},device_scale_factor=1)
            logs=[];errors=[]
            page.on("console",lambda m:logs.append(m.type+": "+m.text));page.on("pageerror",lambda e:errors.append(str(e)))
            page.goto(f"http://127.0.0.1:{server.server_port}/index.html",wait_until="domcontentloaded",timeout=20000)
            page.locator("#play").click(timeout=5000)
            page.wait_for_function("()=>window.__dustIsolationQA!==undefined || window.__dustError!==undefined",timeout=30000)
            assert not page.evaluate("window.__dustError"),page.evaluate("window.__dustError")
            result=page.evaluate("window.__dustIsolationQA")
            result["console"]=logs;result["errors"]=errors;result["browser_version"]=browser.version
            result["actual_browser_device"]=page.evaluate("""()=>{let gl=document.querySelector('#canvas').getContext('webgl2');if(!gl)return null;let ext=gl.getExtension('WEBGL_debug_renderer_info');return {webgl2:gl instanceof WebGL2RenderingContext,version:gl.getParameter(gl.VERSION),renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER)}}""")
            result["actual_engine_file_sha256"]=exact
            assert result["browser_version"]=="151.0.7922.34" and result["actual_browser_device"]["webgl2"] is True
            assert "swiftshader" in result["actual_browser_device"]["renderer"].lower()
            print(json.dumps({k:v for k,v in result.items() if not k.endswith("_png")},indent=2))
            assert result["checks"]==14 and result["failures"]==0 and not errors
            assert result["engine"]=="6b1d9928daae3867beddb1110a99468b4b09cf34" and result["renderer"]=="gl_compatibility"
            assert any("WebGL 2.0" in line and "Compatibility" in line for line in logs)
            args.out.mkdir(parents=True,exist_ok=False)
            for view in ("game","full","isolated"):
                b=base64.b64decode(result.pop(view+"_png"),validate=True)
                with Image.open(BytesIO(b)) as im:
                    im.load();rgb=im.convert("RGB")
                    red=sum(r>191 and g<39 and z<39 for r,g,z in rgb.getdata())
                    green=sum(g>191 and r<39 and z<39 for r,g,z in rgb.getdata())
                    assert {"red":red,"green":green}==result[view]
                (args.out/(view+".png")).write_bytes(b)
            with Image.open(args.out/"full.png") as original, Image.open(args.out/"isolated.png") as extra:
                full=list(original.convert("RGB").getdata());isolated=list(extra.convert("RGB").getdata())
                differences=[a for a,b in zip(full,isolated) if a!=b]
                assert len(full)==len(isolated)==96*96 and len(differences)==result["full"]["red"]
                assert all(r>191 and g<39 and b<39 for r,g,b in differences),"actual extra view changed non-dust pixels"
                result["actual_full_extra_differing_pixels"]=len(differences)
                result["all_full_extra_differences_exactly_red_dust"]=True
            (args.out/"result.json").write_text(json.dumps(result,indent=2)+"\n")
            browser.close()
    finally:server.shutdown()

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",default="godot")
    parser.add_argument("--engine-dir",type=Path)
    parser.add_argument("--browser",type=Path)
    parser.add_argument("--out",type=Path)
    args=parser.parse_args()
    if args.engine_dir is not None and (args.browser is None or args.out is None):parser.error("explicit exact Web engine/browser/output required")
    with tempfile.TemporaryDirectory(prefix="tc-dust-isolation-fixture-") as folder:run(args,Path(folder))
if __name__=="__main__":main()
