#!/usr/bin/env python3
"""Actual tiny same-world projected-shadow raster isolation; not game QA."""
import argparse,base64,functools,hashlib,http.server,json,os,shutil,subprocess,tempfile,threading
from io import BytesIO
from pathlib import Path
from PIL import Image,ImageChops
from diagnose_web_shadow_contribution import contribution,support_mask
ROOT=Path(__file__).resolve().parents[1]
GDSCRIPT=r'''
extends Node3D
const ShadowQA=preload("res://shadow_contribution.gd")
const Projector=preload("res://scripts/web_stable_ground_shadows.gd")
var checks:=0
var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func material(color:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=color;return m
func make_view(label:String,game:Camera3D,mask:int)->Dictionary:
	var v:=SubViewport.new();v.name=label;v.size=Vector2i(96,96);add_child(v);v.world_3d=get_viewport().find_world_3d();v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var c:=Camera3D.new();v.add_child(c);c.global_transform=game.global_transform;c.fov=game.fov;c.near=game.near;c.far=game.far;c.cull_mask=mask;c.make_current()
	return {"view":v,"camera":c}
func read_image(v:Viewport)->PackedByteArray:
	var im:=v.get_texture().get_image()
	return im.save_png_to_buffer()
func _ready()->void:
	var main:=get_viewport()
	var game:=Camera3D.new();add_child(game);game.position=Vector3(2.4,2.1,3.8);game.look_at(Vector3(0,.15,0));game.fov=55;game.make_current()
	var f:=make_view("Full",game,game.cull_mask);var d:=make_view("DustFree",game,game.cull_mask&~(1<<19))
	var ground:=StaticBody3D.new();ground.collision_layer=1;ground.collision_mask=0;add_child(ground)
	var gs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(10,.2,10);gs.shape=box;gs.position.y=-.1;ground.add_child(gs)
	var gm:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=box.size;gm.mesh=mesh;gm.position.y=-.1;gm.material_override=material(Color(.7,.65,.45));ground.add_child(gm)
	var caster:=RigidBody3D.new();caster.name="ActualTire";caster.freeze=true;caster.collision_layer=4;caster.collision_mask=1;caster.position=Vector3(0,.45,0);add_child(caster)
	var cs:=CollisionShape3D.new();var cyl:=CylinderShape3D.new();cyl.radius=.35;cyl.height=.8;cs.shape=cyl;caster.add_child(cs)
	var vis:=MeshInstance3D.new();var cm:=CylinderMesh.new();cm.top_radius=.35;cm.bottom_radius=.35;cm.height=.8;vis.mesh=cm;vis.material_override=material(Color(.12,.12,.12));caster.add_child(vis)
	var red:=MeshInstance3D.new();var red_m:=BoxMesh.new();red_m.size=Vector3(.32,.45,.32);red.mesh=red_m;red.position=Vector3(-.85,.225,.3);red.material_override=material(Color.RED);red.layers=1<<19;add_child(red)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-55,35,0);add_child(sun)
	Projector.install(sun)
	var actual:Node3D=sun.get_node_or_null("WebStableGroundShadows")
	check(actual!=null and actual.slots.size()==14,"actual existing projector creates exact fourteen source slots")
	if actual==null:get_tree().quit(1);return
	for i in 40:await get_tree().physics_frame
	check(actual.active.has(caster.get_instance_id()) and actual.snapshot().hero_visible,"actual existing physics-ray shadow on unchanged stationary body")
	var old_body:=caster.global_transform
	var old_game:=game.global_transform
	var old_full:Transform3D=f.camera.global_transform
	var prior_game:=PackedByteArray();var prior_full:=PackedByteArray();var prior_dust:=PackedByteArray()
	if OS.has_feature("web"):
		for i in 6:await RenderingServer.frame_post_draw
		prior_game=read_image(main);prior_full=read_image(f.view);prior_dust=read_image(d.view)
	var q:=ShadowQA.new()
	red.layers=ShadowQA.SHADOW_LAYER
	check(not q.begin(self,actual,main,f.view,d.view,game,f.camera,d.camera) and actual.slots[0].visual.layers==1,"actual existing dedicated layer conflict fails without slot remap")
	red.layers=1<<19
	check(q.begin(self,actual,main,f.view,d.view,game,f.camera,d.camera),"actual additive same-world no-shadow viewport attached")
	check(q.matches() and q.without_view.find_world_3d()==main.find_world_3d(),"actual same world pose frame camera mask")
	check(actual.slots.all(func(slot:Dictionary):return slot.visual.layers==ShadowQA.SHADOW_LAYER),"only actual fourteen projector visuals remapped")
	check(red.layers==1<<19 and gm.layers==1 and vis.layers==1 and (q.without_camera.cull_mask&red.layers)==0,"other scene layers and dust exclusion retained")
	check(game.global_transform==old_game and f.camera.global_transform==old_full and caster.global_transform==old_body,"actual game camera and body unchanged")
	var w:=q.witness()
	check(not w.is_empty() and w.slots.size()==14 and w.other_layer_users==0,"actual existing geometry/layer witness")
	var report:Dictionary={}
	if OS.has_feature("web"):
		for i in 6:
			await get_tree().process_frame
			if not q.sync():break
			await RenderingServer.frame_post_draw
		var game_png:=read_image(main);var full_png:=read_image(f.view);var dust_png:=read_image(d.view);var without_png:=read_image(q.without_view)
		check(prior_game==game_png and prior_full==full_png and prior_dust==dust_png,"actual prior and remapped game/full/dust-free PNGs exactly unchanged")
		check(dust_png!=without_png,"actual extra no-shadow camera changes genuine raster")
		report={"prior_game_png":Marshalls.raw_to_base64(prior_game),"prior_full_png":Marshalls.raw_to_base64(prior_full),"prior_dust_png":Marshalls.raw_to_base64(prior_dust),"game_png":Marshalls.raw_to_base64(game_png),"full_png":Marshalls.raw_to_base64(full_png),"dust_png":Marshalls.raw_to_base64(dust_png),"without_png":Marshalls.raw_to_base64(without_png),"shadow_contribution":q.witness()}
	red.layers=ShadowQA.SHADOW_LAYER
	check(not q.sync(),"actual later unrelated layer conflict detected")
	red.layers=1<<19
	var slot:MeshInstance3D=actual.slots[0].visual;slot.layers=1
	check(not q.sync(),"actual unexpected shadow slot remap detected")
	slot.layers=ShadowQA.SHADOW_LAYER
	check(q.sync(),"actual owned original diagnostic identity restored")
	q.finish()
	check(actual.slots.all(func(s:Dictionary):return s.visual.layers==1) and red.layers==1<<19 and caster.global_transform==old_body and game.global_transform==old_game,"actual finish restores only owned slot layers")
	print("SHADOW CONTRIBUTION TINY ",checks-bad,"/",checks," failures=",bad)
	if OS.has_feature("web"):
		report["checks"]=checks;report["failures"]=bad;report["engine"]=str(Engine.get_version_info().hash);report["renderer"]=RenderingServer.get_current_rendering_method()
		JavaScriptBridge.eval("window.__shadowContributionQA="+JSON.stringify(report))
	else:get_tree().quit(int(bad>0))
'''
PROJECT='''config_version=5
[application]
config/name="Tiny actual additive shadow contribution QA"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=96
window/size/viewport_height=96
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0,0,0,1)
'''
SCENE='''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://main.gd" id="1"]
[node name="ShadowContributionFixture" type="Node3D"]
script = ExtResource("1")
'''
# Reuse exact already reviewed tiny stage shell/preset, without alterations to
# actual engine binaries or the main project's renderer/export settings.
from test_web_dust_layer_isolation import PRESET
HTML='''<!doctype html><meta charset="utf-8"><title>Tiny shadow contribution fixture</title>
<button id="play">Start</button><canvas id="canvas" width="96" height="96"></canvas><script src="index.js"></script>
<script>
const engine=new Engine({args:[],canvasResizePolicy:0,emscriptenPoolSize:8,ensureCrossOriginIsolationHeaders:false,executable:"index",experimentalVK:false,focusCanvas:true,gdextensionLibs:[],godotPoolSize:4});
document.getElementById("play").onclick=async()=>{try{await engine.startGame({canvas:document.getElementById("canvas")})}catch(e){window.__shadowError=String(e)}};
</script>'''

def run(args,root):
    project=root/"project";project.mkdir()
    for name,content in (("project.godot",PROJECT),("main.gd",GDSCRIPT),("main.tscn",SCENE),("export_presets.cfg",PRESET)):(project/name).write_text(content)
    shutil.copyfile(ROOT/"scripts/web_temporal_shadow_contribution_qa.gd",project/"shadow_contribution.gd")
    for n in ("scripts/web_stable_ground_shadows.gd","shaders/web_projected_ground_shadow.gdshader"):
        (project/n).parent.mkdir(exist_ok=True)
        shutil.copyfile(ROOT/n,project/n)
    env=dict(os.environ)
    for k in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_RUNTIME_DIR","XDG_CACHE_HOME"):
        d=root/k;d.mkdir(mode=0o700);env[k]=str(d)
    def godot(*cmd):
        r=subprocess.run([args.godot,"--path",str(project),*cmd],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=30)
        print(r.stdout,end="")
        assert r.returncode==0 and "ERROR:" not in r.stdout and "Parse Error" not in r.stdout,r
        return r.stdout
    godot("--headless","--editor","--import","--quit")
    assert "SHADOW CONTRIBUTION TINY 13/13 failures=0" in godot("--headless","--","--web-stable-shadows")
    if args.engine_dir is None:return
    dist=root/"dist";dist.mkdir()
    exact={"index.wasm":"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0","index.js":"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16"}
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
            page=browser.new_page(viewport={"width":300,"height":220},device_scale_factor=1)
            logs=[];errors=[]
            page.on("console",lambda m:logs.append(m.type+": "+m.text));page.on("pageerror",lambda e:errors.append(str(e)))
            page.goto(f"http://127.0.0.1:{server.server_port}/index.html",wait_until="domcontentloaded",timeout=20000)
            page.locator("#play").click(timeout=5000)
            page.wait_for_function("()=>window.__shadowContributionQA!==undefined || window.__shadowError!==undefined",timeout=30000)
            assert not page.evaluate("window.__shadowError"),page.evaluate("window.__shadowError")
            result=page.evaluate("window.__shadowContributionQA")
            result["console"]=logs;result["errors"]=errors;result["browser_version"]=browser.version
            result["actual_browser_device"]=page.evaluate("""()=>{let gl=document.querySelector('#canvas').getContext('webgl2');if(!gl)return null;let ext=gl.getExtension('WEBGL_debug_renderer_info');return {webgl2:gl instanceof WebGL2RenderingContext,version:gl.getParameter(gl.VERSION),renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER)}}""")
            result["actual_engine_file_sha256"]=exact
            args.out.mkdir(parents=True,exist_ok=False)
            images={}
            for n in ("prior_game","prior_full","prior_dust","game","full","dust","without"):
                b=base64.b64decode(result.pop(n+"_png"),validate=True)
                with Image.open(BytesIO(b)) as im:im.load();images[n]=im.convert("RGB")
                (args.out/(n+".png")).write_bytes(b)
            result["raw_png_sha256"]={n:hashlib.sha256((args.out/(n+".png")).read_bytes()).hexdigest() for n in images}
            result["actual_contribution"]=contribution(images["dust"],images["without"],support_mask(result,images["dust"].size))
            (args.out/"result.json").write_text(json.dumps(result,indent=2)+"\n")
            assert result["checks"]==15 and result["failures"]==0 and not errors and not any("SCRIPT ERROR" in line or "Parse Error" in line for line in logs)
            assert result["engine"]=="6b1d9928daae3867beddb1110a99468b4b09cf34" and result["renderer"]=="gl_compatibility"
            assert result["browser_version"]=="151.0.7922.34" and result["actual_browser_device"]["webgl2"] is True and "swiftshader" in result["actual_browser_device"]["renderer"].lower()
            assert any("WebGL 2.0" in line and "Compatibility" in line for line in logs)
            assert all(result["raw_png_sha256"][n]==result["raw_png_sha256"]["prior_"+n] for n in ("game","full","dust"))
            assert result["actual_contribution"]["changed_pixels"]>0 and result["actual_contribution"]["changed_outside_projected_source_guard"]==0
            browser.close()
    finally:server.shutdown()

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",default="godot")
    parser.add_argument("--engine-dir",type=Path);parser.add_argument("--browser",type=Path);parser.add_argument("--out",type=Path)
    args=parser.parse_args()
    if args.engine_dir is not None and (args.browser is None or args.out is None):parser.error("explicit actual engine/browser/output required")
    with tempfile.TemporaryDirectory(prefix="tc-shadow-contribution-") as folder:run(args,Path(folder))
if __name__=="__main__":main()
