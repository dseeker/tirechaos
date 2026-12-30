#!/usr/bin/env python3
"""Actual independent Web runtime; no game PCK or QA-only mutation of game."""
import argparse,functools,hashlib,http.server,json,math,pathlib,threading,traceback
from playwright.sync_api import sync_playwright
from PIL import Image
p=argparse.ArgumentParser();p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);p.add_argument("--chrome",required=True);a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=False)
rows=[];errors=[];console=[]
def require(v,label):
    if not v:raise AssertionError(label)
def persist():
    (a.out/"actual.json").write_text(json.dumps({"rows":rows,"errors":errors,"console":console},indent=2)+"\n")
server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=a.dist))
threading.Thread(target=server.serve_forever,daemon=True).start()
try:
    with sync_playwright() as pw:
        browser=pw.chromium.launch(executable_path=a.chrome,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
        for dpr in (1,2):
            for mode in ("stock","responsive"):
                ctx=browser.new_context(viewport={"width":1600,"height":900},device_scale_factor=dpr,has_touch=False)
                page=ctx.new_page();page.on("pageerror",lambda e:errors.append(str(e)));page.on("console",lambda m:console.append(m.type+": "+m.text))
                page.goto(f"http://127.0.0.1:{server.server_port}/?probe={mode}",wait_until="domcontentloaded",timeout=60000)
                page.locator("#play").click(timeout=15000)
                page.wait_for_function("() => !!window.__actualViewportProbe",timeout=60000)
                for i,(w,h) in enumerate(((1600,900),(800,450),(960,540),(1600,900))):
                    page.set_viewport_size({"width":w,"height":h})
                    expected_logical=[w,h] if mode=="responsive" else [1600,900];expected_backing=[w*dpr,h*dpr]
                    page.wait_for_function("p => {const s=window.__actualViewportProbe;return s && s.backing[0]===p[0] && s.backing[1]===p[1]}",arg=expected_backing,timeout=30000)
                    old=page.evaluate("window.__actualViewportProbe.frame")
                    page.wait_for_function("f => window.__actualViewportProbe.frame >= f+5",arg=old,timeout=30000)
                    status=page.evaluate("window.__actualViewportProbe")
                    box=page.locator("#canvas").bounding_box();canvas=page.locator("#canvas").evaluate("(e)=>[e.width,e.height]");ratio=page.evaluate("window.devicePixelRatio")
                    require(status["actual_web"] and status["renderer"]=="gl_compatibility" and status["responsive"]==(mode=="responsive"),"actual independent Web engine/profile")
                    require(status["baseline"]==[1600,900] and status["content_mode"]==1 and status["content_aspect"]==1,"actual original canvas_items + KEEP policy")
                    require(status["ratio"]==dpr and ratio==dpr and status["backing"]==expected_backing and canvas==expected_backing,"actual unchanged browser/canvas physical backing")
                    require(status["texture"]==expected_backing,"actual full resolution root render texture")
                    require(abs(box["width"]-w)<1 and abs(box["height"]-h)<1,"actual browser client CSS extent")
                    require(status["logical"]==expected_logical and status["content_scale_size"]==expected_logical,"actual logical viewport policy")
                    require(max(abs(x-.5) for x in status["camera_uv"])<.002,"actual central 3D camera projection unchanged")
                    x,y,bw,bh=status["button"];xx,xy,yx,yy,ox,oy=status["transform"];cx,cy=x+bw/2,y+bh/2
                    point=(box["x"]+(xx*cx+yx*cy+ox)*box["width"]/canvas[0],box["y"]+(xy*cx+yy*cy+oy)*box["height"]/canvas[1])
                    before=status["hits"];page.mouse.click(*point)
                    page.wait_for_function("n => window.__actualViewportProbe.hits===n+1",arg=before,timeout=30000)
                    path=a.out/f"{mode}-dpr{dpr}-{i}-{w}x{h}.png";page.screenshot(path=str(path),timeout=30000)
                    with Image.open(path) as im:im.load();require(im.size==tuple(expected_backing),"actual full-DPR raster dimensions")
                    rows.append({"mode":mode,"dpr":dpr,"css":[w,h],"status":status,"canvas":canvas,"pointer":point,"hits_after":before+1,"png":path.name,"sha256":hashlib.sha256(path.read_bytes()).hexdigest()});persist()
                ctx.close()
        browser.close()
    require(len(rows)==16 and not errors and not any("script error" in x.lower() for x in console),"all 16 actual Web size/real pointer/raster witnesses")
    print("ACTUAL INDEPENDENT WEB VIEWPORT GREEN",flush=True)
except Exception:
    errors.append(traceback.format_exc());raise
finally:
    persist();server.shutdown()
