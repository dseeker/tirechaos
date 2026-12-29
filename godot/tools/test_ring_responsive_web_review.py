#!/usr/bin/env python3
"""Actual packaged Web Ring responsive diagnostic; real mouse/keyboard only.

Records CSS canvas and actual Godot logical sizes independently; a fixed logical
canvas at a narrow CSS size is NOT proof that the narrow engine reflow fired.
No JavaScript writes to game or storage, no release gate edits.
"""
import argparse, functools, hashlib, http.server, json, pathlib, shutil, tempfile, threading, math
from playwright.sync_api import sync_playwright
KEY="ring_compact_loft_hud"
p=argparse.ArgumentParser(description=__doc__);p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
a.out.mkdir(); rows={};errors=[];console=[];shots=[];layout_results=[]
assert "const WORLD_PREVIEW_EXPORT = true;" in (a.dist/"index.html").read_text()
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp,"tirechaos").symlink_to(a.dist.resolve(),target_is_directory=True)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
    threading.Thread(target=server.serve_forever,daemon=True).start();base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=shutil.which("google-chrome") or shutil.which("chromium"),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
        context=browser.new_context(viewport={"width":960,"height":540},device_scale_factor=1)
        page=context.new_page();page.on("pageerror",lambda e: errors.append(str(e)));page.on("console",lambda m: console.append(m.type+": "+m.text))
        def status(): return page.evaluate("window.__tireChaosStatus")
        def wait(predicate,label):
            page.wait_for_function(predicate,timeout=180000)
            d=status();rows[label]=d;return d
        def box():
            r=page.locator("#canvas").bounding_box();assert r and r["width"]>0 and r["height"]>0
            return r
        def click(point):
            r=box();u,v=point;assert 0<u<1 and 0<v<1,point
            page.mouse.click(r["x"]+u*r["width"],r["y"]+v*r["height"])
        def snap(label, d):
            from PIL import Image, ImageStat
            path=a.out/(label+".png");page.screenshot(path=str(path),timeout=120000)
            with Image.open(path) as im: im.verify()
            with Image.open(path) as im:
                im.load();assert im.size==(page.viewport_size["width"],page.viewport_size["height"])
                assert max(ImageStat.Stat(im.convert("RGB")).stddev)>2
            shots.append({"file":path.name,"sha256":hashlib.sha256(path.read_bytes()).hexdigest(),"css_viewport":page.viewport_size,"css_canvas":box(),"logical":d.get("qa_ring_layout",{}).get("viewport"),"game_frame":d["frame"]})
        def boot(label):
            page.set_viewport_size({"width":960,"height":540})
            page.goto(base+"?qa=1",wait_until="domcontentloaded",timeout=60000);page.locator("#play").click(timeout=15000)
            d=wait('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.experimental_features',label)
            assert d["renderer"]=="gl_compatibility" and d["physics_engine"]=="Jolt Physics" and d["physics_hz"]==120
            return d
        def change_saved(d,value,label):
            click(d["settings_button_center"])
            s=wait('()=>window.__tireChaosStatus?.settings_visible && !!window.__tireChaosStatus?.settings_experimental_button_center',label+"-settings")
            click(s["settings_experimental_button_center"])
            s=wait('()=>window.__tireChaosStatus?.experimental_page_visible && !!window.__tireChaosStatus?.experimental_feature_centers',label+"-experiments")
            for _ in range(14):
                if KEY in s.get("experimental_feature_centers",{}):break
                r=s["experimental_layout"]["list"];v=s["experimental_layout"]["viewport"];c=box()
                page.mouse.move(c["x"]+(r[0]+r[2]/2)/v[0]*c["width"],c["y"]+(r[1]+r[3]/2)/v[1]*c["height"])
                page.mouse.wheel(0,320);page.wait_for_timeout(700);s=status()
            assert KEY in s["experimental_feature_centers"] and not s["experimental_control_disabled"][KEY]
            old=s["experimental_features"][KEY];assert old["saved"] is not value
            click(s["experimental_feature_centers"][KEY])
            d=wait(f'()=>window.__tireChaosStatus?.experimental_features?.{KEY}?.saved==={str(value).lower()}',label+"-saved")
            now=d["experimental_features"][KEY]
            assert now["runtime_effective"] is old["runtime_effective"] and now["pending_restart"]
            assert d["experimental_persistence"]["browser_journal_saved"] and d["experimental_persistence"]["config_matches_preferences"]
            snap(label+"-pending-restart",d)
        def ring(label):
            page.locator("#canvas").focus();page.keyboard.press("F8")
            d=wait('()=>window.__tireChaosStatus?.mode_hub_visible && !!window.__tireChaosStatus?.qa_mode_hub_scroll_center',label+"-hub")
            for _ in range(15):
                if "qa_ring_card_center" in d:break
                r=box();u,v=d["qa_mode_hub_scroll_center"]
                page.mouse.move(r["x"]+u*r["width"],r["y"]+v*r["height"]);page.mouse.wheel(0,270);page.wait_for_timeout(700);d=status()
            assert "qa_ring_card_center" in d
            click(d["qa_ring_card_center"])
            return wait('()=>window.__tireChaosStatus?.scene?.endsWith("ring_toss.tscn") && window.__tireChaosStatus?.qa_ring_layout?.state===0',label+"-ring")
        def ready(label):
            return wait('()=>window.__tireChaosStatus?.qa_ring_layout?.state===0 && window.__tireChaosStatus?.qa_ring_layout?.shot===0',label)
        def resize(size,label):
            previous=status()["frame"];page.set_viewport_size({"width":size[0],"height":size[1]})
            page.wait_for_timeout(500)
            d=wait(f'()=>window.__tireChaosStatus?.frame>{previous+2} && window.__tireChaosStatus?.qa_ring_layout?.state===0',label)
            assert page.viewport_size=={"width":size[0],"height":size[1]}
            return d
        def geometry(d,expected,label):
            q=d["qa_ring_layout"];w,h=q["viewport"];c=box()
            assert q["reflow"] is (expected and w<900)
            # Actual CSS target sizes recorded, never confused with logic pixels.
            sizes={k:[v["rect"][2]*c["width"]/w,v["rect"][3]*c["height"]/h] for k,v in q["controls"].items()}
            layout_results.append({"label":label,"physical_css_canvas":c,"logical_viewport":[w,h],"target_css_sizes":sizes,"narrow_logical_proven":bool(q["reflow"]),"in_bounds":q["inside"],"overlap":not q["no_overlap"]})
            snap(label,d)
            if not expected and w<900:
                assert not q["inside"] # inherited baseline remains RED, no hidden click
                return False
            assert q["inside"] and q["no_overlap"] and q["menu_clear"]
            if q["reflow"]:
                assert q["header_clear"] and q["dock"][3]<=h*.64
                for name in ("offset_minus","offset_plus","loft_input","loft_minus","loft_plus","manual_launch","power"):
                    r=q["controls"][name]["rect"];assert min(r[2:])>=44,(name,r)
            return True
        def control(d,name):
            q=d["qa_ring_layout"];c=q["controls"][name];assert c["fits"]
            click(c["center"])
        def select_and_launch(d,size,expected,label):
            q=d["qa_ring_layout"];before=q["career_save_sha256"];assert q["shot"]==q["score"]==q["aim"]==q["offset"]==0 and q["power"]==q["power_min"]
            initial=q["loft"]
            control(d,"loft_plus");d=wait(f'()=>window.__tireChaosStatus?.qa_ring_layout?.loft==={initial+1}',label+"-loft-plus")
            control(d,"loft_minus");d=wait(f'()=>window.__tireChaosStatus?.qa_ring_layout?.loft==={initial}',label+"-loft-minus")
            control(d,"offset_plus");d=wait('()=>window.__tireChaosStatus?.qa_ring_layout?.offset>0',label+"-offset-plus")
            control(d,"offset_minus");d=wait('()=>Math.abs(window.__tireChaosStatus?.qa_ring_layout?.offset)<.001',label+"-offset-minus")
            # Actual pointer presses only; no programmatic scene, power or body mutations.
            for loft in range(int(initial),55):
                control(d,"loft_plus");d=wait(f'()=>window.__tireChaosStatus?.qa_ring_layout?.loft==={loft+1}',label+f"-loft-{loft+1}")
            q=d["qa_ring_layout"];r=q["controls"]["power"]["rect"];w,h=q["viewport"];f=(10.75-q["power_min"])/(q["power_max"]-q["power_min"])
            click([(r[0]+5+f*(r[2]-10))/w,(r[1]+r[3]/2)/h])
            d=wait('()=>Math.abs(window.__tireChaosStatus?.qa_ring_layout?.power-10.75)<.01 && window.__tireChaosStatus?.qa_ring_layout?.shot===0',label+"-power")
            if expected and d["qa_ring_layout"]["reflow"]:
                control(d,"loft_minus");d=wait('()=>window.__tireChaosStatus?.qa_ring_layout?.loft===54',label+"-focus-minus")
                control(d,"loft_plus");d=wait('()=>window.__tireChaosStatus?.qa_ring_layout?.loft===55 && window.__tireChaosStatus?.qa_ring_layout?.focus==="loft_plus"',label+"-focus-plus")
                d=resize((960,540),label+"-wide")
                geometry(d,expected,label+"-wide-frame")
                assert d["qa_ring_layout"]["focus"]=="loft_plus" and d["qa_ring_layout"]["loft"]==55 and abs(d["qa_ring_layout"]["power"]-10.75)<.01
                d=resize(size,label+"-restored")
                geometry(d,expected,label+"-restored-frame")
                assert d["qa_ring_layout"]["focus"]=="loft_plus" and d["qa_ring_layout"]["loft"]==55 and abs(d["qa_ring_layout"]["power"]-10.75)<.01
            control(d,"manual_launch")
            end=wait('()=>window.__tireChaosStatus?.qa_ring_layout?.state===2 && window.__tireChaosStatus?.qa_ring_layout?.shot===1',label+"-result")
            q=end["qa_ring_layout"];r=q["result"]
            assert q["next_visible"] and q["career_save_sha256"]==before and q["score"]==r["score"]==r["points"]==100 and r["landed"] and r["distance"]<.20
            snap(label+"-result-frame",end)
        def matrix(expected,label):
            d=ring(label)
            for size in ((720,400),(800,450),(960,540)):
                key=label+f"-{size[0]}x{size[1]}"
                page.locator("#canvas").focus();page.keyboard.press("r");ready(key+"-reset")
                d=resize(size,key+"-resize")
                if geometry(d,expected,key+"-aim"):select_and_launch(d,size,expected,key)
        try:
            d=boot("fresh-default");assert d["experimental_features"][KEY]["runtime_effective"] is False
            matrix(False,"stock")
            d=boot("before-enable");change_saved(d,True,"enable")
            d=boot("saved-on-restart");assert d["experimental_features"][KEY]["runtime_effective"] and not d["experimental_features"][KEY]["pending_restart"]
            matrix(True,"positive")
            d=boot("before-disable");change_saved(d,False,"disable")
            d=boot("saved-off-restart");assert d["experimental_features"][KEY]["runtime_effective"] is False and not d["experimental_features"][KEY]["pending_restart"]
            # OFF persistence is an actual separate restart; one narrow control
            # row verifies reflow remains absent. Native tests explicit CLI neg.
            ring("saved-off");d=resize((720,400),"saved-off-narrow");geometry(d,False,"saved-off-aim")
            invalid=[x for x in console if any(k in x.lower() for k in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
            assert not errors and not invalid,(errors,invalid)
        finally:
            (a.out/"actual-web-responsive.json").write_text(json.dumps({"rows":rows,"layout_results":layout_results,"screenshots":shots,"page_errors":errors,"narrow_reflow_observed":any(x["narrow_logical_proven"] for x in layout_results),"editorial_accepted":False},indent=2))
            (a.out/"browser-console.log").write_text("\n".join(console));browser.close();server.shutdown()
