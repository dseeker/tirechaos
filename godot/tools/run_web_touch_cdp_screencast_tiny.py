#!/usr/bin/env python3
"""Actual synthetic current-page surface probe, not game or iPad proof."""
import argparse,hashlib,io,json,pathlib
from PIL import Image
from playwright.sync_api import sync_playwright
from web_touch_cdp_surface import verify_same_target,screenshot_deadline,bind_device_metrics
from web_touch_cdp_screencast import capture_screencast_surface,METHOD
CHROME_SHA="e11fc9ce65c96313476f7ee9844b6fb6a9220fb048693cfe9eee00acf4170a9f"
CHROME_BYTES=196975952
CHROME_VERSION="151.0.7922.34"
def sha_file(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
    return h.hexdigest()
def main():
    p=argparse.ArgumentParser();p.add_argument("--chromium",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    browser_file=a.chromium.resolve();assert browser_file.is_file() and browser_file.stat().st_size==CHROME_BYTES and sha_file(browser_file)==CHROME_SHA
    assert not a.out.exists();a.out.mkdir(parents=True)
    report={"status":"RED","synthetic_surface_fixture":True,"synthetic_webgl":True,"actual_game":False,"actual_hardware_ipad":False,"actual_transport_scope":"separate actual screencast probe only","actual_native_display_request":"{2360x1640 devicePixelRatio=2}","native_screen_observations":[],"shots":[]}
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=str(browser_file),headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-angle=swiftshader","--enable-unsafe-swiftshader","--screen-info={2360x1640 devicePixelRatio=2}"])
            report["actual_browser_version"]=browser.version;assert browser.version==CHROME_VERSION
            ctx=browser.new_context(viewport={"width":1180,"height":820},screen={"width":1180,"height":820},device_scale_factor=2,is_mobile=True,has_touch=True)
            page=ctx.new_page();cdp=ctx.new_cdp_session(page)
            native=cdp.send("Emulation.getScreenInfos")["screenInfos"];report["actual_native_screen_initial"]=native
            assert len(native)==1 and native[0]["devicePixelRatio"]==2 and [native[0]["width"],native[0]["height"]]==[1180,820],native
            report["initial_metrics_binding"]=bind_device_metrics(page,cdp,[1180,820],2)
            # Deliberately synthetic visual fixture only. Pixel changes are
            # scheduled in the real page's actual animation frame. The
            # game harness never sets visual or gameplay state.
            page.set_content("""<!doctype html><meta name=viewport content="width=device-width, initial-scale=1"><style>html,body{margin:0;width:100%;height:100%;background:#000;overflow:hidden}canvas{display:block;width:100vw;height:100vh}</style><canvas id=surface></canvas><script>window.fixtureFrameCount=0;function tick(){window.fixtureFrameCount++;requestAnimationFrame(tick)}requestAnimationFrame(tick)</script>""")
            previous_frame=-1;previous_target=None;previous_session=0
            for w,h,color in ((1180,820,[17,34,51]),(820,1180,[230,70,20])):
                page.set_viewport_size({"width":w,"height":h})
                binding=bind_device_metrics(page,cdp,[w,h],2)
                page.wait_for_function("([w,h]) => innerWidth===w && innerHeight===h",arg=[w,h],timeout=30000)
                fresh=page.evaluate("rgb=>new Promise(resolve=>requestAnimationFrame(()=>{const canvas=document.getElementById('surface');canvas.width=Math.round(innerWidth*devicePixelRatio);canvas.height=Math.round(innerHeight*devicePixelRatio);const gl=canvas.getContext('webgl',{preserveDrawingBuffer:true,antialias:false});if(!gl)throw Error('actual WebGL unavailable');gl.viewport(0,0,canvas.width,canvas.height);gl.clearColor(rgb[0]/255,rgb[1]/255,rgb[2]/255,1);gl.clear(gl.COLOR_BUFFER_BIT);const W=canvas.width,H=canvas.height;gl.enable(gl.SCISSOR_TEST);for(let n=0;n<16;n++){const q=(n%2===0)?[255,0,0]:[0,255,255];gl.clearColor(q[0]/255,q[1]/255,q[2]/255,1);gl.scissor(n,16,1,H-32);gl.clear(gl.COLOR_BUFFER_BIT);gl.scissor(W-1-n,16,1,H-32);gl.clear(gl.COLOR_BUFFER_BIT);gl.scissor(16,n,W-32,1);gl.clear(gl.COLOR_BUFFER_BIT);gl.scissor(16,H-1-n,W-32,1);gl.clear(gl.COLOR_BUFFER_BIT);}gl.disable(gl.SCISSOR_TEST);gl.finish();window.fixtureGL={version:gl.getParameter(gl.VERSION),renderer:gl.getParameter(gl.RENDERER),drawingBuffer:[gl.drawingBufferWidth,gl.drawingBufferHeight],error:gl.getError()};requestAnimationFrame(()=>resolve(window.fixtureFrameCount))}))",color)
                assert fresh>previous_frame
                v=page.evaluate("() => ({inner:[innerWidth,innerHeight],visual:[visualViewport.width,visualViewport.height,visualViewport.offsetLeft,visualViewport.offsetTop],dpr:devicePixelRatio,canvas:[document.getElementById('surface').width,document.getElementById('surface').height],canvas_rect:[document.getElementById('surface').getBoundingClientRect().width,document.getElementById('surface').getBoundingClientRect().height],gl:window.fixtureGL})")
                native=cdp.send("Emulation.getScreenInfos")["screenInfos"];report["native_screen_observations"].append({"css":[w,h],"native":native,"actual_document":v})
                assert len(native)==1 and native[0]["devicePixelRatio"]==2 and [native[0]["width"],native[0]["height"]] in ([1180,820],[820,1180]),native
                assert v["dpr"]==2 and v["canvas"]==[w*2,h*2] and v["canvas_rect"]==[w,h]
                assert v["gl"]["version"].startswith("WebGL") and v["gl"]["drawingBuffer"]==[w*2,h*2] and v["gl"]["error"]==0 and v["gl"]["renderer"]
                out=a.out/f"actual-{w}x{h}.png"
                with screenshot_deadline(120.):
                    raw,rec=capture_screencast_surface(page,cdp,v["inner"],v["visual"],v["dpr"],previous_session,raw_sink=out.write_bytes)
                    verify_same_target(page,cdp,rec)
                assert previous_target is None or rec["target_id"]==previous_target
                assert rec["actual_capture_method"]==METHOD and rec["actual_screencast_session_id"]>previous_session
                previous_session=rec["actual_screencast_session_id"]
                after=page.evaluate("window.fixtureFrameCount");assert after>=fresh
                with Image.open(io.BytesIO(raw)) as im:
                    px=im.convert("RGB");W,H=im.size;rgb=list(px.getpixel((W//2,H//2)))
                    for n in range(16):
                        want=(255,0,0) if n%2==0 else (0,255,255)
                        for pos in ((n,H//2),(W-1-n,H//2),(W//2,n),(W//2,H-1-n)):
                            assert px.getpixel(pos)==want,("non-native pixel stripe",pos,px.getpixel(pos),want)
                assert rgb==color,("actual surface stale/wrong pixels",rgb,color)
                assert out.read_bytes()==raw
                report["shots"].append({**rec,"actual_gl":v["gl"],"actual_canvas_backing":v["canvas"],"actual_canvas_css":v["canvas_rect"],"fresh_actual_frame":fresh,"after_actual_frame":after,"expected_visible_rgb":color,"actual_visible_rgb":rgb,"image_sha256":sha_file(out),"path":out.name,"actual_native_stripe_checks":64,"actual_metrics_binding":binding,"actual_native_screen":native})
                previous_target=rec["target_id"];previous_frame=after
            assert len(report["shots"])==2 and report["shots"][0]["image_sha256"]!=report["shots"][1]["image_sha256"]
            browser.close();report["status"]="GREEN"
    finally:(a.out/"actual-tiny-cdp-screencast.json").write_text(json.dumps(report,indent=2)+"\n")
    print("Actual synthetic same-page fresh compositor screencast PNGs; not game/device proof.",flush=True)
if __name__=="__main__":main()
