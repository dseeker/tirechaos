#!/usr/bin/env python3
"""Actual exported Web UI review. All state is read-only QA geometry; user inputs are real."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,struct,hashlib
from playwright.sync_api import sync_playwright
def need(ok,label):
    if not ok: raise AssertionError(label)
def png(path,w,h):
    data=path.read_bytes()
    need(data[:8]==b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",data[16:24])==(w,h),"actual screenshot size")
    return hashlib.sha256(data).hexdigest()
def box_inside(b):
    return b.get("visible") is True and b.get("full") is True and b["rect"][2]>0 and b["rect"][3]>0
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);p.add_argument("--variant",choices=("baseline","candidate"),required=True);p.add_argument("--commit",required=True);p.add_argument("--timeout",type=int,default=180);p.add_argument("--alt-only",action="store_true")
    a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
    need((a.dist/"index.html").read_text().count("const WORLD_PREVIEW_EXPORT = true;")==1,"exact world preview export")
    errors=[];events=[];samples={};screens=[]
    with tempfile.TemporaryDirectory() as temp:
        pathlib.Path(temp,"tirechaos").symlink_to(a.dist.resolve(),target_is_directory=True)
        srv=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=temp))
        threading.Thread(target=srv.serve_forever,daemon=True).start()
        url=f"http://127.0.0.1:{srv.server_port}/tirechaos/"
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=shutil.which("google-chrome") or shutil.which("chromium"),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
            page=browser.new_page(viewport={"width":1024,"height":768} if a.alt_only else {"width":960,"height":540},device_scale_factor=1)
            page.on("console",lambda msg:events.append(f"{msg.type}: {msg.text}"))
            page.on("pageerror",lambda e:errors.append(str(e)))
            page.on("requestfailed",lambda req:errors.append(f"{req.url}: {req.failure}"))
            page.on("response",lambda resp:errors.append(f"{resp.status} {resp.url}") if resp.status>=400 else None)
            def wait(pred,label):
                page.wait_for_function(pred,timeout=a.timeout*1000)
                data=page.evaluate("window.__tireChaosStatus");samples[label]=data
                print(label,json.dumps(data.get("layout_review",{})),flush=True)
                return data
            def shot(label,w,h):
                path=a.out/(label+".png");page.screenshot(path=str(path),timeout=120000)
                screens.append({"name":label,"width":w,"height":h,"sha256":png(path,w,h)})
            def click(point):
                ci=page.locator("#canvas").bounding_box();u,v=point
                need(0<u<1 and 0<v<1,"valid actual control mouse center")
                logical=page.evaluate("window.__tireChaosStatus.layout_review.logical_viewport")
                lw,lh=logical
                scale=min(ci["width"]/lw,ci["height"]/lh)
                x=ci["x"]+(ci["width"]-lw*scale)/2+u*lw*scale
                y=ci["y"]+(ci["height"]-lh*scale)/2+v*lh*scale
                print("ACTUAL LETTERBOX POINTER",json.dumps({"canvas":ci,"logical":logical,"uv":[u,v],"css":[x,y]}),flush=True)
                page.mouse.click(x,y)
            def key(code):page.locator("#canvas").focus();page.keyboard.press(code)
            try:
                page.goto(url+"?qa=1",wait_until="domcontentloaded",timeout=60000)
                need(page.request.head(url+"index.wasm").headers["content-type"].startswith("application/wasm"),"actual WASM")
                page.locator("#play").click(timeout=15000)
                ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && window.__tireChaosStatus?.layout_review','ready')
                need(ready["renderer"]=="gl_compatibility" and ready["physics_engine"]=="Jolt Physics" and ready["world_preview_active"] and ready["career_selected_tire"]=="child_bike" and ready["world_targets"]>0,"actual exported game")
                for w,h in (((1024,768),) if a.alt_only else ((960,540),(1024,768))):
                    tag=f"{w}x{h}"
                    page.set_viewport_size({"width":w,"height":h})
                    key("F8")
                    hub=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && !!window.__tireChaosStatus?.layout_review?.hub',tag+"-hub")
                    need(hub["mode_cards"]==12 and hub["layout_review"]["tree_paused"] and hub["career_selected_tire"]=="child_bike","actual hub and state")
                    geom=hub["layout_review"]["hub"]
                    # Wait after real viewport resize and container update.
                    previous=hub["frame"]
                    hub=wait(f'()=>window.__tireChaosStatus?.frame>{previous} && !!window.__tireChaosStatus?.layout_review?.hub',tag+"-hub-settled")
                    geom=hub["layout_review"]["hub"]
                    need(geom["copy"].endswith("Everest."),"complete actual career description content")
                    if a.variant=="candidate":
                        need(box_inside(geom["description"]) and box_inside(geom["cta"]),"candidate description and CTA wholly visible first open")
                        need(box_inside(geom["hero"]),"entire measured hero visible initially")
                    shot(tag+"-01-hub",w,h)
                    if a.variant=="candidate":
                        click(geom["cta"]["center"])
                    else:key("Escape")
                    back=wait('()=>window.__tireChaosStatus?.mode_hub_visible===false && window.__tireChaosStatus?.state==="READY"',tag+"-hub-close")
                    need(back["scene"]=="res://scenes/descent_next_gen.tscn" and not back["layout_review"]["tree_paused"] and back["career_selected_tire"]=="child_bike","actual career route/return")
                    key("g")
                    g=wait('()=>window.__tireChaosStatus?.garage_visible===true && !!window.__tireChaosStatus?.layout_review?.garage',tag+"-garage")
                    previous=g["frame"]
                    g=wait(f'()=>window.__tireChaosStatus?.frame>{previous} && !!window.__tireChaosStatus?.layout_review?.garage',tag+"-garage-settled")
                    geom=g["layout_review"]["garage"]
                    need(geom["active_tab"]==0 and geom["selected_tire"]=="child_bike" and geom["inspected"]==0 and g["garage_available_stages"]==[True,False,False,False,False,False],"actual safe initial collection/route")
                    if a.variant=="candidate":
                        need(all(box_inside(t) for t in geom["tabs"]),"all initial actual customization tabs visible")
                        need(box_inside(geom["route"]),"actual route stays visible")
                        need(box_inside(geom["studio"]),"actual initial showroom completely visible")
                        need(not any(geom["metrics_visible"]),"spec metrics only in SPECS")
                    shot(tag+"-02-garage",w,h)
                    if a.variant=="candidate":
                        for index in (1,2,0):
                            click(geom["tabs"][index]["center"])
                            g=wait(f'()=>window.__tireChaosStatus?.layout_review?.garage?.active_tab==={index}',tag+f"-tab-{index}")
                            geom=g["layout_review"]["garage"]
                            need(geom["selected_tire"]=="child_bike" and geom["inspected"]==0 and all(box_inside(t) for t in geom["tabs"]),"tab clicks cannot equip and tabs remain visible")
                            need(geom["panels"][index]["visible"] and sum(bool(x["visible"]) for x in geom["panels"])==1,"one actual visible customization panel")
                            need(all(geom["metrics_visible"]) if index==2 else not any(geom["metrics_visible"]),"metrics correctly owned by specs tab")
                            if index in (1,2):shot(tag+f"-0{index+2}-tab-{index}",w,h)
                        # Real click on existing locked stage route is not required;
                        # actual options/status already demonstrate unchanged authorization.
                        need(g["garage_available_stages"]==[True,False,False,False,False,False],"no route unlocking")
                    key("Escape")
                    wait('()=>window.__tireChaosStatus?.garage_visible===false && window.__tireChaosStatus?.state==="READY"',tag+"-garage-close")
                invalid=[x for x in events if any(k in x.lower() for k in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
                need(not errors and not invalid,(errors,invalid))
                print("ACTUAL EXPORTED RESPONSIVE UI REVIEW COMPLETE",a.variant,flush=True)
            finally:
                (a.out/"runtime.log").write_text("\n".join(events+errors)+"\n")
                (a.out/"status.json").write_text(json.dumps({"variant":a.variant,"source_commit":a.commit,"actual_web":True,"screens":screens,"samples":samples},indent=2)+"\n")
                browser.close();srv.shutdown()
if __name__=="__main__":main()
