#!/usr/bin/env python3
"""Actual tiny production projector Web geometry/raster parity; no game/GPU claim."""
import argparse,base64,functools,hashlib,http.server,io,json,os,shutil,subprocess,threading
from pathlib import Path
from urllib.parse import urlsplit
from PIL import Image,ImageDraw,ImageFilter
from web_shadow_ray_reuse_cdp_surface import capture_page_surface,verify_same_target,screenshot_deadline

ROOT=Path(__file__).resolve().parents[1]
PINS={"scripts/web_stable_ground_shadows.gd":"17b915c31f304c2ff8915cd736d4bd7c99a8e33c","scripts/web_profile.gd":"8c3c03e9a484eac59b73f73bc2ee7218e8de586d","shaders/web_projected_ground_shadow.gdshader":"679d9a474c4a2620726146bc5669f91209e1a5f5","tests/web_stable_ground_shadows_qa.gd":"0c0886ffc20e4cd077cf9c053985a38ed9cd0def"}
ENGINE={"index.js":"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16","index.wasm":"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0","index.audio.position.worklet.js":"9563a71ccf01e408b2ca37f5a0c9945a49f03c24971c3c7b88bc0c8f047a74a9","index.audio.worklet.js":"5b476a9c9ce642c0ee4256436d1bc31d9c38f868aca0f9a8e2a57c18d2dec2a3"}
VERSION={"major":4,"minor":8,"patch":0,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34"}
ARMS={"stock":["--ipad-full-quality-review"],"positive":["--ipad-full-quality-review","--web-shadow-ray-reuse-review"],"negative":["--ipad-full-quality-review","--web-shadow-ray-reuse-review","--no-web-shadow-ray-reuse-review"],"ordinary":["--web-shadow-ray-reuse-review"]}
PHASES=[40,20,20,20,25]
SIZE=(960,540)
PROJECT='''config_version=5
[application]
config/name="Tiny actual projector ray reuse parity"
run/main_scene="res://main.tscn"
[display]
window/size/viewport_width=960
window/size/viewport_height=540
[physics]
3d/physics_engine="Jolt Physics"
common/physics_ticks_per_second=120
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
environment/defaults/default_clear_color=Color(0,0,0,1)
'''
SCENE='''[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://main.gd" id="1"]
[node name="ProjectorFixture" type="Node3D"]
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
HTML='''<!doctype html><meta charset="utf-8"><title>Tiny projector fixture</title><style>html,body{margin:0;width:100%;height:100%;overflow:hidden;background:black}#canvas{display:block;width:960px;height:540px}#play{position:absolute;z-index:1;left:40px;top:40px}</style>
<button id="play">Start fixture</button><canvas id="canvas" width="960" height="540"></canvas><script src="index.js"></script>
<script>
const engine=new Engine({args:ARGS,canvasResizePolicy:0,emscriptenPoolSize:8,ensureCrossOriginIsolationHeaders:false,executable:"index",experimentalVK:false,focusCanvas:true,gdextensionLibs:[],godotPoolSize:4});
document.getElementById("play").onclick=async()=>{document.getElementById("play").remove();try{await engine.startGame({canvas:document.getElementById("canvas")})}catch(e){window.__projectorRasterError=String(e)}};
</script>'''

def sha(b):return hashlib.sha256(b).hexdigest()
def git_sha(b):return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()
def png(raw):
    assert len(raw)<=SIZE[0]*SIZE[1]*4+1024*1024
    with Image.open(io.BytesIO(raw)) as im:
        assert im.format=="PNG" and im.size==SIZE;im.load();return im.convert("RGB")
def read_png(raw,path):
    b=base64.b64decode(raw,validate=True);im=png(b);path.write_bytes(b);return im,sha(b)
def normalize_rays(rows):
    assert rows
    out=[]
    for r in rows:
        hit=r["result"];raw=r["raw_hit_identity"]
        if hit:
            assert set(hit)=={"collider","collider_id","rid","face_index","shape","normal","position"} and hit["collider"]==hit["collider_id"]==hit["rid"]
            assert raw["actual_relation"] is True and raw["collider_id"]>0 and raw["rid"]>0
        else:assert raw=={}
        out.append({**{k:v for k,v in r.items() if k not in ("exclude","raw_hit_identity")},"exclude":[v["path"] for v in r["exclude"]]})
    return out
def support(geometry):
    mask=Image.new("L",SIZE,0);draw=ImageDraw.Draw(mask)
    for slot in geometry["slots"]:
        if not slot["visible"]:continue
        pts=slot["viewport_vertices"]
        assert len(pts)==24 and not any(p["behind"] for p in pts)
        for i in range(0,24,3):draw.polygon([tuple(p["pixel"]) for p in pts[i:i+3]],fill=255)
    return mask.filter(ImageFilter.MaxFilter(5))
def contribution(with_shadow,without,mask):
    a,b,m=with_shadow.tobytes(),without.tobytes(),mask.tobytes();delta=bytearray()
    changed=dark=outside=bright=0
    import struct
    for i,inside in enumerate(m):
        d=[a[3*i+k]-b[3*i+k] for k in range(3)];delta.extend(struct.pack("<hhh",*d))
        if not any(d):continue
        changed+=1;outside+=int(not inside);dark+=int(sum(d)<0);bright+=int(sum(d)>0)
    return {"changed":changed,"dark":dark,"bright":bright,"outside":outside,"signed_delta_sha256":sha(delta)}

def validate(arm,result,folder):
    assert result["checks"]>0 and result["failures"]==0 and result["engine"]==VERSION and result["renderer"]=="gl_compatibility"
    assert result["physics_engine"]=="Jolt Physics" and result["physics_hz"]==120 and result["quality_scale"]==1.0 and result["actual_full_quality"] is (arm!="ordinary")
    a,b=result["production"],result["ray_witness"]
    for s in (a,b):
        assert s["reuse_active"] is (arm=="positive") and s["actual_reusable_allocations"]==int(arm=="positive")
        assert [x["relative_solver_ticks"] for x in s["rows"]]==PHASES
        assert [x["phase"] for x in s["rows"]]==list(range(len(PHASES)))
    normalized=[]
    for x,y in zip(a["rows"],b["rows"]):
        assert x["geometry"]==y["geometry"],("actual install and ray witness differ",arm,x["phase"])
        for r in (x,y):assert r["actual_solver_end"]-r["actual_solver_start"]==r["relative_solver_ticks"]
        rays=normalize_rays(y["rays"]);assert all(0<=r["relative_tick"]<y["relative_solver_ticks"] for r in rays)
        assert len(rays)>0 and any(r["result"] for r in rays)
        normalized.append(rays)
        phase=x["phase"];geo=x["geometry"];assert len(geo["slots"])==14 and geo["snapshot"]["peak_queries_per_tick"]<=60
        # Independent actual engine and true page surface readback must each
        # have their own exact same-pose repeat and nonzero shadow contribution.
        for typ in ("engine","browser"):
            ims={}
            for kind in ("projected","repeat","without"):
                path=folder/f"{phase}-{kind}-{typ}.png";ims[kind]=png(path.read_bytes())
                if typ=="engine":assert base64.b64decode(x[kind+"_png"],validate=True)==path.read_bytes(),"actual final report differs from acknowledged engine PNG"
            assert ims["projected"].tobytes()==ims["repeat"].tobytes(),(arm,phase,typ,"repeat raster mismatch")
            delta=contribution(ims["projected"],ims["without"],support(geo))
            assert delta["outside"]==0 and delta["bright"]==0,(arm,phase,typ,delta)
            if phase<3:assert delta["dark"]>=64,(arm,phase,typ,"no genuine shadow contribution",delta)
            x.setdefault("actual_contribution",{})[typ]=delta
        for kind in ("projected","repeat","without"):x.pop(kind+"_png")
    (folder/"validated.json").write_text(json.dumps(result,indent=2)+"\n")
    return {"geometry":[r["geometry"] for r in a["rows"]],"rays":normalized,"contribution":[r["actual_contribution"] for r in a["rows"]]}

class ObservedHandler(http.server.SimpleHTTPRequestHandler):
    """Same local static-file server with an exact actual transmitted-body witness."""
    def do_GET(self):
        path=urlsplit(self.path).path
        name=path.removeprefix("/")
        record={"arm":self.server.actual_arm,"path":path,"request_target":self.path,"host":self.headers.get("Host"),"name":name,"status":None,"bytes_sent":0,"sha256":None,"complete":False}
        self.actual_record=record
        try:super().do_GET()
        finally:self.server.actual_served.append(record)
    def send_response(self,code,message=None):
        if hasattr(self,"actual_record"):self.actual_record["status"]=code
        return super().send_response(code,message)
    def copyfile(self,source,outputfile):
        record=self.actual_record
        digest=hashlib.sha256()
        while True:
            chunk=source.read(64*1024)
            if not chunk:break
            sent=outputfile.write(chunk)
            assert sent==len(chunk),"actual incomplete HTTP body write"
            digest.update(chunk);record["bytes_sent"]+=sent
        outputfile.flush()
        record["sha256"]=digest.hexdigest();record["complete"]=True

def run(args):
    out=args.out;out.mkdir(parents=True,exist_ok=False)
    selected_arms={"stock":ARMS["stock"]} if args.diagnostic_stock_only else ARMS
    project=out/"project";project.mkdir();dist=out/"dist";dist.mkdir()
    for path,expected in PINS.items():
        data=(ROOT/path).read_bytes();assert git_sha(data)==expected,path
        if path.startswith("tests/"):continue
        target=project/path;target.parent.mkdir(exist_ok=True,parents=True);target.write_bytes(data)
    fixture=(ROOT/"tests/web_shadow_ray_reuse_raster_qa.gd").read_bytes()
    (project/"main.gd").write_bytes(fixture)
    for name,val in (("project.godot",PROJECT),("main.tscn",SCENE),("export_presets.cfg",PRESET)):(project/name).write_text(val)
    env=dict(os.environ)
    for k in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):p=out/k;p.mkdir();env[k]=str(p.resolve())
    def godot(label,*cmd):
        r=subprocess.run([str(args.godot),"--path",str(project.resolve()),*cmd],env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=60)
        (out/(label+".log")).write_text(r.stdout);print(r.stdout,flush=True)
        assert r.returncode==0 and "ERROR:" not in r.stdout and "Parse Error" not in r.stdout,label
    godot("import","--headless","--editor","--import","--quit")
    godot("parser","--headless","--check-only","--script","res://main.gd")
    for n,h in ENGINE.items():
        data=(args.engine_dir/n).read_bytes();assert sha(data)==h,n;(dist/n).write_bytes(data)
    godot("export","--headless","--export-pack","Web",str((dist/"index.pck").resolve()))
    for arm,flags in selected_arms.items():(dist/(arm+".html")).write_text(HTML.replace("ARGS",json.dumps(["--",*flags])))
    manifest={f.name:sha(f.read_bytes()) for f in dist.iterdir()}
    (out/"sealed.json").write_text(json.dumps(manifest,indent=2)+"\n")
    from playwright.sync_api import sync_playwright
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(ObservedHandler,directory=str(dist)))
    server.actual_arm=None;server.actual_served=[]
    threading.Thread(target=server.serve_forever,daemon=True).start()
    reports={};verified_server_rows={}
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(args.browser),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            assert browser.version=="151.0.7922.34"
            for arm in selected_arms:
                folder=out/arm;folder.mkdir();server.actual_arm=arm
                context=browser.new_context(viewport={"width":960,"height":540},device_scale_factor=1,has_touch=True)
                page=context.new_page();cdp=context.new_cdp_session(page)
                cdp.send("Network.enable",{"maxTotalBufferSize":128*1024*1024,"maxResourceBufferSize":64*1024*1024})
                requests={};responses={};finished=set();console=[];errors=[];captures=[]
                cdp.on("Network.requestWillBeSent",lambda e:requests.update({e["requestId"]:e["request"]["url"]}))
                cdp.on("Network.responseReceived",lambda e:responses.update({e["requestId"]:e["response"]}))
                cdp.on("Network.loadingFinished",lambda e:finished.add(e["requestId"]))
                page.on("console",lambda m:console.append(m.type+": "+m.text));page.on("pageerror",lambda e:errors.append(str(e)))
                try:
                    page.goto(f"http://127.0.0.1:{server.server_port}/{arm}.html",wait_until="domcontentloaded",timeout=30000)
                    page.locator("#play").tap()
                    for i in range(1,16):
                        page.wait_for_function("(id)=>window.__projectorRasterReady?.id===id || !!window.__projectorRasterError",arg=i,timeout=30000)
                        ready=page.evaluate("window.__projectorRasterReady");assert ready and ready["id"]==i
                        expected_phase=(i-1)//3;expected_kind=("projected","repeat","without")[(i-1)%3]
                        assert (ready["phase"],ready["kind"])==(expected_phase,expected_kind)
                        stem=f"{expected_phase}-{expected_kind}"
                        read_png(ready["engine_png"],folder/(stem+"-engine.png"))
                        metrics=page.evaluate("()=>{const c=document.querySelector('#canvas'),r=c.getBoundingClientRect(),g=c.getContext('webgl2');return {rect:[r.x,r.y,r.width,r.height],inner:[innerWidth,innerHeight],visual:[visualViewport.width,visualViewport.height,visualViewport.offsetLeft,visualViewport.offsetTop],dpr:devicePixelRatio,backing:[c.width,c.height],gl:[g.drawingBufferWidth,g.drawingBufferHeight],renderer:g.getParameter(g.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL)}}")
                        assert metrics["rect"]==[0,0,960,540] and metrics["inner"]==[960,540] and metrics["visual"]==[960,540,0,0] and metrics["dpr"]==1 and metrics["backing"]==metrics["gl"]==[960,540] and "swiftshader" in metrics["renderer"].lower()
                        with screenshot_deadline(20):
                            raw,proof=capture_page_surface(page,cdp,metrics["inner"],metrics["visual"],metrics["dpr"]);verify_same_target(page,cdp,proof)
                        (folder/(stem+"-browser.png")).write_bytes(raw)
                        captures.append({"id":i,"phase":expected_phase,"kind":expected_kind,"actual_metrics":metrics,"actual_target":proof,"engine_sha256":sha((folder/(stem+"-engine.png")).read_bytes()),"browser_sha256":sha(raw)})
                        # Fixture-only presentation advance, never a game or input setter.
                        page.evaluate("(id)=>{window.__projectorRasterAck=id}",i)
                    page.wait_for_function("window.__projectorRasterResult || window.__projectorRasterError",timeout=30000)
                    result=page.evaluate("window.__projectorRasterResult");assert result
                    (folder/"raw-result.json").write_text(json.dumps(result,indent=2)+"\n")
                    actual={}
                    required={"index.js","index.wasm","index.pck",arm+".html"}
                    worklets={"index.audio.position.worklet.js","index.audio.worklet.js"}
                    requested={}
                    for rid,url in requests.items():
                        name=url.rsplit("/",1)[-1]
                        if name not in manifest:continue
                        assert url==f"http://127.0.0.1:{server.server_port}/{name}" and name in required|worklets and name not in requested,(name,url)
                        requested[name]=rid
                    observed=set()
                    for rid,response in responses.items():
                        name=response["url"].rsplit("/",1)[-1]
                        if name not in manifest:continue
                        assert name in required|worklets and requested.get(name)==rid and response["url"]==requests[rid] and rid in finished and response["status"]==200 and name not in observed,(name,response)
                        observed.add(name)
                        b=cdp.send("Network.getResponseBody",{"requestId":rid})
                        raw=base64.b64decode(b["body"],validate=True) if b["base64Encoded"] else b["body"].encode()
                        actual[name]=sha(raw);assert actual[name]==manifest[name],name
                    assert required<=set(actual) and set(actual)==observed==set(requested) and set(actual)<=required|worklets,actual
                    assert all(manifest[n]==ENGINE[n] for n in worklets),"sealed worklet source bytes differ"
                    server_rows=[r for r in server.actual_served if r["arm"]==arm]
                    server_names={}
                    for r in server_rows:
                        name=r["name"]
                        if name not in manifest:continue
                        assert r["path"]==r["request_target"]=="/"+name and r["host"]==f"127.0.0.1:{server.server_port}" and name in required|worklets and name not in server_names,r
                        assert r["status"]==200 and r["complete"] is True and r["bytes_sent"]==(dist/name).stat().st_size and r["sha256"]==manifest[name],r
                        server_names[name]=r
                    assert required<=set(server_names) and observed<=set(server_names) and set(server_names)<=required|worklets,server_names
                    verified_server_rows[arm]=[r.copy() for r in server_rows if r["name"] in manifest]
                    (folder/"actual-sources.json").write_text(json.dumps(actual,indent=2)+"\n")
                    (folder/"actual-source-membership.json").write_text(json.dumps({"required_actual_page_response_bytes":sorted(required),"actual_page_observed_response_bytes":sorted(observed),"actual_server_served_exact_bytes":server_names,"sealed_worklets":{n:manifest[n] for n in sorted(worklets)},"actual_worklets_page_body_verified":sorted(observed&worklets),"actual_worklets_server_served_only_not_page_observed":sorted((set(server_names)&worklets)-observed),"sealed_worklets_not_server_served":sorted(worklets-set(server_names))},indent=2)+"\n")
                    assert not errors and not any("ERROR:" in x or "shader error" in x.lower() or "context lost" in x.lower() for x in console)
                    assert any("WebGL 2.0" in x and "Compatibility" in x for x in console)
                    reports[arm]=validate(arm,result,folder)
                finally:
                    (folder/"actual-server-requests.json").write_text(json.dumps([r for r in server.actual_served if r["arm"]==arm],indent=2)+"\n")
                    (folder/"captures.json").write_text(json.dumps(captures,indent=2)+"\n");(folder/"console.log").write_text("\n".join(console)+"\n");(folder/"errors.json").write_text(json.dumps(errors)+"\n");context.close()
            browser.close()
        if args.diagnostic_stock_only:
            assert set(reports)=={"stock"}
            (out/"summary.json").write_text(json.dumps({"status":"DIAGNOSTIC_ONLY_STOCK_GREEN","actual_stock_only":True,"actual_four_independent_arms":False,"actual_tiny_projector_geometry_raster_parity":False,"actual_full_game_temporal_accepted":False,"actual_hardware_ipad":False,"performance_claim":False},indent=2)+"\n")
            return
        assert set(reports)==set(ARMS)
        for arm in ("positive","negative"):
            assert reports[arm]==reports["stock"],("actual ordered geometry / canonical full ray / contribution mismatch",arm)
            for phase in range(5):
                for kind in ("projected","repeat","without"):
                    for typ in ("engine","browser"):
                        name=f"{phase}-{kind}-{typ}.png"
                        assert png((out/arm/name).read_bytes()).tobytes()==png((out/"stock"/name).read_bytes()).tobytes(),(arm,name,"actual pixel mismatch")
        (out/"summary.json").write_text(json.dumps({"status":"GREEN","actual_tiny_projector_geometry_raster_parity":True,"actual_four_independent_arms":True,"actual_full_game_temporal_accepted":False,"actual_hardware_ipad":False,"performance_claim":False},indent=2)+"\n")
    finally:
        server.shutdown()
        (out/"actual-server-requests.json").write_text(json.dumps(server.actual_served,indent=2)+"\n")
        for arm,verified in verified_server_rows.items():
            assert [r for r in server.actual_served if r["arm"]==arm and r["name"] in manifest]==verified,("late or changed actual sealed request",arm)
        assert {f.name:sha(f.read_bytes()) for f in dist.iterdir()}==manifest,"sealed export mutated"
        for path,expected in PINS.items():assert git_sha((ROOT/path).read_bytes())==expected,path

if __name__=="__main__":
    p=argparse.ArgumentParser()
    for name in ("godot","engine-dir","browser","out"):p.add_argument("--"+name,type=Path,required=True)
    p.add_argument("--diagnostic-stock-only",action="store_true",help="Actual stock diagnostic only; never projector cross-arm parity acceptance")
    run(p.parse_args())
