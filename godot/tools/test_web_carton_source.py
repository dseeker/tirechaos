#!/usr/bin/env python3
"""Actual exported game in browser; same PCK, two QA-only HTML arg arms.
Public pointer/keyboard only; read-only existing ?qa status. Exact physical
parity is separately proven at fixed native/GL timestep, not claimed here.
"""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib
import numpy as np
from PIL import Image
from playwright.sync_api import sync_playwright
ap=argparse.ArgumentParser()
ap.add_argument("--dist",type=pathlib.Path,required=True)
ap.add_argument("--out",type=pathlib.Path,required=True)
ap.add_argument("--chromium",default=shutil.which("google-chrome") or shutil.which("chromium"))
ap.add_argument("--timeout",type=int,default=600)
a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
original=(a.dist/"index.html").read_text()
assert original.count("const WORLD_PREVIEW_EXPORT = true;")==1
needle='[...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]'
assert original.count(needle)==1
pck_sha=hashlib.sha256((a.dist/"index.pck").read_bytes()).hexdigest()
summary={}
def visual(path):
    im=np.asarray(Image.open(path).convert("RGB"))
    h,w=im.shape[:2];roi=im[int(.33*h):int(.90*h),int(.12*w):int(.88*w)]
    fraction=float(np.mean(np.min(roi,axis=2)>245))
    assert fraction<.50,("white-clipped physical Web scene",path.name,fraction)
    return {"white_clip_fraction":fraction,"resolution":[w,h]}
with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp)
    for arm in ("baseline","candidate"):
        world=root/arm;world.mkdir()
        for f in a.dist.iterdir():
            if f.name!="index.html":(world/f.name).symlink_to(f.resolve())
        flags=['"--real-carton-material"'] if arm=="candidate" else []
        html=original.replace(needle,needle[:-1]+", "+", ".join(flags)+"]") if flags else original
        (world/"index.html").write_text(html)
    handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),handler)
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for arm in ("baseline","candidate"):
                out=a.out/arm;out.mkdir(exist_ok=True)
                page=browser.new_page(viewport={"width":1280,"height":720},device_scale_factor=1)
                events=[];errors=[]
                page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"))
                page.on("pageerror",lambda error:errors.append(str(error)))
                page.on("requestfailed",lambda req:errors.append(f"{req.url}: {req.failure}"))
                def wait(expr,label):
                    page.wait_for_function(expr,timeout=min(a.timeout,180 if label in ('actual_highland_source','actual_highland_crate_impact','ready') else 100)*1000)
                    d=page.evaluate("window.__tireChaosStatus")
                    print(arm,label,json.dumps(d),flush=True);return d
                base=f"http://127.0.0.1:{server.server_port}/{arm}/"
                try:
                    page.goto(base+"?qa=1",wait_until="domcontentloaded",timeout=60000)
                    page.locator("#play").click(timeout=15000)
                    ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0',"ready")
                    assert ready["renderer"]=="gl_compatibility" and ready["physical_units"] is False
                    ready_path=out/"01-ready.png";page.screenshot(path=str(ready_path),timeout=120000)
                    partial={"ready":ready,"ready_visual":visual(ready_path)}
                    def clickbox(d,key,offx=0.):
                        p=d[key];rect=page.locator("#canvas").bounding_box()
                        u=p[0]+offx*(p[2] if len(p)>2 else 0.);v=p[1]
                        assert 0<u<1 and 0<v<1,(key,p)
                        page.mouse.click(rect["x"]+u*rect["width"],rect["y"]+v*rect["height"])
                    def pick_option(d,prefix,target):
                        clickbox(d,prefix+"_picker")
                        cur=wait('()=>window.__tireChaosStatus?.'+prefix+'_popup===true && !!window.__tireChaosStatus?.qa_explore_choice_rows',"option_open_"+prefix)
                        for i in range(10):
                            row=cur["qa_explore_choice_rows"][target]
                            scroll=cur["qa_explore_choices_scroll"]
                            if scroll[1]-scroll[3]*.5+row[3]*.5<=row[1]<=scroll[1]+scroll[3]*.5-row[3]*.5:break
                            rect=page.locator("#canvas").bounding_box()
                            page.mouse.move(rect["x"]+scroll[0]*rect["width"],rect["y"]+scroll[1]*rect["height"])
                            page.mouse.wheel(0,430 if row[1]>scroll[1] else -430)
                            cur=wait('()=>window.__tireChaosStatus?.qa_explore_choice_rows?.['+str(target)+']?.[1]!=='+str(row[1]),"choice_scroll_"+prefix+"_"+str(i))
                        cur["qa_actual_choice"]=cur["qa_explore_choice_rows"][target]
                        clickbox(cur,"qa_actual_choice")
                        return wait('()=>window.__tireChaosStatus?.'+prefix+'==='+str(target),"option_applied_"+prefix)
                    page.locator("#canvas").focus();page.keyboard.press("F8")
                    mode=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && !!window.__tireChaosStatus?.qa_free_explore_card',"mode_hub")
                    for i in range(5):
                        p=mode["qa_free_explore_card"]
                        if .06<p[0]<.94 and .10<p[1]<.90:break
                        rect=page.locator("#canvas").bounding_box()
                        page.mouse.move(rect["x"]+rect["width"]*.65,rect["y"]+rect["height"]*.68)
                        page.mouse.wheel(0,420 if p[1]>.8 else -420)
                        mode=wait('()=>window.__tireChaosStatus?.qa_free_explore_card?.[1]!=='+str(p[1]),"explore_scroll_"+str(i))
                    clickbox(mode,"qa_free_explore_card")
                    explore=wait('()=>window.__tireChaosStatus?.qa_exploring===true && window.__tireChaosStatus?.state==="READY"',"explore_ready")
                    if not explore["qa_explore_map_visible"]:clickbox(explore,"qa_explore_toolbar")
                    map_state=wait('()=>window.__tireChaosStatus?.qa_explore_map_visible===true',"map_open")
                    map_state=pick_option(map_state,"qa_explore_stage",1)
                    clickbox(map_state,"qa_explore_stage_load")
                    highland=wait('()=>window.__tireChaosStatus?.qa_exploring===true && window.__tireChaosStatus?.biome===1 && window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.qa_actual_source_carton',"actual_highland_source")
                    target=highland["qa_actual_source_carton"]
                    assert target["id"]=="B1-SITE-00" and not target["broken"],target
                    tx,ty,tz=target["position"];qx=round(tx-4.);qz=round(tz)
                    if not highland["qa_explore_map_visible"]:clickbox(highland,"qa_explore_toolbar")
                    map_state=wait('()=>window.__tireChaosStatus?.qa_explore_map_visible===true',"highland_map_open")
                    map_state=pick_option(map_state,"qa_explore_tire",6)
                    for key,value,index in [("qa_explore_x_edit",qx,0),("qa_explore_z_edit",qz,1)]:
                        clickbox(map_state,key);page.keyboard.press("Control+a");page.keyboard.type(str(value),delay=40);page.keyboard.press("Enter")
                        map_state=wait('()=>Math.abs(window.__tireChaosStatus?.qa_explore_selected?.['+str(index)+']-('+str(value)+'))<0.6',"placement_edit_"+str(index))
                    assert map_state["qa_explore_confirm_enabled"],map_state
                    clickbox(map_state,"qa_explore_confirm")
                    placed=wait('()=>window.__tireChaosStatus?.qa_explore_map_visible===false && window.__tireChaosStatus?.career_selected_tire==="suv" && Math.abs(window.__tireChaosStatus?.tire_position?.[0]-('+str(qx)+'))<0.5 && Math.abs(window.__tireChaosStatus?.tire_position?.[2]-('+str(qz)+'))<0.5',"actual_confirmed_legal_placement")
                    assert target["source"] is (arm=="candidate") and target["mass"]>.179 and target["mass"]<.181
                    assert target["maps"]==([True]*4 if arm=="candidate" else [])
                    near_path=out/"02-legal-close-ready.png";page.screenshot(path=str(near_path),timeout=120000)
                    # Source target is directly east of the legal seat. Set real UI
                    # aim/power slider via pointer. For a regional radial aim,
                    # east corresponds to 90; otherwise 0.
                    amin,amax=placed["qa_aim_range"];wanted=90. if amin==0. and amax>=360. else 0.
                    pmin,pmax=placed["qa_power_range"]
                    if placed["qa_aim_visible"] and placed["qa_power_visible"]:
                        clickbox(placed,"qa_aim_slider",(wanted-amin)/(amax-amin)-.5)
                        aimed=wait('()=>Math.abs(window.__tireChaosStatus?.qa_aim_value-'+str(wanted)+')<2',"actual_aim")
                        clickbox(aimed,"qa_power_slider",.49)
                        powered=wait('()=>window.__tireChaosStatus?.qa_power_value>='+str(pmax-1.0),"actual_legal_power")
                        page.locator("#canvas").focus();page.keyboard.press("Space")
                    else:
                        # Existing game drag/release input; no JS mutation.
                        rect=page.locator("#canvas").bounding_box()
                        x=rect["x"]+rect["width"]*.58;y=rect["y"]+rect["height"]*.55
                        dx=(wanted-placed["qa_aim_value"])/.20
                        dy=(pmax-placed["qa_power_value"])/.045
                        page.mouse.move(x,y);page.mouse.down();page.mouse.move(x+dx,y-dy,steps=12);page.mouse.up()
                    impact=wait('()=>{const e=window.__tireChaosStatus?.qa_carton_impact;return e?.target==="B1-SITE-00" && e.impact_impulse_ns>0}',"actual_highland_crate_impact")
                    data=impact["qa_carton_impact"]
                    assert abs(data["fragment_mass_kg"]-.18)<1e-5
                    assert data["fragment_momentum_error_ns"]<.0001
                    impact_path=out/"03-impact.png";page.screenshot(path=str(impact_path),timeout=120000)
                    invalid=[s for s in events if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                    (out/"console.log").write_text("\n".join(events))
                    assert not errors and not invalid,(errors,invalid)
                    summary[arm]={**partial,"actual_legal_user_placement":placed,"actual_source_carton":target,"actual_impact":impact,"actual_contact":data,"close_visual":visual(near_path),"impact_visual":visual(impact_path)}
                    (out/"status.json").write_text(json.dumps(summary[arm],indent=2))
                except Exception as exc:
                    try:last_status=page.evaluate("window.__tireChaosStatus")
                    except Exception:last_status=None
                    (out/"failure.json").write_text(json.dumps({"error":str(exc),"last_status":last_status,"console":events,"network_errors":errors},indent=2))
                    try:page.screenshot(path=str(out/"failure-last-frame.png"),timeout=120000)
                    except Exception:pass
                    if arm not in summary:summary[arm]={"failure":str(exc),"partial_status_available":(out/"status-rolling.json").is_file()}
                page.close()
            browser.close()
    finally:server.shutdown()
result={"actual_exported_web":True,"pck_sha256":pck_sha,"same_pck_two_qa_html_arms":True,"exact_physical_frame_parity_claim":False,"arms":summary}
(a.out/"actual-browser-proof.json").write_text(json.dumps(result,indent=2))
assert all("actual_contact" in summary[arm] for arm in ("baseline","candidate")),summary.keys()
print("ACTUAL EXPORTED BROWSER CARTON MATERIAL AND TRUE CONTACT VERIFIED",pck_sha)

x,y=[summary[arm] for arm in ("baseline","candidate")]
assert x["actual_source_carton"]["size"]==y["actual_source_carton"]["size"]
assert x["actual_source_carton"]["inertia"]==y["actual_source_carton"]["inertia"]
assert x["actual_contact"]["target"]==y["actual_contact"]["target"]
assert x["actual_impact"]["stage_score"]==y["actual_impact"]["stage_score"]
