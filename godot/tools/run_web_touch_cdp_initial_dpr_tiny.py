#!/usr/bin/env python3
"""Actual synthetic WebGL reproduction of Playwright-context vs same-CDP DPR.

No game, Godot, quality change, screenshot resampling, or physical device claim.
"""
import argparse,base64,functools,hashlib,http.server,io,json,pathlib,tempfile,threading
from PIL import Image
from playwright.sync_api import sync_playwright
from web_touch_cdp_surface import capture_page_surface,verify_same_target,screenshot_deadline,bind_device_metrics
CHROME_SHA="e11fc9ce65c96313476f7ee9844b6fb6a9220fb048693cfe9eee00acf4170a9f"
CHROME_BYTES=196975952
CHROME_VERSION="151.0.7922.34"
UA="Mozilla/5.0 (iPad; CPU OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Mobile/15E148 Safari/604.1"
LAND=(1180,820);PORTRAIT=(820,1180);DPR=2
HTML="""<!doctype html><meta name=viewport content="width=device-width, initial-scale=1"><style>html,body{margin:0;width:100%;height:100%;background:#000;overflow:hidden}canvas{display:block;width:100vw;height:100vh}</style><canvas id=surface></canvas><script>window.fixtureFrameCount=0;function tick(){window.fixtureFrameCount++;requestAnimationFrame(tick)}requestAnimationFrame(tick)</script>"""
COLORS=[[11,237,17],[241,15,53],[11,237,17],[241,15,53]]
def sha_file(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
    return h.hexdigest()
class RecordRaw:
    def __init__(self,cdp):self.cdp=cdp;self.raw=None;self.calls=0
    def send(self,name,args=None):
        answer=self.cdp.send(name,args) if args is not None else self.cdp.send(name)
        if name=="Page.captureScreenshot":
            self.calls+=1;assert self.calls==1
            self.raw=base64.b64decode(answer["data"],validate=True)
        return answer
def context(browser):
    return browser.new_context(viewport={"width":LAND[0],"height":LAND[1]},screen={"width":LAND[0],"height":LAND[1]},device_scale_factor=DPR,is_mobile=True,has_touch=True,user_agent=UA)
def capture(page,cdp,size,marker,out,label,allow_baseline_red=False):
    w,h=size
    page.wait_for_function("([w,h]) => innerWidth===w && innerHeight===h && devicePixelRatio===2",arg=[w,h],timeout=30000)
    fresh=page.evaluate("""rgb=>new Promise(resolve=>requestAnimationFrame(()=>{const canvas=document.getElementById('surface');canvas.width=Math.round(innerWidth*devicePixelRatio);canvas.height=Math.round(innerHeight*devicePixelRatio);const gl=canvas.getContext('webgl',{preserveDrawingBuffer:true,antialias:false});if(!gl)throw Error('actual WebGL unavailable');gl.viewport(0,0,canvas.width,canvas.height);gl.disable(gl.DITHER);gl.disable(gl.SCISSOR_TEST);gl.clearColor(rgb[0]/255,rgb[1]/255,rgb[2]/255,1);gl.clear(gl.COLOR_BUFFER_BIT);gl.enable(gl.SCISSOR_TEST);const cols=[[11,237,17],[241,15,53],[11,237,17],[241,15,53]];for(let i=0;i<4;i++){const c=cols[i];gl.scissor(canvas.width/2-2+i,0,1,canvas.height);gl.clearColor(c[0]/255,c[1]/255,c[2]/255,1);gl.clear(gl.COLOR_BUFFER_BIT);}gl.disable(gl.SCISSOR_TEST);gl.finish();window.fixtureGL={version:gl.getParameter(gl.VERSION),renderer:gl.getParameter(gl.RENDERER),drawingBuffer:[gl.drawingBufferWidth,gl.drawingBufferHeight],error:gl.getError()};requestAnimationFrame(()=>resolve(window.fixtureFrameCount))}))""",marker)
    v=page.evaluate("() => ({inner:[innerWidth,innerHeight],visual:[visualViewport.width,visualViewport.height,visualViewport.offsetLeft,visualViewport.offsetTop],dpr:devicePixelRatio,canvas:[document.getElementById('surface').width,document.getElementById('surface').height],canvas_rect:[document.getElementById('surface').getBoundingClientRect().width,document.getElementById('surface').getBoundingClientRect().height],gl:window.fixtureGL})")
    assert v["dpr"]==DPR and v["inner"]==[w,h] and v["canvas"]==[2*w,2*h] and v["canvas_rect"]==[w,h],v
    assert v["gl"]["version"].startswith("WebGL") and v["gl"]["drawingBuffer"]==[2*w,2*h] and v["gl"]["error"]==0 and v["gl"]["renderer"]
    proxy=RecordRaw(cdp);target=cdp.send("Target.getTargetInfo")["targetInfo"];assert target["type"]=="page" and target["url"]==page.url
    rec=None;error=None
    with screenshot_deadline(120.):
        try:
            raw,rec=capture_page_surface(page,proxy,v["inner"],v["visual"],v["dpr"])
            verify_same_target(page,cdp,rec)
        except AssertionError as exc:
            if not allow_baseline_red:raise
            error=repr(exc);assert "actual compositor PNG must retain full device pixels" in error,error
    assert proxy.calls==1 and proxy.raw
    after=cdp.send("Target.getTargetInfo")["targetInfo"];assert after["targetId"]==target["targetId"] and after["url"]==target["url"]==page.url
    after_frame=page.evaluate("window.fixtureFrameCount");assert after_frame>=fresh
    file=out/f"{label}.png";file.write_bytes(proxy.raw)
    with Image.open(io.BytesIO(proxy.raw)) as im:
        assert im.format=="PNG";pixels=list(im.size);im.verify()
    with Image.open(io.BytesIO(proxy.raw)) as im:
        im.load();rgb=im.convert("RGB")
        observed=[list(rgb.getpixel((im.width//2-2+i,im.height//2))) for i in range(4)]
        background=list(rgb.getpixel((im.width//4,im.height//4)))
    row={"label":label,"same_target":True,"target_id":target["targetId"],"url":page.url,"viewport":v,"fresh_actual_frame":fresh,"after_actual_frame":after_frame,"actual_pixel_size":pixels,"expected_pixel_size":[2*w,2*h],"actual_one_capture":proxy.calls,"strict_error":error,"strict_full_surface":rec,"actual_background_rgb":background,"expected_background_rgb":marker,"actual_native_stripe_rgb":observed,"expected_native_stripe_rgb":COLORS,"image_sha256":sha_file(file),"path":file.name}
    if rec is not None:
        assert pixels==[2*w,2*h] and background==marker and observed==COLORS,row
    else:assert pixels==[w,h],row
    return row
def main():
    p=argparse.ArgumentParser();p.add_argument("--chromium",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    f=a.chromium.resolve();assert f.is_file() and f.stat().st_size==CHROME_BYTES and sha_file(f)==CHROME_SHA
    assert not a.out.exists();a.out.mkdir(parents=True)
    report={"status":"RED","synthetic_webgl":True,"actual_game":False,"actual_hardware_ipad":False,"shots":[],"bindings":[]}
    with tempfile.TemporaryDirectory() as work:
        pathlib.Path(work,"index.html").write_text(HTML)
        server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=work))
        threading.Thread(target=server.serve_forever,daemon=True).start();url=f"http://127.0.0.1:{server.server_port}/index.html"
        try:
            with sync_playwright() as pw:
                browser=pw.chromium.launch(executable_path=str(f),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
                report["actual_browser_version"]=browser.version;assert browser.version==CHROME_VERSION
                # Original full-game setup: context DPR2 but newly attached
                # capture CDP session has no explicit initial metrics.
                old=context(browser);page=old.new_page();cdp=old.new_cdp_session(page)
                page.goto(url,wait_until="domcontentloaded")
                baseline=capture(page,cdp,LAND,[17,34,51],a.out,"baseline-context-only",True);report["shots"].append(baseline)
                report["baseline_css_raster_reproduced"]=baseline["strict_full_surface"] is None
                # Same actual target, same requested CSS/DPR; explicitly bind
                # only CDP metrics. A second capture is intentionally a
                # separate diagnostic arm, never gameplay fallback/retry.
                b=bind_device_metrics(page,cdp,LAND,DPR);report["bindings"].append({"phase":"same-target-correction",**b})
                fixed=capture(page,cdp,LAND,[230,70,20],a.out,"same-target-explicit");report["shots"].append(fixed)
                assert fixed["target_id"]==baseline["target_id"]==b["target_id"] and fixed["fresh_actual_frame"]>baseline["after_actual_frame"]
                old.close()
                # Exact proposed game route: bind on fresh same session
                # before navigation, no post-failure retry.
                new=context(browser);page=new.new_page();cdp=new.new_cdp_session(page)
                b=bind_device_metrics(page,cdp,LAND,DPR);report["bindings"].append({"phase":"initial-before-navigation",**b})
                page.goto(url,wait_until="domcontentloaded")
                first=capture(page,cdp,LAND,[46,87,123],a.out,"fresh-explicit-initial");report["shots"].append(first)
                assert first["target_id"]==b["target_id"]
                page.reload(wait_until="domcontentloaded")
                reload=capture(page,cdp,LAND,[196,91,36],a.out,"fresh-explicit-reload");report["shots"].append(reload)
                assert reload["target_id"]==first["target_id"] and reload["url"]==first["url"]
                page.set_viewport_size({"width":PORTRAIT[0],"height":PORTRAIT[1]})
                b=bind_device_metrics(page,cdp,PORTRAIT,DPR);report["bindings"].append({"phase":"actual-rotation",**b})
                portrait=capture(page,cdp,PORTRAIT,[34,110,197],a.out,"fresh-explicit-portrait");report["shots"].append(portrait)
                assert portrait["target_id"]==reload["target_id"]==b["target_id"] and portrait["fresh_actual_frame"]>reload["after_actual_frame"]
                assert len({r["image_sha256"] for r in report["shots"]})==5
                browser.close()
                assert report["baseline_css_raster_reproduced"],"baseline full-game CSS raster failure not reproduced in tiny actual transport; do not infer fix"
                report["status"]="GREEN"
        finally:
            server.shutdown()
            (a.out/"actual-initial-dpr-tiny.json").write_text(json.dumps(report,indent=2)+"\n")
    print("Actual original CSS-raster failure reproduced; explicit same-target initial/rotation/reload full-device raster proven. Synthetic only.",flush=True)
if __name__=="__main__":main()
