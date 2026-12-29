"""One isolated actual current scoped-material Browser arm. No host/promotion.
Real DOM click on measured source HSlider and one real Space. Preserve raw
capture and continue untouched actual terminal even if material capture RED.
"""
import argparse,base64,functools,hashlib,http.server,json,math,shutil,tempfile,threading,time
from pathlib import Path
from validate_web_legal_launch_route import FLAGS,ROUTE,check as require,controls as validate_controls,validate_ui_input,validate_contact
from web_hard_impact_export_provenance import MATERIAL_FLAGS,verify_export,expected_shell,expected_served_files,verify_served_files,verify_transport,digest_bytes,digest_file
from verify_hard_impact_review_source import verify_identity
from compare_web_hard_impact_contact_capture import load as validate_material_capture
from test_web import validate_terminal
ENGINE_IDENTITY={"major":4,"minor":8,"patch":0,"status":"stable","build":"official","hash":"6b1d9928daae3867beddb1110a99468b4b09cf34"}
ENGINE_BANNER="log: Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org"
BROWSER_VERSION="151.0.7922.34"
ROUTE_LIMIT=2700
NO_PROGRESS_LIMIT=90
CAPTURE_LIMIT=300

def put(path,data):Path(path).write_text(json.dumps(data,indent=2,sort_keys=True)+"\n")
def read(path):return json.loads(Path(path).read_text())
def stage_shell(dist,target,flags):
    target.mkdir()
    for path in dist.iterdir():
        if path.name!="index.html":(target/path.name).symlink_to(path.resolve())
    (target/"index.html").write_bytes(expected_shell(dist,flags))

def validate_device(device,logs,legal):
    require(legal["engine_identity"]==ENGINE_IDENTITY and legal["render_method"]=="gl_compatibility","actual structured engine/Web Compatibility")
    require(all(type(legal.get(k)) is str and legal[k].strip() for k in ("render_driver","adapter_name","adapter_vendor","graphics_api")),"actual runtime renderer driver/adapter/API")
    require(device["browser_version"]==BROWSER_VERSION and device["webgl2_context"] is True and "swiftshader" in device["renderer"].lower() and device["gl_version"].startswith("WebGL 2.0") and device["glsl_version"].startswith("WebGL GLSL ES 3.00"),"actual independent Browser WebGL2 Compatibility software device")
    require(logs.count(ENGINE_BANNER)==1 and sum("WebGL 2.0" in x and "Compatibility" in x for x in logs)==1,"actual independent exact Godot/browser renderer console")

def validate_space(legal,capture,armed):
    require(legal["actual_input"]==armed["actual_input"],"actual UI witness retained")
    w=validate_ui_input(legal["actual_input"])
    es=legal["actual_space"]
    require(type(es) is list and len(es)==2,"actual single ordinary Space pair")
    for e,pressed in zip(es,(True,False)):
        require(set(e)=={"pressed","physical_keycode","keycode","process_frame","physics_frame","actual_armed"} and e["pressed"] is pressed and 32 in (e["physical_keycode"],e["keycode"]) and e["actual_armed"] is True,"actual native unconsumed Space after ordinary launch arm")
    require(w["armed"]["process_frame"]<=es[0]["process_frame"]<=es[1]["process_frame"] and w["armed"]["physics_frame"]<=es[0]["physics_frame"]<=es[1]["physics_frame"],"actual Space after real measured control")
    launch=[e for e in capture["events"] if e["event"]=="launch"]
    loadout=[e for e in capture["events"] if e["event"]=="career_launch_loadout"]
    energy=[e for e in capture["events"] if e["event"]=="career_launch_energy"]
    require(len(launch)==len(loadout)==len(energy)==1,"actual one legal player launch/loadout/energy")
    l=launch[0];b=loadout[0];en=energy[0]
    require(l["run_id"]==b["run_id"]==en["run_id"]==1 and l["tick"]==b["tick"]==en["tick"]==0 and l["physics_frame"]==b["physics_frame"]==en["physics_frame"]==es[0]["physics_frame"] and l["process_frame"]==b["process_frame"]==en["process_frame"]==es[0]["process_frame"],"actual launch synchronous with real public Space")
    require(l["data"]["speed"]==13 and l["data"]["aim"]==0 and l["data"]["stage"]==0 and l["data"]["shots_left"]==4 and l["data"]["career_tire_id"]=="child_bike" and b["data"]["stage_hit_count"]==0 and b["data"]["stage_score"]==0,"actual legal original route parameters")
    e=en["data"];mass=e["mass_kg"]
    require(math.isclose(mass,.36,rel_tol=0,abs_tol=1e-6) and math.isclose(e["momentum_ns"]/mass,13,rel_tol=0,abs_tol=1e-5) and math.isclose(math.sqrt(2*e["translation_j"]/mass),13,rel_tol=0,abs_tol=1e-5),"actual source physical launch momentum/energy speed")
    return l

def source_contact(status,legal,launch,armed):
    # Map the actual standalone observer's unchanged read-only fields into
    # the shared legal-contact verifier. No fabricated aligned capture or
    # original 120-frame shadow witness is claimed.
    mapped=dict(status,qa_legal_launch_route={"controls":legal["actual_controls"],"input":legal["actual_input"],"contact":legal["actual_contact"]})
    return validate_contact(mapped,{"launch":{"physics_frame":launch["physics_frame"]}},armed["actual_input"])

def progress_row(status,elapsed):
    events=status.get("qa_descent_events",{})
    return {"elapsed_wall_s":elapsed,"run_id":status["run_id"],"state":status["state"],"tick":status["tick"],"distance":status["distance"],"stage_score":status["stage_score"],"career_unique_hits":status["career_unique_hits"],"audio_events":status["audio_events"],"countdown_seen":events.get("career_auto_countdown",{}).get("run_id")==1,"auto_return_seen":events.get("career_auto_return",{}).get("run_id")==1}
def actual_impact(s):return s.get("run_id")==1 and s.get("stage_score",0)>0 and s.get("career_unique_hits",0)>0 and s.get("audio_events",0)>0
def expected_adapters(arm):
    global_fx=arm=="solid";scope=arm=="scope"
    return {"surface_fx_textured":global_fx,"material_shard_tier":global_fx,"impact_material_only":scope,"hard_impact_atlas":global_fx or scope,"hard_impact_shards":global_fx or scope,"shared_impact_atlas":global_fx}
def validate_adapters(s,arm):
    require(all(s["actual_experimental_adapters"][k] is v for k,v in expected_adapters(arm).items()),"actual explicit material scope/global/legacy adapters")
    require(s["world_preview_active"] is True and s["world_preview_flags"]==FLAGS and s["renderer"]=="gl_compatibility" and s["physics_engine"]=="Jolt Physics" and s["physics_hz"]==120,"actual original world/engine/solver route")

def validate_terminal_route(samples,final_legal,arm,capture,armed):
    ready=samples["ready"];result=samples["result"];returned=samples["auto_ready"]
    validate_adapters(ready,arm);validate_adapters(result,arm);validate_adapters(returned,arm)
    require(ready["world_instance_id"]==result["world_instance_id"]==returned["world_instance_id"],"actual same-world natural autoREADY")
    events=result["qa_descent_events"]
    validate_terminal(events["run_complete"],events["career_auto_countdown"],ready)
    countdown=events["career_auto_countdown"];ret=returned["qa_descent_events"]["career_auto_return"]
    require(ret["run_id"]==1 and ret["frame"]>=countdown["frame"] and abs(ret["data"]["delay_real_s"]-3)<.02 and "career_auto_cancel" not in returned["qa_descent_events"] and returned["state"]=="READY" and returned["shots"]==4 and returned["run_id"]==1 and returned["stage_score"]==countdown["data"]["score"] and returned["career_unique_hits"]==countdown["data"]["hits"] and returned["tire_speed"]==0,"actual retained natural 3-second retry")
    require("impact" in samples and actual_impact(samples["impact"]),"actual natural route positive score/hit/audio observed")
    launch=validate_space(final_legal,capture,armed)
    contact=source_contact(result,final_legal,launch,armed)
    require(contact==source_contact(returned,final_legal,launch,armed),"actual first contact retained through autoREADY")
    return {"actual_launch":launch,"actual_contact":contact,"complete":events["run_complete"]["data"],"countdown":countdown["data"],"auto_ready":{k:returned[k] for k in ("state","shots","stage_score","career_unique_hits","run_id","tire_speed")}}

def run_arm(page,browser,url,expected_served,root,arm):
    logs=[];failures=[];samples={};capture=None;armed=None
    page.on("console",lambda m:logs.append(f"{m.type}: {m.text}"))
    page.on("pageerror",lambda e:failures.append(str(e)))
    page.on("requestfailed",lambda r:failures.append(str(r.failure)))
    page.on("response",lambda rsp:failures.append(f"{rsp.status} {rsp.url}") if rsp.status>=400 else None)
    def wait(expr,label,seconds=300):
        page.wait_for_function(expr,timeout=seconds*1000)
        data=page.evaluate("window.__tireChaosStatus")
        samples[label]=data
        return data
    try:
        # All actual export bytes including hidden files and transformed HTML.
        transport={"served_files":verify_served_files(url.split("?",1)[0],expected_served)}
        response=page.goto(url,wait_until="domcontentloaded",timeout=60000)
        require(response is not None,"actual browser navigation")
        transport["navigation"]={"status":response.status,"exact_url":response.url==url,"method":response.request.method,"body":digest_bytes(response.body())}
        verify_transport(transport,expected_served);samples["transport"]=transport
        page.locator("#play").click(timeout=15000)
        ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosMaterialLegalRoute?.actual_controls?.state==="READY"',"ready")
        validate_adapters(ready,arm)
        require(ready["settings_quality"]==2 and abs(ready["render_scale"]-.8)<1e-5,"actual released Web high budget")
        initial=page.evaluate("window.__tireChaosMaterialLegalRoute");put(root/"legal-initial.json",initial)
        c=validate_controls(initial["actual_controls"])
        require(not initial["actual_input"]["press"] and not initial["actual_input"]["release"] and not initial["actual_input"]["armed"] and not initial["actual_space"],"fresh real UI route has no prior input")
        device=page.evaluate("""()=>{let canvas=document.querySelector('#canvas');let gl=canvas.getContext('webgl2');if(!gl)return null;let ext=gl.getExtension('WEBGL_debug_renderer_info');return {user_agent:navigator.userAgent,renderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),vendor:ext?gl.getParameter(ext.UNMASKED_VENDOR_WEBGL):gl.getParameter(gl.VENDOR),canvas:[canvas.width,canvas.height],pixel_ratio:window.devicePixelRatio,webgl2_context:gl instanceof WebGL2RenderingContext,gl_version:gl.getParameter(gl.VERSION),glsl_version:gl.getParameter(gl.SHADING_LANGUAGE_VERSION)}}""")
        device["browser_version"]=browser.version;samples["device"]=device
        validate_device(device,logs,initial)
        x,y,w,h=c["power"]["rect"];box=page.locator("#canvas").bounding_box()
        require(box and box["width"]>0 and box["height"]>0 and box["width"]*w>20,"actual visible measured power slider")
        px=box["x"]+(x+w)*box["width"]-2;py=box["y"]+(y+h*.5)*box["height"]
        require(x+w*.9<=(px-box["x"])/box["width"]<x+w,"actual measured right-end click")
        samples["real_dom_pointer"]={"control":c,"canvas_box":box,"position_css":[px,py],"single_click":True}
        page.mouse.click(px,py) # only actual public pointer, no state writes
        page.wait_for_function('()=>{let r=window.__tireChaosMaterialLegalRoute;return !!r && (Object.keys(r.actual_input.armed).length>0 || r.actual_input.error!=="")}',timeout=30000)
        armed=page.evaluate("window.__tireChaosMaterialLegalRoute");put(root/"legal-armed.json",armed)
        validate_ui_input(armed["actual_input"])
        require(not armed["actual_space"],"real Space not yet sent")
        page.locator("#canvas").focus()
        page.keyboard.press("Space") # only actual public launch, not direct invocation
        moving=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4',"moving")
        validate_adapters(moving,arm)
        # One ongoing actual route. Always record progress and raw capture,
        # even if visual/semantic capture is RED. No second launch.
        start=time.monotonic();last_progress=start;last_tick=-1;count=0;capture_error=None;capture_checked=False
        with (root/"route-progress.jsonl").open("w") as trace:
            while True:
                live=page.evaluate("window.__tireChaosStatus");now=time.monotonic()
                samples["route_last_status"]=live
                require(type(live) is dict and live.get("run_id")==1,"actual legal run lost")
                row=progress_row(live,now-start);trace.write(json.dumps(row,separators=(",",":"))+"\n");trace.flush();count+=1
                require(count<=1024,"bounded actual route progress rows")
                if "impact" not in samples and actual_impact(live):samples["impact"]=live
                if not capture_checked:
                    cap_state=page.evaluate("window.__tireChaosMaterialContact?.state")
                    if cap_state in ("captured","red") or now-start>CAPTURE_LIMIT:
                        capture=page.evaluate("window.__tireChaosMaterialContact")
                        put(root/"material-contact-raw.json",capture)
                        capture_checked=True
                        try:
                            require(cap_state=="captured","actual material capture RED or bounded capture timeout")
                            witness=validate_material_capture(root/"material-contact-raw.json",arm)
                            samples["material_capture_checked"]=True
                            samples["material_png_sha256"]=witness["hashes"]
                            for i,r in enumerate([capture["pre"],*capture["rows"]]):
                                raw=base64.b64decode(r["png"],validate=True)
                                require(hashlib.sha256(raw).hexdigest()==witness["hashes"][i],"actual decoded PNG source hash")
                                (root/f"actual-material-{i:02d}.png").write_bytes(raw)
                        except Exception as e:
                            capture_error={"type":type(e).__name__,"message":str(e)}
                            samples["material_capture_failure"]=capture_error
                            put(root/"material-capture-failure.json",capture_error)
                if row["countdown_seen"]:
                    samples["result"]=live;samples["route_stop_reason"]="actual_natural_countdown";break
                if row["tick"]>last_tick:last_tick=row["tick"];last_progress=now
                if now-start>ROUTE_LIMIT or now-last_progress>NO_PROGRESS_LIMIT:
                    samples["route_stop_reason"]="actual_route_wall_timeout" if now-start>ROUTE_LIMIT else "actual_no_physics_progress"
                    raise TimeoutError("actual natural route did not finish")
                page.wait_for_timeout(5000)
        # Preserve natural terminal/autoREADY independently even on material
        # RED. The ordinary original full physical terminal validator stays.
        terminal_error=None
        try:validate_terminal(samples["result"]["qa_descent_events"]["run_complete"],samples["result"]["qa_descent_events"]["career_auto_countdown"],ready)
        except Exception as e:
            terminal_error={"type":type(e).__name__,"message":str(e)}
            samples["actual_terminal_failure"]=terminal_error
        wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.shots===4 && window.__tireChaosStatus?.qa_descent_events?.career_auto_return?.run_id===1',"auto_ready",300)
        final_legal=page.evaluate("window.__tireChaosMaterialLegalRoute");put(root/"legal-final.json",final_legal)
        validate_device(device,logs,final_legal)
        returned=samples["auto_ready"];countdown=samples["result"]["qa_descent_events"]["career_auto_countdown"];ret=returned["qa_descent_events"]["career_auto_return"]
        require(ret["run_id"]==1 and ret["frame"]>=countdown["frame"] and abs(ret["data"]["delay_real_s"]-3)<.02 and returned["world_instance_id"]==ready["world_instance_id"] and "career_auto_cancel" not in returned["qa_descent_events"],"actual natural same-world autoREADY witness")
        samples["actual_autoREADY_observed"]=True
        require(terminal_error is None,"actual full original terminal gate remains RED")
        samples["natural_terminal_verified"]=True
        # A previous failed or absent capture cannot turn green from terminal.
        require(capture_checked and capture_error is None and samples.get("material_capture_checked") is True,"actual material capture remains RED despite terminal")
        samples["actual_route_witness"]=validate_terminal_route(samples,final_legal,arm,capture,armed)
        bad=[s for s in logs if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
        require(not bad and not failures,"actual console/request errors")
        samples["actual_material_and_route_verified"]=True
        return samples
    finally:
        if not (root/"material-contact-raw.json").exists():
            try:put(root/"material-contact-raw.json",page.evaluate("window.__tireChaosMaterialContact"))
            except Exception as e:samples["capture_recovery_error"]=str(e)
        if not (root/"legal-final.json").exists():
            try:put(root/"legal-final.json",page.evaluate("window.__tireChaosMaterialLegalRoute"))
            except Exception as e:samples["legal_recovery_error"]=str(e)
        try:samples["last_observed_status"]=page.evaluate("window.__tireChaosStatus")
        except Exception as e:samples["last_observed_status_error"]=str(e)
        put(root/"status.json",samples);put(root/"console.json",{"events":logs,"failures":failures})


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--dist",type=Path,required=True);p.add_argument("--source-identity",type=Path,required=True)
    p.add_argument("--source-sha",required=True);p.add_argument("--source-tree",required=True);p.add_argument("--godot-tree",required=True);p.add_argument("--pck-sha256",required=True)
    p.add_argument("--arm",choices=MATERIAL_FLAGS,required=True);p.add_argument("--chromium",required=True);p.add_argument("--out",type=Path,required=True)
    a=p.parse_args()
    require(a.out.parent.exists(),"explicit existing output parent")
    a.out.mkdir(exist_ok=False);root=a.out/a.arm;root.mkdir()
    identity=verify_identity(read(a.source_identity),a.source_sha,a.source_tree,a.godot_tree,a.dist,a.pck_sha256)
    put(root/"source-identity.json",identity)
    export=identity["export_provenance"];flags=MATERIAL_FLAGS[a.arm]
    from playwright.sync_api import sync_playwright
    with tempfile.TemporaryDirectory(prefix="tc-held-material-legal-route-") as tmp:
        folder=Path(tmp);stage=folder/a.arm;stage_shell(a.dist,stage,flags)
        shell=expected_shell(a.dist,flags)
        require((stage/"index.html").read_bytes()==shell and digest_file(stage/"index.pck")==export["files"]["index.pck"],"exact staged launcher/shared PCK")
        expected=expected_served_files(export,shell)
        server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(folder)))
        threading.Thread(target=server.serve_forever,daemon=True).start()
        try:
            with sync_playwright() as pw:
                browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
                context=browser.new_context(viewport={"width":960,"height":540},device_scale_factor=1)
                page=context.new_page()
                url=f"http://127.0.0.1:{server.server_port}/{a.arm}/?qa=1&material-contact-review=1&material-ui-route=destructive-0"
                try:samples=run_arm(page,browser,url,expected,root,a.arm)
                finally:context.close();browser.close()
        finally:server.shutdown()
    require(samples.get("actual_material_and_route_verified") is True,"actual source material and full natural route gate")
    verify_identity(identity,a.source_sha,a.source_tree,a.godot_tree,a.dist,a.pck_sha256)
    files={p.name:digest_file(p) for p in sorted(root.iterdir()) if p.is_file()}
    manifest={"source_sha":a.source_sha,"source_tree":a.source_tree,"godot_tree":a.godot_tree,"arm":a.arm,"flags":flags,"device_kind":"software","pck_sha256":a.pck_sha256,"export_provenance":export,"transport":samples["transport"],"device":samples["device"],"files":files,"actual_material_contact_and_route_verified":True,"strict_shadow_temporal_gate_not_substituted":True,"visual_acceptance":False,"hardware_performance_accepted":False,"production_promotion":False}
    put(a.out/"arm-manifest.json",manifest)
if __name__=="__main__":main()
