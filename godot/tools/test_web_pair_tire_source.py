#!/usr/bin/env python3
"""Actual exported game, same PCK, two QA-only HTML launch flag arms.
Public pointer/keyboard only, no JS state mutation, actual DEV read-only garage."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,hashlib,time
from playwright.sync_api import sync_playwright
ap=argparse.ArgumentParser()
ap.add_argument("--dist",type=pathlib.Path,required=True);ap.add_argument("--out",type=pathlib.Path,required=True)
ap.add_argument("--target",choices=("child_bike","adult_bike","wheelbarrow","suv","forklift","skid_steer","tractor","quarry_loader"),required=True)
ap.add_argument("--chromium",default=shutil.which("google-chrome") or shutil.which("chromium"))
a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
original=(a.dist/"index.html").read_text();needle='[...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]';assert original.count(needle)==1
pck_sha=hashlib.sha256((a.dist/"index.pck").read_bytes()).hexdigest();summary={}
with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp)
    for arm in ("baseline","candidate"):
        dst=root/arm;dst.mkdir()
        for f in a.dist.iterdir():
            if f.name!="index.html":(dst/f.name).symlink_to(f.resolve())
        positives=["--tire-bike-source-v1","--tire-industrial-source-v1","--tire-loader-suv-source-v1","--tire-farm-source-v1"]
        negatives=["--no-"+x[2:] for x in positives]
        flags=positives if arm=="candidate" else positives+negatives
        html=original.replace(needle,needle[:-1]+", "+", ".join(json.dumps(x) for x in flags)+"]")
        (dst/"index.html").write_text(html)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for arm in ("baseline","candidate"):
                out=a.out/arm;out.mkdir(exist_ok=True)
                page=browser.new_page(viewport={"width":1280,"height":720},device_scale_factor=1)
                events=[];errors=[];samples={}
                page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"))
                page.on("pageerror",lambda e:errors.append(str(e)))
                page.on("requestfailed",lambda req:errors.append(f"{req.url}: {req.failure}"))
                def wait(expr,label,timeout=140000):
                    page.wait_for_function(expr,timeout=timeout)
                    data=page.evaluate("window.__tireChaosStatus");samples[label]=data
                    print(arm,label,json.dumps(data),flush=True);return data
                def move(pt,wheel=None):
                    box=page.locator("#canvas").bounding_box();x=box["x"]+pt[0]*box["width"];y=box["y"]+pt[1]*box["height"]
                    assert 0<pt[0]<1 and 0<pt[1]<1,pt
                    if wheel is None:page.mouse.click(x,y)
                    else:page.mouse.move(x,y);page.mouse.wheel(0,wheel)
                def source_check(m):
                    folder,row={"child_bike":("bike_v1",0),"adult_bike":("bike_v1",1),"wheelbarrow":("farm_v1",0),"tractor":("farm_v1",1),"forklift":("industrial_v1",0),"skid_steer":("industrial_v1",1),"suv":("loader_suv_v1",0),"quarry_loader":("loader_suv_v1",1)}[a.target]
                    observed=arm=="candidate" and folder!="farm_v1"
                    assert m["source_enabled"] is observed,m
                    assert m["retained_photo"].endswith("rubber_class_photo_residual.png"),m
                    if arm=="candidate":
                        atlas={"bike_v1":"bike_tread","industrial_v1":"industrial_tread","loader_suv_v1":"loader_suv_tread","farm_v1":"farm_tread"}[folder]
                        assert m["tread_atlas"].endswith(f"/{folder}/{atlas}.png") and m["tread_row"]==row,m
                        if observed:assert m["source"].endswith(f"/{folder}/{a.target}-residual.png"),m
                    else:assert m["tread_atlas"].endswith("/career_tread.png") and m["tread_row"]==-1,m
                try:
                    page.goto(f"http://127.0.0.1:{server.server_port}/{arm}/?qa=1",wait_until="domcontentloaded",timeout=60000)
                    page.locator("#play").click(timeout=15000)
                    ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0',"ready",180000)
                    assert ready["renderer"]=="gl_compatibility" and ready["physical_units"] is False
                    page.locator("#canvas").focus();page.keyboard.press("F8")
                    wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && window.__tireChaosStatus?.mode_cards===12',"hub")
                    page.keyboard.type("chaosdev",delay=80)
                    dev=wait('()=>window.__tireChaosStatus?.developer_mode===true && window.__tireChaosStatus?.career_garage_visible===true && !!window.__tireChaosStatus?.qa_pair_cards',"actual_dev")
                    assert dev["career_available_tires"]==15 and dev["stage_score"]==0
                    for i in range(24):
                        if a.target in dev["qa_pair_cards"]:
                            # Wait for public scrollbar to settle rather than click a moving row.
                            page.wait_for_timeout(700);dev=page.evaluate("window.__tireChaosStatus")
                            if a.target in dev["qa_pair_cards"]:break
                        prev=dev["qa_pair_card_scroll_value"]
                        move(dev["qa_pair_card_scroll"],220)
                        try:dev=wait(f'()=>window.__tireChaosStatus?.qa_pair_card_scroll_value!=={prev}',f'card_scroll_{i}',10000)
                        except Exception:dev=page.evaluate("window.__tireChaosStatus")
                    assert a.target in dev["qa_pair_cards"],dev
                    move(dev["qa_pair_cards"][a.target])
                    inspected=wait(f'()=>window.__tireChaosStatus?.qa_pair_garage_inspected==={json.dumps(a.target)} && window.__tireChaosStatus?.qa_pair_garage_model?.id==={json.dumps(a.target)}',"actual_garage_inspected")
                    source_check(inspected["qa_pair_garage_model"])
                    if inspected["career_selected_tire"]!=a.target:
                        for i in range(18):
                            if "qa_pair_equip" in inspected:break
                            move(inspected["qa_pair_hero_scroll"],240);page.wait_for_timeout(600);inspected=page.evaluate("window.__tireChaosStatus")
                        assert "qa_pair_equip" in inspected,inspected
                        move(inspected["qa_pair_equip"])
                    equipped=wait(f'()=>window.__tireChaosStatus?.career_selected_tire==={json.dumps(a.target)} && window.__tireChaosStatus?.qa_pair_garage_model?.id==={json.dumps(a.target)}',"actual_equipped")
                    page.screenshot(path=str(out/"01-actual-garage.png"),timeout=120000)
                    move(equipped["garage_load_center_normalized"])
                    ready=wait(f'()=>window.__tireChaosStatus?.career_selected_tire==={json.dumps(a.target)} && window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.career_garage_visible===false',"actual_game_ready",180000)
                    source_check(ready["qa_pair_live"])
                    page.screenshot(path=str(out/"02-actual-ready.png"),timeout=120000)
                    page.locator("#canvas").focus();page.keyboard.press("Space")
                    moving=wait(f'()=>window.__tireChaosStatus?.career_selected_tire==={json.dumps(a.target)} && window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>1 && window.__tireChaosStatus?.tire_speed>.1',"actual_legal_rolling",180000)
                    source_check(moving["qa_pair_live"]);assert moving["developer_mode"] and moving["stage_score"]>=0
                    page.screenshot(path=str(out/"03-actual-rolling.png"),timeout=120000)
                    invalid=[s for s in events if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                    assert not errors and not invalid,(errors,invalid)
                    summary[arm]={"actual_garage":equipped,"actual_ready":ready,"actual_rolling":moving}
                except Exception as e:
                    summary[arm]={"failure":str(e)}
                    try:page.screenshot(path=str(out/"failure.png"),timeout=120000)
                    except Exception:pass
                finally:
                    (out/"status.json").write_text(json.dumps(samples,indent=2));(out/"console.log").write_text("\n".join(events));page.close()
            browser.close()
    finally:server.shutdown()
result={"actual_exported_web":True,"pck_sha256":pck_sha,"same_pck_two_qa_html_arms":True,"target":a.target,"arms":summary}
(a.out/"actual-browser-proof.json").write_text(json.dumps(result,indent=2))
assert all("actual_rolling" in summary[x] for x in ("baseline","candidate")),summary
x,y=[summary[arm]["actual_ready"]["qa_pair_live"] for arm in ("baseline","candidate")]
assert x["mass"]==y["mass"] and x["inertia"]==y["inertia"]
assert all(abs(a-b)<.002 for a,b in zip(x["mesh_size"],y["mesh_size"])),(x,y)
print("ACTUAL EXPORTED WEB PAIR SOURCE GARAGE AND LEGAL LAUNCH VERIFIED",a.target,pck_sha)
