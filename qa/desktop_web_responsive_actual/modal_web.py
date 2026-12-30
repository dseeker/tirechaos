#!/usr/bin/env python3
"""Actual ordinary Web viewport modal/backing QA only; no JS game writes."""
import argparse, functools, http.server, json, math, pathlib, shutil, tempfile, threading, traceback
from playwright.sync_api import sync_playwright
from PIL import Image
KEYS=("career_launch_instrument","career_stock_compact_ready","trial_run_hud_review","ring_compact_loft_hud")
p=argparse.ArgumentParser()
p.add_argument("--dist",type=pathlib.Path,required=True)
p.add_argument("--out",type=pathlib.Path,required=True)
p.add_argument("--dpr",type=int,choices=(1,2),required=True)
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
    url=f"http://127.0.0.1:{server.server_port}/tirechaos/?qa=1&viewportqa=1"
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=shutil.which("google-chrome") or shutil.which("chromium"),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
        context=browser.new_context(viewport={"width":1600,"height":900},device_scale_factor=a.dpr,has_touch=False)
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
        quality=None
        def geometry(w,h,logical,owner,active,label,picture=True):
            physical=[w*a.dpr,h*a.dpr]
            predicate=f"!!s.qa_ordinary_viewport && s.qa_ordinary_viewport.logical[0]==={logical[0]} && s.qa_ordinary_viewport.logical[1]==={logical[1]} && s.qa_ordinary_viewport.backing[0]==={physical[0]} && s.qa_ordinary_viewport.backing[1]==={physical[1]} && s.qa_ordinary_viewport.readback_epoch===s.qa_ordinary_viewport.epoch"
            d=wait(predicate,label,180000);v=d["qa_ordinary_viewport"]
            box=page.locator("#canvas").bounding_box();canvas=page.locator("#canvas").evaluate("(e)=>[e.width,e.height]")
            require(v["logical"]==logical and v["config_size"]==logical and v["mode"]==1 and v["aspect"]==1,"actual expected same-aspect layout")
            require(v["owner_exists"]==owner and v["owner_active"]==active and not v["owner_blocked"],"actual single owner and no foreign contention")
            require(canvas==physical and v["backing"]==physical and v["render_image"]==physical and v["ratio"]==a.dpr and page.evaluate("window.devicePixelRatio")==a.dpr,"actual physical backing and render target unchanged")
            require(abs(box["width"]-w)<1 and abs(box["height"]-h)<1,"actual CSS bounds")
            require((d["renderer"],d["settings_quality"],d["render_scale"],d["render_msaa"],d["render_taa"])==quality and v["scale_3d"]==quality[2],"actual original quality renderer and 3D scale preserved")
            rows[label+"-physical"]={"canvas":canvas,"box":box,"css":[w,h],"expected_image":physical,"dpr":a.dpr}
            if picture:
                path=a.out/(label+".png");page.screenshot(path=str(path),timeout=120000)
                with Image.open(path) as im:im.load();require(im.size==tuple(physical),"actual full DPR screenshot")
            persist();return d
        def resize(w,h,logical,owner,active,label):
            page.set_viewport_size({"width":w,"height":h})
            return geometry(w,h,logical,owner,active,label)
        def career_same(first,second):
            a0=qa(first);b0=qa(second)
            require(first["world_instance_id"]==second["world_instance_id"] and a0["scene_id"]==b0["scene_id"] and a0["body"]["id"]==b0["body"]["id"] and a0["body"]["frozen"] and b0["body"]["frozen"] and first["state"]==second["state"]=="READY" and first["shots"]==second["shots"] and first["stage_score"]==second["stage_score"] and first["actual_career_file_sha256"]==second["actual_career_file_sha256"],"actual same career scene/tire/run/save after modal")
            for k in ("aim_slider","power_slider","launch_button"):require(a0["controls"][k]["id"]==b0["controls"][k]["id"],"same original control "+k)
        try:
            d=boot("fresh-stock");policy(d,off,off);quality=(d["renderer"],d["settings_quality"],d["render_scale"],d["render_msaa"],d["render_taa"])
            d=resize(800,450,[1600,900],False,False,"fresh-off-css800")
            d=resize(960,540,[1600,900],False,False,"fresh-off-css960")
            d=resize(1600,900,[1600,900],False,False,"fresh-off-wide")
            d=menu(d,"enable")
            for k in KEYS:d=choose(d,k,True)
            policy(d,on,off);d=close(d,"enabled-pending")
            d=boot("enabled-reload");policy(d,on,on)
            d=resize(800,450,[800,450],True,True,"career-responsive-800")
            require(qa(d)["instrument_active"] and controls(d)["launch_button"]["fully_visible"] and controls(d)["instrument_angle"]["fully_visible"] and controls(d)["instrument_power"]["fully_visible"],"actual narrow instrument original controls")
            career=d
            hit(d,d["qa_desktop_p0_settings"]["entry"]);d=after(d,"s.settings_visible && s.settings_tree_paused","career-settings-open")
            d=geometry(800,450,[1600,900],True,False,"career-settings-stock")
            key("Escape");d=after(d,"!s.settings_visible && !s.settings_tree_paused","career-settings-return")
            d=geometry(800,450,[800,450],True,True,"career-settings-responsive-restored");career_same(career,d)
            page.locator("#canvas").focus();key("g");d=after(d,"s.garage_visible || s.career_garage_visible","career-garage-open")
            d=geometry(800,450,[1600,900],True,False,"career-garage-stock")
            key("Escape");d=after(d,'!s.garage_visible && !s.career_garage_visible && s.state==="READY"',"career-garage-return")
            d=geometry(800,450,[800,450],True,True,"career-garage-responsive-restored");career_same(career,d)
            d=hub(d);d=geometry(800,450,[1600,900],True,False,"actual-hub-stock")
            card(d,7);d=wait('s.scene==="res://scenes/ring_toss.tscn" && s.qa_desktop_p0.state===0',"ring-ready")
            d=geometry(800,450,[800,450],True,True,"ring-responsive-800")
            require(qa(d)["ring_reflow"] and controls(d)["timing_set_button"]["fully_visible"] and controls(d)["timing_loft_plus"]["fully_visible"],"actual Ring narrow controls")
            ring_id=qa(d)["scene_id"];ring_body=qa(d)["body"]
            hit(d,d["qa_desktop_p0_settings"]["entry"]);d=after(d,"s.settings_visible && s.settings_tree_paused","ring-settings-open")
            d=geometry(800,450,[1600,900],True,False,"ring-settings-stock")
            key("Escape");d=after(d,"!s.settings_visible && !s.settings_tree_paused","ring-settings-return")
            d=geometry(800,450,[800,450],True,True,"ring-settings-responsive-restored")
            require(qa(d)["scene_id"]==ring_id and qa(d)["body"]==ring_body and qa(d)["state"]==0 and qa(d)["shot"]==0,"actual same Ring scene, body, no auto shot after modal")
            d=resize(960,540,[960,540],True,True,"ring-responsive-960")
            require(not qa(d)["ring_reflow"],"actual original Ring breakpoint 900")
            d=resize(1600,900,[1600,900],True,False,"ring-wide-restored")
            d=resize(800,450,[800,450],True,True,"ring-narrow-again")
            d=hub(d);d=geometry(800,450,[1600,900],True,False,"ring-hub-stock")
            card(d,2);d=wait('s.scene==="res://scenes/tire_bowling.tscn" && !!s.qa_desktop_p0',"bowling-ready")
            d=geometry(800,450,[1600,900],True,False,"nonparticipant-bowling-stock")
            page.set_viewport_size({"width":1600,"height":900})
            d=boot("before-disable");policy(d,on,on)
            d=menu(d,"disable-instrument");d=choose(d,KEYS[0],False)
            partial=dict(on);partial[KEYS[0]]=False;policy(d,partial,on);d=close(d,"instrument-off-pending")
            d=boot("stock-compact-reload");policy(d,partial,partial)
            d=resize(960,540,[960,540],True,True,"stock-compact-960")
            require(not qa(d)["instrument_active"] and qa(d)["stock_reflow"] and all(controls(d)[k]["fully_visible"] for k in ("aim_slider","power_slider","launch_button")),"actual original stock compact controls")
            stock=d
            hit(d,d["qa_desktop_p0_settings"]["entry"]);d=after(d,"s.settings_visible && s.settings_tree_paused","stock-settings-open")
            d=geometry(960,540,[1600,900],True,False,"stock-settings-baseline")
            key("Escape");d=after(d,"!s.settings_visible && !s.settings_tree_paused","stock-settings-return")
            d=geometry(960,540,[960,540],True,True,"stock-settings-responsive-restored");career_same(stock,d)
            d=resize(1600,900,[1600,900],True,False,"stock-wide-restored")
            d=menu(d,"disable-rest")
            for k in KEYS[1:]:d=choose(d,k,False)
            policy(d,off,partial);d=close(d,"off-pending")
            d=boot("saved-off-reload");policy(d,off,off)
            d=resize(800,450,[1600,900],False,False,"saved-off-stock-800")
            d=resize(1600,900,[1600,900],False,False,"saved-off-wide")
            d=menu(d,"trial-only");d=choose(d,KEYS[2],True)
            trial_only=dict(off);trial_only[KEYS[2]]=True;policy(d,trial_only,off);d=close(d,"trial-only-pending")
            d=boot("trial-only-reload");policy(d,trial_only,trial_only)
            d=resize(800,450,[1600,900],False,False,"trial-only-no-viewport-owner")
            d=resize(1600,900,[1600,900],False,False,"trial-only-wide")
            d=menu(d,"trial-off");d=choose(d,KEYS[2],False);d=close(d,"trial-off-pending")
            d=boot("final-off-reload");policy(d,off,off)
            d=resize(800,450,[1600,900],False,False,"final-off-stock-800")
            require(not errors and not any(any(t in x.lower() for t in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost")) for x in console),"actual no engine/browser errors")
            print("ACTUAL ORDINARY WEB VIEWPORT MODALS GREEN",flush=True)
        except Exception as e:
            errors.append(traceback.format_exc());print("ACTUAL ORDINARY WEB VIEWPORT MODALS RED",str(e),flush=True)
            try:
                rows["last_actual_status"]=actual();snap("failure")
            except Exception:pass
            raise
        finally:
            persist();browser.close();server.shutdown()
