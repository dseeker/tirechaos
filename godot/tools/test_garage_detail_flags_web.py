#!/usr/bin/env python3
"""Actual exported full Tire Chaos GUI flag and saved-OFF review, no fake inputs.
This is a focused pre-formal Web gate; it does not run the natural career terminal.
"""
import argparse,functools,http.server,json,math,pathlib,re,shutil,tempfile,threading
from playwright.sync_api import sync_playwright
p=argparse.ArgumentParser();p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);args=p.parse_args();args.out.mkdir(parents=True,exist_ok=True)
assert "const WORLD_PREVIEW_EXPORT = true;" in (args.dist/"index.html").read_text()
rows={};errors=[];console=[]
def require(ok,msg):
    if not ok:raise AssertionError(msg)
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp,"tirechaos").symlink_to(args.dist.resolve(),target_is_directory=True)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
    threading.Thread(target=server.serve_forever,daemon=True).start();base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=shutil.which("google-chrome") or shutil.which("chromium"),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
        context=browser.new_context(viewport={"width":960,"height":540},device_scale_factor=1);page=context.new_page()
        page.on("pageerror",lambda e:errors.append(str(e)));page.on("console",lambda m:console.append(m.type+": "+m.text))
        page.on("response",lambda r:errors.append(f"{r.status} {r.url}") if r.status>=400 else None)
        def wait(predicate,label):
            page.wait_for_function(predicate,timeout=240000);d=page.evaluate("window.__tireChaosStatus");rows[label]=d
            print(label,json.dumps({k:d.get(k) for k in ("state","world_instance_id","garage_detail","controller_menu_active","experimental_persistence","career_selected_tire","actual_career_file_sha256","settings_quality")}),flush=True)
            return d
        def snap(name):page.screenshot(path=str(args.out/(name+".png")),timeout=120000)
        def click(point):
            rect=page.locator("#canvas").bounding_box();u,v=point;require(0<u<1 and 0<v<1,point)
            page.mouse.click(rect["x"]+u*rect["width"],rect["y"]+v*rect["height"])
        def boot(query,label,controller):
            page.goto(base+"?qa=1"+query,wait_until="domcontentloaded",timeout=60000)
            require(page.request.head(base+"index.wasm").headers["content-type"].startswith("application/wasm"),"actual WASM MIME")
            page.locator("#play").click(timeout=15000)
            d=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && window.__tireChaosStatus?.controller_menu_active!==undefined',label+"-ready")
            require(d["renderer"]=="gl_compatibility" and d["physics_engine"]=="Jolt Physics" and d["physical_units"] is False and d["physics_hz"]==120 and d["world_preview_active"],"actual full game backend")
            require(type(d["controller_menu_active"]) is bool and d["controller_menu_active"] is controller,"actual controller adapter instance")
            return d
        def find_feature(d,key):
            for _ in range(12):
                if key in d.get("experimental_feature_centers",{}):return d
                r=d["experimental_layout"]["list"];v=d["experimental_layout"]["viewport"];rect=page.locator("#canvas").bounding_box()
                page.mouse.move(rect["x"]+(r[0]+r[2]/2)/v[0]*rect["width"],rect["y"]+(r[1]+r[3]/2)/v[1]*rect["height"]);page.mouse.wheel(0,300);page.wait_for_timeout(600);d=page.evaluate("window.__tireChaosStatus")
            raise AssertionError(("actual Settings feature not visible",key,d))
        def save_off(d):
            click(d["settings_button_center"]);s=wait('()=>window.__tireChaosStatus?.settings_visible && !!window.__tireChaosStatus?.settings_experimental_button_center',"actual-settings-open")
            require(s["settings_tree_paused"],"actual settings paused")
            click(s["settings_experimental_button_center"]);s=wait('()=>window.__tireChaosStatus?.experimental_page_visible && !!window.__tireChaosStatus?.experimental_feature_centers',"actual-experimental-settings-open")
            key="surface_fx_textured";s=find_feature(s,key);require(not s["experimental_control_disabled"][key],"actual reversible setting available")
            if not s["experimental_features"][key]["saved"]:
                click(s["experimental_feature_centers"][key]);s=wait('()=>window.__tireChaosStatus?.experimental_features?.surface_fx_textured?.saved===true',"actual-setting-saved-on")
            require(s["experimental_features"][key]["saved"] is True,"actual explicit enabled preference")
            s=find_feature(s,key);click(s["experimental_feature_centers"][key]);s=wait('()=>window.__tireChaosStatus?.experimental_features?.surface_fx_textured?.saved===false',"actual-setting-saved-off")
            require(s["experimental_features"][key]["saved"] is False and s["experimental_persistence"]["browser_journal_saved"] and s["experimental_persistence"]["config_matches_preferences"],"actual OFF stored to ConfigFile and browser journal")
            snap("01-actual-settings-off")
            prefs={k:v["saved"] for k,v in s["experimental_features"].items()}
            click(s["experimental_back_center"]);wait('()=>window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.experimental_page_visible',"actual-settings-back")
            page.keyboard.press("Escape");d2=wait('()=>!window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.settings_tree_paused',"actual-settings-closed")
            require(d2["world_instance_id"]==d["world_instance_id"] and d2["shots"]==d["shots"] and d2["stage_score"]==d["stage_score"] and d2["actual_career_file_sha256"]==d["actual_career_file_sha256"],"no actual game/save change")
            return d2,prefs
        def prefs_ok(d,prefs):
            require({k:v["saved"] for k,v in d["experimental_features"].items()}==prefs,"actual preference matrix retained")
            require(d["experimental_features"]["surface_fx_textured"]["saved"] is False and d["actual_experimental_adapters"]["surface_fx_textured"] is False and d["experimental_persistence"]["config_matches_preferences"],"actual saved OFF and effect OFF after reload")
        def eye(st):
            return all(math.isclose(x,y,abs_tol=1e-6) for x,y in zip(st["camera_position"],[0,1.65,7.25])) and math.isclose(st["fov"],46,abs_tol=1e-6) and st["scale"]==[1,1,1]
        keys=("world_instance_id","career_selected_tire","actual_career_file_sha256","career_mode","shots","stage_score")
        def garage(d,label,detail_enabled,controller,exercise):
            page.locator("#canvas").focus();page.keyboard.press("g")
            g=wait('()=>window.__tireChaosStatus?.garage_visible===true && window.__tireChaosStatus?.garage_detail?.actual_studio!==undefined',label+"-garage")
            x=g["garage_detail"];st=x["actual_studio"];expected={k:d[k] for k in keys}
            require(type(x["enabled"]) is bool and x["enabled"] is detail_enabled and x["active"] is False and st["detail"] is False and eye(st),("actual true-scale",x))
            require(("true_center" in x)==detail_enabled and ("detail_center" in x)==detail_enabled and g["controller_menu_active"] is controller,("actual controls",x))
            require(st["tire"]==g["career_selected_tire"] and min(st["viewport"])>0 and {k:g[k] for k in keys}==expected,"actual selected physical size and unmodified gameplay")
            snap(label+"-true")
            if exercise:
                click(x["detail_center"]);q=wait('()=>window.__tireChaosStatus?.garage_detail?.active===true && window.__tireChaosStatus?.garage_detail?.actual_studio?.detail===true',label+"-actual-detail")
                close=q["garage_detail"]["actual_studio"];require("NOT SCALE COMPARABLE" in q["garage_detail"]["label"] and close["camera_position"]!=st["camera_position"] and close["fov"]==st["fov"] and close["scale"]==st["scale"] and {k:q[k] for k in keys}==expected,"actual Detail camera only")
                snap(label+"-detail")
                click(q["garage_detail"]["true_center"]);q=wait('()=>window.__tireChaosStatus?.garage_detail?.active===false && window.__tireChaosStatus?.garage_detail?.actual_studio?.detail===false',label+"-actual-restored")
                require(eye(q["garage_detail"]["actual_studio"]) and {k:q[k] for k in keys}==expected,"actual restored True Scale")
                click(q["garage_detail"]["detail_center"]);wait('()=>window.__tireChaosStatus?.garage_detail?.active===true',label+"-detail-before-close")
                page.locator("#canvas").focus();page.keyboard.press("Escape");wait('()=>window.__tireChaosStatus?.garage_visible===false',label+"-detail-closed")
                page.locator("#canvas").focus();page.keyboard.press("g");q=wait('()=>window.__tireChaosStatus?.garage_visible===true && window.__tireChaosStatus?.garage_detail?.active===false',label+"-reopen-true")
                require(eye(q["garage_detail"]["actual_studio"]) and {k:q[k] for k in keys}==expected,"actual reopen no mutation")
            page.locator("#canvas").focus();page.keyboard.press("Escape");q=wait('()=>window.__tireChaosStatus?.garage_visible===false',label+"-closed")
            require({k:q[k] for k in keys}==expected,"actual keyboard return and no gameplay mutation")
        try:
            d=boot("","default",False);d,prefs=save_off(d);prefs_ok(d,prefs);garage(d,"default",True,False,True)
            for label,query,controller,detail,exercise in (
                ("controller-positive-detail-negative","&controller-menu-review=1&no-garage-detail-view-review=1",True,False,False),
                ("both-positive","&controller-menu-review=1&garage-detail-view-review=1",True,True,True),
                ("both-explicit-negatives","&controller-menu-review=1&no-controller-menu-review=1&garage-detail-view-review=1&no-garage-detail-view-review=1",False,False,False),
                ("unrelated-zero","&unrelated=1&controller-menu-review=0&garage-detail-view-review=0",False,True,False),
                ("clear","",False,True,True)):
                d=boot(query,label,controller);prefs_ok(d,prefs);garage(d,label,detail,controller,exercise)
            bad=[v for v in console if re.search(r"SCRIPT ERROR|Shader error|failed to compile|uncaught runtimeerror|webgl: invalid_operation|webgl: context lost",v,re.I)]
            require(not errors and not bad,(errors,bad))
            print("ACTUAL FULL WEB GUI FLAG MATRIX / SAVED OFF / TRUE SCALE AND DETAIL PASSED; NO PHYSICAL GAMEPAD OR CAREER TERMINAL CLAIM",flush=True)
        except BaseException:
            try:rows["last_observed"]=page.evaluate("window.__tireChaosStatus");snap("failure")
            except Exception:pass
            raise
        finally:
            (args.out/"status.json").write_text(json.dumps(rows,indent=2))
            (args.out/"runtime.log").write_text("\n".join(console+errors))
            browser.close();server.shutdown()
