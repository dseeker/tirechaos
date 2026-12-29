#!/usr/bin/env python3
"""Actual independent tiny projected shadow source raster 3-arm; not game QA."""
import argparse,base64,functools,hashlib,http.server,json,os,shutil,subprocess,tempfile,threading
from io import BytesIO
from pathlib import Path
from PIL import Image,ImageChops
from web_current_projected_shadow_tiny_raster import contribution,support_mask
ROOT=Path(__file__).resolve().parents[1]
GDSCRIPT=r'''
extends Node3D
const ShadowQA=preload("res://shadow_contribution.gd")
const Projector=preload("res://scripts/web_stable_ground_shadows.gd")
const SPINS:=[0,15,30,45,60,75,90]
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
func vec3(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Dictionary:return {"origin":vec3(t.origin),"basis":[vec3(t.basis.x),vec3(t.basis.y),vec3(t.basis.z)]}
func _ready()->void:
	var main:=get_viewport()
	var game:=Camera3D.new();add_child(game);game.position=Vector3(2.4,2.1,3.8);game.look_at(Vector3(0,.15,0));game.fov=55;game.make_current()
	var f:=make_view("Full",game,game.cull_mask);var d:=make_view("DustFree",game,game.cull_mask&~(1<<19))
	var ground:=StaticBody3D.new();ground.collision_layer=1;ground.collision_mask=0;add_child(ground)
	var gs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(10,.2,10);gs.shape=box;gs.position.y=-.1;ground.add_child(gs)
	var gm:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=box.size;gm.mesh=mesh;gm.position.y=-.1;gm.material_override=material(Color(.7,.65,.45));ground.add_child(gm)
	var caster:=RigidBody3D.new();caster.name="ActualTire";caster.freeze=true;caster.collision_layer=4;caster.collision_mask=1;caster.position=Vector3(0,.45,0);caster.rotation_degrees=Vector3(90,0,0);add_child(caster)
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
		# Independent tiny geometry fixture only: rotate its stationary
		# primitive around its own actual symmetry axis at predeclared
		# angles. This is not a game route or synthetic gameplay evidence.
		var samples:Array=[]
		for degrees:int in SPINS:
			caster.global_transform=Transform3D(old_body.basis*Basis(Vector3.UP,deg_to_rad(float(degrees))),old_body.origin)
			for i in 12:await get_tree().physics_frame
			var ok:=q.sync()
			await RenderingServer.frame_post_draw
			var frame:=Engine.get_process_frames();var physics:=Engine.get_physics_frames()
			var sw:=q.witness()
			check(ok and not sw.is_empty() and q.matches(),"actual same-world/camera/layer witness at predeclared spin "+str(degrees))
			var active_slot:Dictionary=actual.slots[actual.active[caster.get_instance_id()]]
			var bounds:AABB=active_slot.visual.get_aabb()
			var body_bounds:AABB=actual._body_aabb(caster)
			var with_png:=read_image(d.view);var no_png:=read_image(q.without_view)
			check(active_slot.visual.visible and bounds.size.x>0.0 and bounds.size.z>0.0 and not with_png.is_empty() and not no_png.is_empty() and frame==Engine.get_process_frames() and physics==Engine.get_physics_frames(),"actual ray geometry and simultaneous pixels at spin "+str(degrees))
			samples.append({"spin_degrees":degrees,"actual_process_frame":frame,"actual_physics_frame":physics,"body":pose(caster.global_transform),"camera":pose(d.camera.global_transform),"projector_oriented":actual.oriented_shape_bounds,"body_bounds":{"position":vec3(body_bounds.position),"size":vec3(body_bounds.size)},"actual_shadow_bounds":{"position":vec3(bounds.position),"size":vec3(bounds.size)},"shadow_contribution":sw,"with_png":Marshalls.raw_to_base64(with_png),"without_png":Marshalls.raw_to_base64(no_png)})
		report["actual_spin_samples"]=samples
		# Restore the independent toy to its actual original stationary
		# pose before checking exact owned render-layer detach behavior.
		caster.global_transform=old_body
		for i in 12:await get_tree().physics_frame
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
		var version:=Engine.get_version_info()
		report["actual_engine_identity"]={"major":int(version.major),"minor":int(version.minor),"patch":int(version.patch),"status":str(version.status),"build":str(version.build),"hash":str(version.hash)}
		report["actual_projector_oriented"]=actual.oriented_shape_bounds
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
HTML='''<!doctype html><meta charset="utf-8"><title>Tiny shadow contribution fixture</title>
<button id="play">Start</button><canvas id="canvas" width="96" height="96"></canvas><script src="index.js"></script>
<script>
const engine=new Engine({args:[],canvasResizePolicy:0,emscriptenPoolSize:8,ensureCrossOriginIsolationHeaders:false,executable:"index",experimentalVK:false,focusCanvas:true,gdextensionLibs:[],godotPoolSize:4});
document.getElementById("play").onclick=async()=>{try{await engine.startGame({canvas:document.getElementById("canvas")})}catch(e){window.__shadowError=String(e)}};
</script>'''

ARMS={"stock":[],"positive":["--web-stable-shape-bounds"],"negative":["--web-stable-shape-bounds","--no-web-stable-shape-bounds"]}
SPINS=[0,15,30,45,60,75,90]
ENGINE_IDENTITY={"major":4,"minor":8,"patch":0,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34"}
ENGINE_FILES={"index.wasm":"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0","index.js":"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16"}
BROWSER_VERSION="151.0.7922.34"
def write_png(raw,dest):
    b=base64.b64decode(raw,validate=True)
    assert 0<len(b)<=2_000_000
    with Image.open(BytesIO(b)) as im:
        im.load();assert im.size==(96,96)
        rgb=im.convert("RGB")
    dest.write_bytes(b)
    return rgb,hashlib.sha256(b).hexdigest()

def validate_result(result,arm,dest):
    # All actual pixels independently fully decoded. Within an arm the
    # original views must be byte-identical across the additive remap.
    dest.mkdir(exist_ok=False,parents=True)
    assert result["checks"]==29 and result["failures"]==0 and not result["errors"]
    assert result["engine"]==ENGINE_IDENTITY["hash"] and result["actual_engine_identity"]==ENGINE_IDENTITY and result["renderer"]=="gl_compatibility"
    assert result["actual_projector_oriented"] is (arm=="positive")
    assert result["browser_version"]==BROWSER_VERSION and result["actual_browser_device"]["webgl2"] is True and "swiftshader" in result["actual_browser_device"]["renderer"].lower()
    assert any("WebGL 2.0" in x and "Compatibility" in x for x in result["console"])
    images={};hashes={}
    for n in ("prior_game","prior_full","prior_dust","game","full","dust","without"):
        images[n],hashes[n]=write_png(result.pop(n+"_png"),dest/(n+".png"))
    assert all(hashes[n]==hashes["prior_"+n] for n in ("game","full","dust"))
    result["raw_png_sha256"]=hashes
    base=contribution(images["dust"],images["without"],support_mask(result,images["dust"].size))
    assert base["changed_pixels"]>0 and base["changed_outside_projected_source_guard"]==0
    result["actual_static_contribution"]=base
    samples=result["actual_spin_samples"]
    assert [r["spin_degrees"] for r in samples]==SPINS
    for row in samples:
        assert row["projector_oriented"] is (arm=="positive")
        assert row["shadow_contribution"]["same_pose"] and row["shadow_contribution"]["same_world"] and row["shadow_contribution"]["without_excludes_only_shadow_slots"] and row["shadow_contribution"]["other_layer_users"]==0
        angle=row["spin_degrees"]
        with_shadow,wh=write_png(row.pop("with_png"),dest/f"spin-{angle:02d}-with.png")
        without,nh=write_png(row.pop("without_png"),dest/f"spin-{angle:02d}-without.png")
        delta=contribution(with_shadow,without,support_mask(row,with_shadow.size))
        row["with_sha256"]=wh;row["without_sha256"]=nh;row["actual_contribution"]=delta
        assert delta["changed_pixels"]>0 and delta["changed_outside_projected_source_guard"]==0
    (dest/"result.json").write_text(json.dumps(result,indent=2)+"\n")
    return result

def compare(arms):
    assert set(arms)==set(ARMS)
    base=arms["stock"];pos=arms["positive"];neg=arms["negative"]
    for n,r in arms.items():
        assert r["actual_engine_identity"]==base["actual_engine_identity"] and r["actual_browser_device"]==base["actual_browser_device"] and r["browser_version"]==base["browser_version"] and r["actual_engine_file_sha256"]==base["actual_engine_file_sha256"] and r["actual_exact_tiny_pck_sha256"]==base["actual_exact_tiny_pck_sha256"]
    assert neg["raw_png_sha256"]==base["raw_png_sha256"] and neg["actual_static_contribution"]==base["actual_static_contribution"]
    def area(row,key):
        x,y,z=row[key]["size"];assert x>0 and z>0;return x*z
    areas={}
    for n,r in arms.items():
        rows=r["actual_spin_samples"];areas[n]={}
        for key in ("body_bounds","actual_shadow_bounds"):
            values=[area(row,key) for row in rows]
            areas[n][key]={"values":values,"relative_range":(max(values)-min(values))/min(values)}
        for a,b in zip(base["actual_spin_samples"],rows):
            assert (a["spin_degrees"],a["body"],a["camera"])==(b["spin_degrees"],b["body"],b["camera"]),"actual exact prescribed source geometry/body/camera toy"
            assert a["without_sha256"]==b["without_sha256"],"actual background/material/geometry without shadows differs"
            if n=="negative":
                assert a["body_bounds"]==b["body_bounds"] and a["actual_shadow_bounds"]==b["actual_shadow_bounds"] and a["shadow_contribution"]==b["shadow_contribution"] and a["with_sha256"]==b["with_sha256"] and a["actual_contribution"]==b["actual_contribution"],"actual explicit-negative raw pixels/geometry/contribution must be exactly stock"
    for key in ("body_bounds","actual_shadow_bounds"):
        assert areas["stock"][key]["relative_range"]>.05 and areas["positive"][key]["relative_range"]<.001,"actual rotation invariant primitive/projected support"
    assert any(a["with_sha256"]!=b["with_sha256"] and a["actual_contribution"]["signed_rgb_delta_sha256"]!=b["actual_contribution"]["signed_rgb_delta_sha256"] for a,b in zip(base["actual_spin_samples"],pos["actual_spin_samples"])),"actual option unexercised in visible projected shadow raster"
    return {"actual_three_independent_tiny_web_arms":True,"actual_negative_pixels_geometry_contribution_exact":True,"actual_no_shadow_background_all_arms_exact":True,"actual_geometry_support":areas,"actual_projected_shadow_contribution_exercised":True,"strict_gameplay_temporal_gate_not_substituted":True,"temporal_quality_accepted":False,"hardware_performance_accepted":False,"production_promotion":False}

def run(args,root):
    project=root/"project";project.mkdir()
    for name,content in (("project.godot",PROJECT),("main.gd",GDSCRIPT),("main.tscn",SCENE),("export_presets.cfg",PRESET)):(project/name).write_text(content)
    shutil.copyfile(ROOT/"scripts/web_temporal_shadow_contribution_qa.gd",project/"shadow_contribution.gd")
    exact_source={"scripts/web_stable_ground_shadows.gd":"c8b75252f65f79ad940243458ba6d763fa940df6","shaders/web_projected_ground_shadow.gdshader":"679d9a474c4a2620726146bc5669f91209e1a5f5","scripts/web_temporal_shadow_contribution_qa.gd":"a43af6dbcbf11c6a735a38f7de409ddfff8b9ac9"}
    for n,sha in exact_source.items():
        b=(ROOT/n).read_bytes();assert hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()==sha
        if n.startswith("shaders/") or n.endswith("web_stable_ground_shadows.gd"):
            (project/n).parent.mkdir(exist_ok=True);shutil.copyfile(ROOT/n,project/n)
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
    for n in ("index.js","index.wasm","index.audio.position.worklet.js","index.audio.worklet.js"):
        shutil.copyfile(args.engine_dir/n,dist/n)
        if n in ENGINE_FILES:assert hashlib.sha256((dist/n).read_bytes()).hexdigest()==ENGINE_FILES[n],n
    godot("--headless","--export-pack","Web",str(dist/"index.pck"))
    pck=hashlib.sha256((dist/"index.pck").read_bytes()).hexdigest()
    for n,flags in ARMS.items():
        shell=HTML.replace("args:[]","args:"+json.dumps(["--",*flags]))
        assert shell!=HTML
        (dist/(n+".html")).write_text(shell)
    from playwright.sync_api import sync_playwright
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    args.out.mkdir(exist_ok=False,parents=True)
    results={}
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(args.browser),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for name in ARMS:
                context=browser.new_context(viewport={"width":300,"height":220},device_scale_factor=1);page=context.new_page()
                logs=[];errors=[]
                page.on("console",lambda m:logs.append(m.type+": "+m.text));page.on("pageerror",lambda e:errors.append(str(e)))
                try:
                    url=f"http://127.0.0.1:{server.server_port}/{name}.html"
                    response=page.goto(url,wait_until="domcontentloaded",timeout=20000)
                    assert response.status==200 and response.url==url and response.body()==(dist/(name+".html")).read_bytes()
                    page.locator("#play").click(timeout=5000)
                    page.wait_for_function("()=>window.__shadowContributionQA!==undefined || window.__shadowError!==undefined",timeout=30000)
                    assert not page.evaluate("window.__shadowError"),page.evaluate("window.__shadowError")
                    result=page.evaluate("window.__shadowContributionQA")
                    result["console"]=logs;result["errors"]=errors;result["browser_version"]=browser.version
                    result["actual_browser_device"]=page.evaluate("""()=>{let gl=document.querySelector('#canvas').getContext('webgl2');if(!gl)return null;let ext=gl.getExtension('WEBGL_debug_renderer_info');return {webgl2:gl instanceof WebGL2RenderingContext,version:gl.getParameter(gl.VERSION),renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER)}}""")
                    result["actual_engine_file_sha256"]=ENGINE_FILES;result["actual_exact_tiny_pck_sha256"]=pck
                    # Preserve unaltered actual raw evidence even on any
                    # independent validator failure.
                    (args.out/(name+"-raw.json")).write_text(json.dumps(result,indent=2)+"\n")
                    results[name]=validate_result(result,name,args.out/name)
                finally:
                    (args.out/(name+"-console.json")).write_text(json.dumps({"logs":logs,"errors":errors},indent=2)+"\n")
                    context.close()
            browser.close()
        (args.out/"summary.json").write_text(json.dumps(compare(results),indent=2)+"\n")
    finally:server.shutdown()

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",default="godot")
    parser.add_argument("--engine-dir",type=Path);parser.add_argument("--browser",type=Path);parser.add_argument("--out",type=Path)
    args=parser.parse_args()
    if args.engine_dir is not None and (args.browser is None or args.out is None):parser.error("explicit actual engine/browser/output required")
    with tempfile.TemporaryDirectory(prefix="tc-current-shadow-raster-") as folder:run(args,Path(folder))
if __name__=="__main__":main()
