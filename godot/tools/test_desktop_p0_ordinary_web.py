#!/usr/bin/env python3
"""Ordinary desktop Web P0, actual physical pointer/key only; no JS game writes."""
import argparse, functools, http.server, json, math, pathlib, shutil, tempfile, threading, traceback
from playwright.sync_api import sync_playwright
KEYS=("career_launch_instrument","career_stock_compact_ready","trial_run_hud_review","ring_compact_loft_hud")
p=argparse.ArgumentParser()
p.add_argument("--dist",type=pathlib.Path,required=True)
p.add_argument("--out",type=pathlib.Path,required=True)
a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=False)
html=(a.dist/"index.html").read_text()
assert "const WORLD_PREVIEW_EXPORT = true;" in html
assert "__tireChaosIpadFullQualityProfile" not in html and "__tireChaosTouchProfileRequested" not in html,"ordinary build required"
rows={};console=[];errors=[];gestures=[]
def persist():
    (a.out/"actual.json").write_text(json.dumps({"rows":rows,"gestures":gestures,"errors":errors,"console":console},indent=2))
def require(v,label):
    if not v:raise AssertionError(label)
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp,"tirechaos").symlink_to(a.dist.resolve(),target_is_directory=True)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    url=f"http://127.0.0.1:{server.server_port}/tirechaos/?qa=1"
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=shutil.which("google-chrome") or shutil.which("chromium"),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
        context=browser.new_context(viewport={"width":1600,"height":900},device_scale_factor=1,has_touch=False)
        page=context.new_page()
        page.on("pageerror",lambda e:errors.append(str(e)))
        page.on("console",lambda m:console.append(m.type+": "+m.text))
        def actual():
            return page.evaluate("window.__tireChaosStatus")
        def wait(predicate,label,timeout=180000):
            page.wait_for_function("() => { const s=window.__tireChaosStatus; return !!s && ("+predicate+"); }",timeout=timeout)
            d=actual();rows[label]=d;persist();print(label,d.get("scene"),d.get("state"),d.get("frame"),flush=True);return d
        def qa(d):return d["qa_desktop_p0"]
        def controls(d):return qa(d)["controls"]
        def pos(d,logical):
            x,y=logical;xx,xy,yx,yy,ox,oy=qa(d)["transform"]
            box=page.locator("#canvas").bounding_box()
            backing=page.locator("#canvas").evaluate("(e)=>[e.width,e.height]")
            require(box and min(backing)>0,"actual canvas geometry")
            require(all(math.isfinite(z) for z in [xx,xy,yx,yy,ox,oy]),"finite actual root transform")
            result=(box["x"]+(xx*x+yx*y+ox)*box["width"]/backing[0],box["y"]+(xy*x+yy*y+oy)*box["height"]/backing[1])
            require(box["x"]<=result[0]<box["x"]+box["width"] and box["y"]<=result[1]<box["y"]+box["height"],"actual pointer inside canvas")
            return result
        def hit(d,c,fraction=(.5,.5)):
            require(c["exists"] and c["visible"] and c["fully_visible"] and c.get("enabled",True),"actual original visible enabled control: "+str(c))
            x,y,w,h=c["bounds"];cx,cy,cw,ch=c["clipped"]
            require(w>0 and h>0 and cw>=w-.01 and ch>=h-.01,"unclipped actual hit rectangle")
            u,v=fraction;require(0<u<1 and 0<v<1,"actual interior pointer")
            point=pos(d,(x+w*u,y+h*v));gestures.append({"kind":"pointer","scene":d["scene"],"frame":d["frame"],"target":c["path"],"position":point})
            page.mouse.click(*point)
        def after(d,expression,label,timeout=30000):
            return wait(f"s.frame>{d['frame']} && ({expression})",label,timeout)
        def key(name):
            gestures.append({"kind":"keyboard","key":name})
            page.keyboard.press(name)
        def snap(label):page.screenshot(path=str(a.out/(label+".png")),timeout=120000)
        def boot(label):
            page.goto(url,wait_until="domcontentloaded",timeout=60000)
            page.locator("#play").click(timeout=15000)
            d=wait('s.state==="READY" && !!s.qa_desktop_p0 && !!s.actual_meadow_backend && !!s.experimental_features',label,300000)
            require(d["renderer"]=="gl_compatibility" and d["physics_engine"]=="Jolt Physics" and d["physics_hz"]==120 and not d["physical_units"],"ordinary shipped Web profile")
            require(len(d["experimental_features"])==19,"exact registered feature count")
            return d
        def policy(d,saved,active):
            for k in KEYS:
                f=d["experimental_features"][k]
                require(f["available"] and not f["default_on"] and f["saved"]==saved[k] and f["runtime_effective"]==active[k] and f["pending_restart"]==(saved[k]!=active[k]),f"actual {k} saved/active/latched {f}")
        def menu(d,label):
            hit(d,d["qa_desktop_p0_settings"]["entry"])
            d=after(d,"s.settings_visible && s.settings_tree_paused && s.qa_desktop_p0_settings.experimental.fully_visible",label+"-settings")
            hit(d,d["qa_desktop_p0_settings"]["experimental"])
            return after(d,"s.experimental_page_visible && !!s.qa_desktop_p0_experimental_controls",label+"-experiments")
        def choose(d,k,value):
            # Real wheel in actual scroll rect; never ensure_control_visible or force scroll.
            for direction in (300,-300,300):
                for _ in range(20):
                    c=d.get("qa_desktop_p0_experimental_controls",{}).get(k,{})
                    if c.get("fully_visible"):
                        require(not d["experimental_control_disabled"][k],"real toggle enabled "+k)
                        if d["experimental_features"][k]["saved"]==value:return d
                        hit(d,c)
                        return after(d,"s.experimental_features["+json.dumps(k)+"].saved==="+str(value).lower(),k+"-"+str(value)+"-"+str(d["frame"]))
                    x,y,w,h=d["experimental_layout"]["list"]
                    point=pos(d,(x+w*.5,y+h*.5));page.mouse.move(*point);page.mouse.wheel(0,direction)
                    old=d["frame"];d=wait(f"s.frame>{old} && s.experimental_page_visible","scroll-"+k+"-"+str(old),30000)
            raise AssertionError("real scrolled checkbox never fully visible: "+k)
        def close(d,label):
            key("Escape");d=after(d,"s.settings_visible && !s.experimental_page_visible",label+"-settings")
            key("Escape");return after(d,"!s.settings_visible && !s.settings_tree_paused",label+"-game")
        def hub(d):
            page.locator("#canvas").focus();key("F8")
            return after(d,"s.mode_hub_visible && !!s.qa_desktop_p0_mode_cards","hub-"+str(d["frame"]))
        def card(d,i):
            for _ in range(24):
                c=d["qa_desktop_p0_mode_cards"][str(i)]
                if c.get("fully_visible"):hit(d,c);return
                box=page.locator("#canvas").bounding_box();u,v=d["qa_mode_hub_scroll_center"]
                page.mouse.move(box["x"]+u*box["width"],box["y"]+v*box["height"]);page.mouse.wheel(0,250)
                d=after(d,"s.mode_hub_visible","hub-scroll-"+str(d["frame"]))
            raise AssertionError("actual full card not visible")
        def motion(a,b):
            return math.dist(a["position"],b["position"])
        off=dict.fromkeys(KEYS,False);on=dict.fromkeys(KEYS,True)
        try:
            d=boot("fresh-stock");policy(d,off,off)
            require(not qa(d)["instrument_active"] and not qa(d)["stock_reflow"],"ordinary original stock ownership")
            initial_save=d["actual_career_file_sha256"]
            d=menu(d,"fresh")
            for k in KEYS:d=choose(d,k,True)
            policy(d,on,off)
            require(d["experimental_persistence"]["browser_journal_saved"] and d["experimental_persistence"]["config_matches_preferences"],"actual saved browser/settings config")
            d=close(d,"enabled-pending")
            require(d["actual_career_file_sha256"]==initial_save,"settings-only ordinary career save unchanged")
            d=boot("all-on-reload");policy(d,on,on)
            require(d["actual_career_file_sha256"]==initial_save,"reload saved choices only")
            q=qa(d);c=controls(d);body=q["body"];launch_id=c["launch_button"]["id"];aim_id=c["aim_slider"]["id"];power_id=c["power_slider"]["id"]
            require(body["exists"] and body["frozen"] and q["instrument_active"] and not q["stock_reflow"],"actual instrument owns READY")
            require(q["instrument_bindings"]["angle_original"] and q["instrument_bindings"]["power_original"] and not q["instrument_bindings"]["radial"],"original signed source range bindings")
            hit(d,c["instrument_angle"],(.75,.3));d=after(d,f"s.qa_desktop_p0.controls.aim_slider.range[3]!={c['aim_slider']['range'][3]}","actual-dial-pointer")
            old=controls(d)["aim_slider"]["range"][3];key("ArrowLeft")
            d=after(d,f"s.qa_desktop_p0.controls.aim_slider.range[3]!={old}","actual-dial-keyboard")
            hit(d,controls(d)["instrument_angle"],(.5,.2))
            d=after(d,"Math.abs(s.qa_desktop_p0.controls.aim_slider.range[3])<=1","actual-neutral-direction")
            hit(d,controls(d)["instrument_power"],(.65,.5))
            d=after(d,"s.qa_desktop_p0.controls.power_slider.range[3]>s.qa_desktop_p0.controls.power_slider.range[0]","actual-meter-pointer")
            require(qa(d)["body"]["frozen"] and qa(d)["body"]["id"]==body["id"] and d["state"]=="READY" and d["stage_score"]==0 and motion(body,qa(d)["body"])<.001,"real setting only, no automatic shot")
            require(controls(d)["launch_button"]["id"]==launch_id and controls(d)["aim_slider"]["id"]==aim_id and controls(d)["power_slider"]["id"]==power_id,"same original authoritative instances")
            snap("01-career-instrument-ready")
            hit(d,controls(d)["launch_button"])
            d=after(d,'s.state==="RUNNING" && s.qa_desktop_p0.body.exists && !s.qa_desktop_p0.body.frozen && s.tire_speed>0.1',"career-real-launch")
            require(qa(d)["body"]["id"]==body["id"],"same physical tire after original button")
            d=wait('s.state==="RUNNING" && s.tire_position && Math.hypot(s.tire_position[0]-('+json.dumps(body["position"][0],allow_nan=False)+'),s.tire_position[2]-('+json.dumps(body["position"][2],allow_nan=False)+'))>1',"career-real-body-motion",120000)
            snap("02-career-actual-run")
            d=hub(d);card(d,7)
            d=wait('s.scene==="res://scenes/ring_toss.tscn" && s.qa_desktop_p0.state===0 && s.qa_desktop_p0.controls.timing_set_button.fully_visible',"ring-ready")
            # Narrow CSS is not synonymous with a narrow logical viewport.
            page.set_viewport_size({"width":800,"height":450})
            d=after(d,'s.qa_desktop_p0.state===0 && s.qa_desktop_p0.viewport[2]===800 && s.qa_desktop_p0.viewport[3]===450 && s.qa_desktop_p0.ring_reflow===true',"ring-resize")
            q=qa(d);v=q["viewport"]
            rows["ring-logical-narrow-qualified"]=(v[2]<900 and q["ring_reflow"]);persist()
            require(q["ring_reflow"]==(v[2]<900),"actual Ring reflow follows logical viewport")
            if v[2]<900:require(v[2]>=800 and v[3]>=400,"supported running rail logical viewport")
            require(q["shot"]==0 and q["aim"]==0 and q["power"]==q["timing_ranges"]["power_min"],"natural minimal-power Ring starts unlaunched")
            initial=q["pitch"]
            hit(d,controls(d)["timing_loft_plus"]);d=after(d,f"s.qa_desktop_p0.pitch==={initial+1}","ring-loft-plus")
            hit(d,controls(d)["timing_loft_minus"]);d=after(d,f"s.qa_desktop_p0.pitch==={initial}","ring-loft-minus")
            for _ in range(50):
                if qa(d)["pitch"]==55:break
                direction="timing_loft_plus" if qa(d)["pitch"]<55 else "timing_loft_minus"
                goal=qa(d)["pitch"]+(1 if direction.endswith("plus") else -1)
                hit(d,controls(d)[direction]);d=after(d,f"s.qa_desktop_p0.pitch==={goal}","ring-loft-step-"+str(d["frame"]))
            require(qa(d)["pitch"]==55 and qa(d)["shot"]==0,"actual legal loft55 before launch")
            c=controls(d)["timing_power_meter"];r=qa(d)["timing_ranges"];w=c["bounds"][2]
            fraction=(5+(10.75-r["power_min"])/(r["power_max"]-r["power_min"])*(w-10))/w
            hit(d,c,(fraction,.5))
            d=after(d,"Math.abs(s.qa_desktop_p0.power-10.75)<.01 && s.qa_desktop_p0.shot===0","ring-real-power")
            snap("03-ring-loft-ready")
            hit(d,controls(d)["timing_set_button"])
            d=after(d,"s.qa_desktop_p0.state===1 && s.qa_desktop_p0.shot===1 && s.qa_desktop_p0.body.exists && s.qa_desktop_p0.trial_rail_active","ring-actual-flight")
            require(qa(d)["trial_rail"]["input_ignored"] and controls(d)["trial_rail"]["fully_visible"],"actual read-only telemetry rail visible")
            old=qa(d)["camera_choice"];key("C")
            d=after(d,f"s.qa_desktop_p0.camera_choice!=={old} && s.qa_desktop_p0.trial_rail_active","ring-real-camera")
            expected=("SKATE CAM","FORMATION","CHASE")[qa(d)["camera_choice"]]
            require(expected in qa(d)["trial_rail"]["camera"],"actual rail label matches manual camera")
            snap("04-ring-live-rail")
            d=wait("s.qa_desktop_p0.state===2 && !!s.qa_desktop_p0.last_result","ring-actual-result",180000)
            res=qa(d)["last_result"]
            require(res.get("landed") and res.get("distance",999)<.2 and res.get("combo")==1 and res.get("points")==100 and qa(d)["score"]==100,"actual natural once-only Ring encirclement; no synthetic points")
            d=hub(d);require(d["mode_hub_visible"],"actual public navigation returns")
            # Reload same origin, no storage mutation. Set instrument OFF alone then compact ON.
            page.set_viewport_size({"width":1600,"height":900})
            d=boot("before-disable-instrument");policy(d,on,on)
            d=menu(d,"disable-instrument");d=choose(d,KEYS[0],False)
            partial=dict(on);partial[KEYS[0]]=False;policy(d,partial,on)
            d=close(d,"instrument-off-pending")
            d=boot("instrument-off-compact-stock");policy(d,partial,partial)
            require(not qa(d)["instrument_active"],"saved OFF instrument remains OFF")
            page.set_viewport_size({"width":960,"height":540});d=after(d,'s.state==="READY" && s.qa_desktop_p0.viewport[2]===960 && s.qa_desktop_p0.viewport[3]===540 && s.qa_desktop_p0.stock_reflow===true',"compact-stock-resize")
            rows["compact-logical-qualified"]=(qa(d)["viewport"][2]<1160 and qa(d)["stock_reflow"]);persist()
            if qa(d)["viewport"][2]<1160:
                require(qa(d)["stock_reflow"],"actual stock compact ownership")
                for k in ("aim_slider","power_slider","launch_button"):require(controls(d)[k]["fully_visible"],"original compact control "+k)
            snap("05-stock-compact")
            page.set_viewport_size({"width":1600,"height":900});d=after(d,'s.state==="READY" && s.qa_desktop_p0.viewport[2]===1600 && s.qa_desktop_p0.viewport[3]===900 && s.qa_desktop_p0.stock_reflow===false',"stock-wide-restored")
            d=menu(d,"disable-rest")
            for k in KEYS[1:]:d=choose(d,k,False)
            policy(d,off,partial);d=close(d,"all-off-pending")
            d=boot("all-off-reload");policy(d,off,off)
            require(not qa(d)["instrument_active"] and not qa(d)["stock_reflow"],"all saved OFF ordinary controls")
            require(not errors and not any(any(t in x.lower() for t in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost")) for x in console),"actual engine/browser no errors")
            require(rows["ring-logical-narrow-qualified"] and rows["compact-logical-qualified"],"ordinary shipped logical resize did not reach strict narrow layouts; keep unqualified")
            print("ACTUAL ORDINARY WEB P0 PRIMARY GREEN",flush=True)
        except Exception as e:
            errors.append(traceback.format_exc());print("ACTUAL ORDINARY WEB P0 PRIMARY RED",str(e),flush=True)
            try:snap("failure")
            except Exception:pass
            raise
        finally:
            persist();browser.close();server.shutdown()
