#!/usr/bin/env python3
"""Tiny source policy and actual official WebGL2 renderbuffer/FBO/raster witness.
No game scene, physical hardware performance, or shadow/flicker acceptance.
"""
import argparse,base64,functools,hashlib,http.server,json,os,shutil,subprocess,tempfile,threading,time
from io import BytesIO
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
ENGINE_HASHES={"index.wasm":"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0",
               "index.js":"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16"}
GDSCRIPT=r'''
extends Node3D
const AA=preload("res://scripts/web_msaa_review.gd")
func _ready()->void:
	var web:=OS.has_feature("web")
	var spec:=ExperimentalFeatures.find(AA.FEATURE)
	assert(spec!=null and not spec.default_on)
	var saved_off:={"web_msaa_review":false}
	ExperimentalFeatures.begin_session(saved_off)
	var active:=ExperimentalFeatures.runtime_requested(AA.FEATURE)
	for tier in 3:
		assert(AA.choice(tier,true,false,Viewport.MSAA_4X)==Viewport.MSAA_DISABLED)
		assert(AA.choice(tier,true,true,Viewport.MSAA_4X)==(Viewport.MSAA_2X if tier==2 else Viewport.MSAA_DISABLED))
		assert(AA.choice(tier,false,true,Viewport.MSAA_4X)==Viewport.MSAA_4X)
	if not web:
		assert(not active)
		print("WEB MSAA POLICY FIXTURE 10/10")
		get_tree().quit();return
	var viewport:=SubViewport.new();viewport.size=Vector2i(128,128);add_child(viewport)
	viewport.world_3d=get_viewport().find_world_3d()
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale=.8
	viewport.msaa_3d=AA.choice(2,web,active,Viewport.MSAA_4X)
	viewport.use_taa=false;viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var cam:=Camera3D.new();viewport.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=2.;cam.position=Vector3(0,0,3);cam.make_current()
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color.WHITE;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	mesh.surface_add_vertex(Vector3(-.84,-.63,0))
	mesh.surface_add_vertex(Vector3(.79,-.56,0))
	mesh.surface_add_vertex(Vector3(.39,.87,0))
	mesh.surface_end()
	var tri:=MeshInstance3D.new();tri.mesh=mesh;add_child(tri)
	for i in 8:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var actual:=viewport.get_texture().get_image()
	var result:Dictionary={"engine":str(Engine.get_version_info().hash),"renderer":RenderingServer.get_current_rendering_method(),"active":active,
		"original_saved_off":saved_off["web_msaa_review"]==false,"scale":viewport.scaling_3d_scale,"requested_msaa":int(viewport.msaa_3d),
		"viewport":[viewport.size.x,viewport.size.y],"image_size":[actual.get_width(),actual.get_height()],
		"png":Marshalls.raw_to_base64(actual.save_png_to_buffer())}
	JavaScriptBridge.eval("window.__msaaTiny="+JSON.stringify(result))
'''
PROJECT='''config_version=5
[application]
config/name="Tiny actual Web MSAA review"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=256
window/size/viewport_height=256
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0,0,0,1)
'''
SCENE='''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://main.gd" id="1"]
[node name="MSAAFixture" type="Node3D"]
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
HTML='''<!doctype html><meta charset="utf-8"><title>Tiny Web MSAA</title><button id="play">Start</button><canvas id="canvas" width="256" height="256"></canvas><script src="index.js"></script><script>
const engine=new Engine({args:[],canvasResizePolicy:0,emscriptenPoolSize:8,ensureCrossOriginIsolationHeaders:false,executable:"index",experimentalVK:false,focusCanvas:true,gdextensionLibs:[],godotPoolSize:4});
document.getElementById("play").onclick=async()=>{try{await engine.startGame({canvas:document.getElementById("canvas")})}catch(e){window.__msaaTinyError=String(e)}};
</script>'''
# Observe original engine GL calls and actual bound buffer/FBO result.
# No GL state writes, getError consumption, fake capability or reallocation.
GL_WITNESS=r"""(()=>{
 const p=WebGL2RenderingContext.prototype, ids=new WeakMap(), allocations=new Map(), attach=new Map();
 let next=1;window.__glMSAAWitness={allocations:[],checks:[],errors:[]};
 const id=x=>{if(x==null)return null;if(!ids.has(x))ids.set(x,next++);return ids.get(x)};
 const fboId=(gl,target)=>id(gl.getParameter(target===gl.READ_FRAMEBUFFER?gl.READ_FRAMEBUFFER_BINDING:gl.DRAW_FRAMEBUFFER_BINDING));
 const store=p.renderbufferStorageMultisample, fb=p.framebufferRenderbuffer, check=p.checkFramebufferStatus;
 p.renderbufferStorageMultisample=function(target,samples,format,width,height){
   const result=store.apply(this,arguments);
   const item={id:id(this.getParameter(this.RENDERBUFFER_BINDING)),requested:samples,actual:this.getRenderbufferParameter(target,this.RENDERBUFFER_SAMPLES),
     format,width,height,max:this.getParameter(this.MAX_SAMPLES)};
   allocations.set(item.id,item);window.__glMSAAWitness.allocations.push(item);return result;
 };
 p.framebufferRenderbuffer=function(target,attachment,renderbufferTarget,renderbuffer){
   const result=fb.apply(this,arguments);let f=fboId(this,target);
   if(!attach.has(f))attach.set(f,new Map());attach.get(f).set(attachment,id(renderbuffer));return result;
 };
 p.checkFramebufferStatus=function(target){
   const result=check.apply(this,arguments),f=fboId(this,target),m=attach.get(f);
   if(m&&window.__glMSAAWitness.checks.length<128)window.__glMSAAWitness.checks.push({fbo:f,status:result,
     complete:result===this.FRAMEBUFFER_COMPLETE,attachments:[...m].map(([attachment,rb])=>({attachment,rb,allocation:allocations.get(rb)||null}))});
   return result;
 };
})()"""

def run(args,root):
    project=root/"project";project.mkdir();(project/"scripts").mkdir()
    for n,s in (("project.godot",PROJECT),("main.gd",GDSCRIPT),("main.tscn",SCENE),("export_presets.cfg",PRESET)):(project/n).write_text(s)
    for n in ("experimental_features.gd","web_msaa_review.gd"):shutil.copyfile(ROOT/"scripts"/n,project/"scripts"/n)
    env=dict(os.environ)
    for k in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_RUNTIME_DIR","XDG_CACHE_HOME"):
        d=root/k;d.mkdir(mode=0o700);env[k]=str(d)
    def godot(*cmd):
        r=subprocess.run([args.godot,"--path",str(project),*cmd],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=30)
        print(r.stdout,end="",flush=True);assert r.returncode==0 and "SCRIPT ERROR:" not in r.stdout and "Parse Error" not in r.stdout,r
        return r.stdout
    godot("--headless","--editor","--import","--quit")
    assert "WEB MSAA POLICY FIXTURE 10/10" in godot("--headless")
    if args.engine_dir is None:return
    dist=root/"dist";dist.mkdir()
    for n in ("index.js","index.wasm","index.audio.position.worklet.js","index.audio.worklet.js"):
        shutil.copyfile(args.engine_dir/n,dist/n)
        if n in ENGINE_HASHES:assert hashlib.sha256((dist/n).read_bytes()).hexdigest()==ENGINE_HASHES[n],n
    (dist/"index.html").write_text(HTML)
    godot("--headless","--export-pack","Web",str(dist/"index.pck"))
    from playwright.sync_api import sync_playwright
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist)))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    args.out.mkdir(parents=True,exist_ok=False)
    results={};images={}
    began=time.monotonic()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(args.browser),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for name,query in (("stock",""),("positive","?web-msaa2-review=1"),("negative","?web-msaa2-review=1&no-web-msaa2-review=1")):
                remaining=max(1,int((30-(time.monotonic()-began))*1000))
                context=browser.new_context(viewport={"width":300,"height":300},device_scale_factor=1)
                page=context.new_page();page.add_init_script(GL_WITNESS)
                logs=[];errors=[];page.on("console",lambda m:logs.append(m.type+": "+m.text));page.on("pageerror",lambda e:errors.append(str(e)))
                page.goto(f"http://127.0.0.1:{server.server_port}/index.html"+query,wait_until="domcontentloaded",timeout=min(remaining,10000))
                page.locator("#play").click(timeout=min(remaining,4000))
                remaining=max(1,int((30-(time.monotonic()-began))*1000))
                page.wait_for_function("()=>window.__msaaTiny!==undefined || window.__msaaTinyError!==undefined",timeout=remaining)
                assert not page.evaluate("window.__msaaTinyError")
                r=page.evaluate("window.__msaaTiny")
                r["gl"]=page.evaluate("window.__glMSAAWitness")
                r["device"]=page.evaluate("""()=>{let g=document.querySelector('#canvas').getContext('webgl2');let x=g.getExtension('WEBGL_debug_renderer_info');return {renderer:x?g.getParameter(x.UNMASKED_RENDERER_WEBGL):g.getParameter(g.RENDERER),version:g.getParameter(g.VERSION),max_samples:g.getParameter(g.MAX_SAMPLES),webgl2:g instanceof WebGL2RenderingContext}}""")
                r["browser_version"]=browser.version;r["console"]=logs;r["errors"]=errors
                png=base64.b64decode(r.pop("png"),validate=True)
                with Image.open(BytesIO(png)) as im:
                    im.load();assert list(im.size)==r["image_size"]==[128,128]
                    images[name]=im.convert("RGB")
                r["png_sha256"]=hashlib.sha256(png).hexdigest();(args.out/(name+".png")).write_bytes(png)
                results[name]=r;print(name,r["active"],r["requested_msaa"],r["png_sha256"],r["device"],flush=True)
                (args.out/"raw-results.json").write_text(json.dumps(results,indent=2)+"\n")
                context.close()
            browser.close()
        assert time.monotonic()-began<=30,"tiny actual browser matrix exceeded bounded30s"
        for name,r in results.items():
            assert r["engine"]=="6b1d9928daae3867beddb1110a99468b4b09cf34" and r["renderer"]=="gl_compatibility" and r["browser_version"]=="151.0.7922.34"
            assert r["device"]["webgl2"] and "swiftshader" in r["device"]["renderer"].lower() and r["original_saved_off"] is True and not r["errors"]
            assert abs(r["scale"]-.8)<1e-5 and r["active"] is (name=="positive") and r["requested_msaa"]==(1 if name=="positive" else 0)
        # Bind the actual scaled tiny viewport allocation to a complete FBO.
        # Driver fallback (including render-to-texture extension path not
        # observed here) is a RED witness, not property-only acceptance.
        def scaled_msaa(r):
            return [x for x in r["gl"]["allocations"] if x["width"] in (102,103) and x["height"] in (102,103) and x["actual"]>0]
        p=scaled_msaa(results["positive"])
        assert len(p)>=2 and all(x["requested"]==2 and x["actual"]==2 for x in p),"actual requested2× and actual2× renderbuffers not proved"
        ids={x["id"] for x in p}
        good=[f for f in results["positive"]["gl"]["checks"] if f["complete"] and len({a["rb"] for a in f["attachments"] if a["rb"] in ids})>=2]
        assert good,"actual complete scaled FBO with both multisample attachments not proved"
        assert not scaled_msaa(results["stock"]) and not scaled_msaa(results["negative"])
        assert results["stock"]["png_sha256"]==results["negative"]["png_sha256"],"negative repeat raster differs"
        changes=sum(a!=b for a,b in zip(images["stock"].getdata(),images["positive"].getdata()))
        assert changes>0,"actual resolved diagonal raster did not change"
        summary={"actual_2x_multisample_proved":True,"actual_scaled_allocations":p,"actual_complete_scaled_fbos":good,
            "actual_positive_changed_pixels":changes,"actual_negative_raster_exact":True,
            "engine_file_sha256":ENGINE_HASHES,"actual_software_browser_elapsed_s":time.monotonic()-began,
            "hardware_performance_accepted":False,"gameplay_or_shadow_quality_accepted":False}
        (args.out/"summary.json").write_text(json.dumps(summary,indent=2)+"\n")
        print(json.dumps(summary,indent=2),flush=True)
    finally:server.shutdown()

def main():
    parser=argparse.ArgumentParser();parser.add_argument("--godot",default="godot")
    parser.add_argument("--engine-dir",type=Path);parser.add_argument("--browser",type=Path);parser.add_argument("--out",type=Path)
    args=parser.parse_args()
    if args.engine_dir is not None and (args.browser is None or args.out is None):parser.error("explicit exact Web engine/browser/output required")
    with tempfile.TemporaryDirectory(prefix="tc-msaa-tiny-") as folder:run(args,Path(folder))
if __name__=="__main__":main()
