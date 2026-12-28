#!/usr/bin/env python3
"""Future combined all-15 tire art + actual detail fit QA.
Use exact composed source, one PCK, public garage only; no synthetic unlock,
direct game/scene mutation, equip, apply, score or career write."""
import argparse,functools,hashlib,http.server,json,math,pathlib,tempfile,threading
from playwright.sync_api import sync_playwright
ap=argparse.ArgumentParser()
ap.add_argument("--dist",type=pathlib.Path,required=True)
ap.add_argument("--out",type=pathlib.Path,required=True)
ap.add_argument("--art-flag",action="append",default=[],help="Exact approved composed tire source flag, identical in both arms")
ap.add_argument("--include-ultrawide",action="store_true",help="Only after clean optional ultrawide source is composed")
a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
required_art_flags=["--tire-bike-source-v1","--tire-industrial-source-v1","--tire-loader-suv-source-v1","--tire-farm-source-v1","--tire-class-source-v3","--tire-motorcycle-source-v1","--tire-mini-car-source-v1","--tire-performance-car-source-v1","--tire-heavy-truck-source-v1"]
assert sorted(a.art_flag)==sorted(required_art_flags),("exact nine approved art flags required",a.art_flag)
ids=["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car","suv","forklift","skid_steer","heavy_truck","tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
photographs={"child_bike","motorcycle","forklift","monster_truck","ultra_mining_truck"}
attachments={"child_bike":2,"wheelbarrow":1,"mini_car":2,"monster_truck":1,"ultra_mining_truck":2}
liveries={"child_bike","monster_truck","ultra_mining_truck"}
original=(a.dist/"index.html").read_text();needle='[...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]'
assert original.count(needle)==1
pck=a.dist/"index.pck"
digest=hashlib.sha256()
with pck.open("rb") as f:
    for chunk in iter(lambda:f.read(1024*1024),b""):digest.update(chunk)
summary={}
with tempfile.TemporaryDirectory() as td:
    root=pathlib.Path(td)
    for arm in ("negative","active"):
        dst=root/arm;dst.mkdir()
        for f in a.dist.iterdir():
            if f.name!="index.html":(dst/f.name).symlink_to(f.resolve())
        flags=list(a.art_flag)+(["--ultrawide-review"] if a.include_ultrawide else [])+["--garage-detail-review"]
        if arm=="negative":flags.append("--no-garage-detail-review")
        html=original.replace(needle,needle[:-1]+", "+", ".join(json.dumps(x) for x in flags)+"]")
        (dst/"index.html").write_text(html)
    server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=td))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            for arm in ("negative","active"):
                active=arm=="active"
                out=a.out/arm;out.mkdir(exist_ok=True)
                page=browser.new_page(viewport={"width":1680 if a.include_ultrawide else 1280,"height":720},device_scale_factor=1)
                events=[];errors=[];samples={};result={}
                page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"))
                page.on("pageerror",lambda e:errors.append(str(e)))
                page.on("requestfailed",lambda req:errors.append(f"{req.url}: {req.failure}"))
                page.on("response",lambda r:errors.append(f"{r.status} {r.url}") if r.status>=400 else None)
                def persist():
                    (out/"status.json").write_text(json.dumps(samples,indent=2))
                    (out/"console.log").write_text("\n".join(events+errors))
                    (out/"results.json").write_text(json.dumps(result,indent=2))
                def wait(expr,label,timeout=240000):
                    page.wait_for_function(expr,timeout=timeout)
                    data=page.evaluate("window.__tireChaosStatus");samples[label]=data
                    print(arm,label,json.dumps(data),flush=True);persist();return data
                def q(s):return s["qa_garage_detail"]
                def now():return page.evaluate("window.__tireChaosStatus")
                def physical(pt,s):
                    b=page.locator("#canvas").bounding_box();v=q(s)["viewport"]
                    scale=min(b["width"]/v[0],b["height"]/v[1])
                    return (b["x"]+(b["width"]-v[0]*scale)/2+pt[0]*scale,b["y"]+(b["height"]-v[1]*scale)/2+pt[1]*scale)
                def move(pt,s,wheel=None):
                    xy=physical(pt,s)
                    if wheel is None:page.mouse.click(*xy)
                    else:page.mouse.move(*xy);page.mouse.wheel(0,wheel)
                def settle(s):
                    return wait(f'()=>window.__tireChaosStatus?.frame>{s["frame"]}+2',"settle-"+str(len(samples)))
                def shot(label,s):
                    settle(s)
                    page.screenshot(path=str(out/f"{label}.png"),timeout=120000)
                def click_control(s,key):
                    for direction in (-1,1):
                        for i in range(18):
                            pt=q(s).get("control_centers",{}).get(key,[])
                            if len(pt)==2:move(pt,s);return
                            before_scroll=q(s)["hero_scroll_value"]
                            move(q(s)["hero_scroll"],s,240*direction)
                            page.wait_for_timeout(500);s=now()
                            if abs(q(s)["hero_scroll_value"]-before_scroll)<.1:break
                    raise AssertionError(("actual control not reachable",key,q(s)))
                def card(s,target,direction=1):
                    for i in range(30):
                        pt=q(s).get("cards",{}).get(target,[])
                        if len(pt)==2:
                            page.wait_for_timeout(450);s=now()
                            pt=q(s).get("cards",{}).get(target,[])
                            if len(pt)==2:move(pt,s);break
                        move(q(s)["card_scroll"],s,220*direction)
                        page.wait_for_timeout(500);s=now()
                    else:raise AssertionError(("actual card unreachable",target))
                    return wait(f'()=>window.__tireChaosStatus?.qa_garage_detail?.inspected==={json.dumps(target)} && window.__tireChaosStatus?.qa_garage_detail?.studio?.id==={json.dumps(target)}',target+"-inspected-"+str(len(samples)))
                def select_view(s,detail,label):
                    click_control(s,"detail" if detail else "scale")
                    return wait(f'()=>window.__tireChaosStatus?.qa_garage_detail?.studio?.detail==={str(detail).lower()}',label)
                def select_fitting(s,level,label):
                    click_control(s,"fit_tab")
                    s=settle(s);click_control(s,"fitting_"+str(level))
                    return wait(f'()=>window.__tireChaosStatus?.qa_garage_detail?.studio?.fitting==={level}',label)
                def select_livery(s,level,label):
                    click_control(s,"style")
                    s=settle(s);click_control(s,"livery_"+str(level))
                    return wait(f'()=>window.__tireChaosStatus?.qa_garage_detail?.studio?.design==={level}',label)
                def verify_identity(x,y):
                    for k in ("id","design","fitting","mesh_hash","mesh_resource","material_resource","art","model_transform","scale","fittings"):
                        assert x[k]==y[k],(k,x,y)
                def verify_fit(x):
                    assert x["art"]["source_match"],x
                    assert x["detail"] and x["points"]>0 and x["behind"]==x["outside"]==x["nonfinite"]==x["missing_bounds"]==0,x
                    assert x["scale"]==[1,1,1] and abs(x["camera_fov"]-46)<.001,x
                try:
                    page.goto(f"http://127.0.0.1:{server.server_port}/{arm}/?qa=1&garage-detail-qa=1",wait_until="domcontentloaded",timeout=60000)
                    page.locator("#play").click(timeout=15000)
                    s=wait('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.qa_garage_detail?.game',"ready")
                    assert s["renderer"]=="gl_compatibility" and s["developer_mode"] is False
                    before=q(s)["game"];save=q(s)["career_save_sha"]
                    page.locator("#canvas").focus();page.keyboard.press("F12")
                    s=wait('()=>window.__tireChaosStatus?.settings_visible===true && !!window.__tireChaosStatus?.qa_garage_detail?.reduce_button',"settings")
                    if not q(s)["reduced"]:
                        move(q(s)["reduce_button"],s)
                        s=wait('()=>window.__tireChaosStatus?.qa_garage_detail?.reduced===true',"reduced")
                    page.keyboard.press("F12")
                    wait('()=>window.__tireChaosStatus?.settings_visible===false',"settings-closed")
                    page.locator("#canvas").focus();page.keyboard.press("g")
                    s=wait('()=>window.__tireChaosStatus?.career_garage_visible===true && !!window.__tireChaosStatus?.qa_garage_detail?.studio',"garage")
                    assert q(s)["controls_present"]==active
                    if not active:
                        for id in (ids[0],ids[-1]):
                            s=card(s,id);w=q(s)["studio"]
                            assert w["art"]["source_match"],w
                            assert not w["detail"] and math.dist(w["camera_transform"][:3],[0,1.65,7.25])<.00001
                            assert "TRUE SCALE / FIXED EYE" in q(s)["caption"] and not q(s)["controls_present"]
                            shot(id+"-legacy",s);result[id]={"legacy":w}
                    else:
                        for id in ids:
                            s=card(s,id)
                            if q(s)["studio"]["fitting"]!=0:s=select_fitting(s,0,id+"-stock-f")
                            if q(s)["studio"]["design"]!=0:s=select_livery(s,0,id+"-stock-l")
                            s=select_view(s,False,id+"-scale")
                            scale=q(s)["studio"]
                            assert scale["art"]["source_match"],scale
                            assert scale["id"]==id and scale["design"]==scale["fitting"]==0 and math.dist(scale["camera_transform"][:3],[0,1.65,7.25])<.00001
                            if id in photographs:shot(id+"-scale",s)
                            s=select_view(s,True,id+"-detail")
                            detail=q(s)["studio"];verify_identity(scale,detail);verify_fit(detail)
                            assert "NOT COMPARABLE SCALE" in q(s)["caption"] and q(s)["turn_visible"]
                            shot(id+"-detail",s);result[id]={"scale":scale,"detail":detail}
                            if id in photographs:
                                yaw=detail["detail_yaw"]
                                click_control(s,"turn_left")
                                s=wait(f'()=>window.__tireChaosStatus?.qa_garage_detail?.studio?.detail_yaw!=={yaw}',id+"-left")
                                turned=q(s)["studio"];verify_identity(detail,turned);verify_fit(turned)
                                click_control(s,"turn_right")
                                s=wait(f'()=>Math.abs(window.__tireChaosStatus?.qa_garage_detail?.studio?.detail_yaw-({yaw}))<.001',id+"-right")
                            if id in attachments:
                                level=attachments[id]
                                s=select_fitting(s,level,id+"-fitting")
                                attached=q(s)["studio"];verify_fit(attached);assert attached["fittings"] and all(f["bounds_metadata"] for f in attached["fittings"])
                                shot(id+"-fitting-detail",s)
                                s=select_view(s,False,id+"-fitting-scale")
                                verify_identity(attached,q(s)["studio"]);result[id]["fitting"]=attached
                                s=select_fitting(s,0,id+"-fitting-stock")
                                s=select_view(s,True,id+"-stock-refit")
                            if id in liveries:
                                s=select_livery(s,1,id+"-livery")
                                preview=q(s)["studio"];verify_fit(preview)
                                shot(id+"-livery-detail",s)
                                s=select_view(s,False,id+"-livery-scale")
                                verify_identity(preview,q(s)["studio"])
                                s=select_livery(s,0,id+"-livery-stock")
                            s=select_view(s,False,id+"-final-scale")
                            assert q(s)["studio"]["mesh_hash"]==scale["mesh_hash"]
                            assert q(s)["game"]==before and q(s)["career_save_sha"]==save
                            persist()
                        s=card(s,ids[0],-1);s=select_view(s,True,"resize-before")
                        prior=q(s)["studio"]
                        page.set_viewport_size({"width":1280 if a.include_ultrawide else 960,"height":720 if a.include_ultrawide else 540})
                        target_width=1280 if a.include_ultrawide else 960
                        s=wait(f'()=>window.innerWidth==={target_width} && window.__tireChaosStatus?.frame>{s["frame"]}+4',"resize-after")
                        after=q(s)["studio"];verify_identity(prior,after);verify_fit(after)
                        shot("resize-detail",s)
                        s=select_view(s,False,"resize-restore")
                        assert math.dist(q(s)["studio"]["camera_transform"][:3],[0,1.65,7.25])<.00001
                    page.keyboard.press("Escape")
                    s=wait('()=>window.__tireChaosStatus?.career_garage_visible===false',"garage-closed")
                    assert q(s)["game"]==before and q(s)["career_save_sha"]==save
                    invalid=[v for v in events if any(x in v.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                    assert not errors and not invalid,(errors,invalid)
                    summary[arm]={"results":result,"save_preserved":True}
                finally:
                    persist();page.close()
            browser.close()
    finally:server.shutdown()
result={"actual_exported_web":True,"pck_sha256":digest.hexdigest(),"same_pck_two_qa_html_arms":True,"art_flags":a.art_flag,"arms":summary}
(a.out/"actual-garage-detail-proof.json").write_text(json.dumps(result,indent=2))
assert len(summary["active"]["results"])==15 and len(summary["negative"]["results"])==2
for id in (ids[0],ids[-1]):
    assert summary["negative"]["results"][id]["legacy"]["art"]==summary["active"]["results"][id]["scale"]["art"],id
print("ACTUAL EXPORTED WEB 15 REAL GARAGE CLASS DETAIL VIEWS AND NEGATIVE FALLBACK VERIFIED",digest.hexdigest())
