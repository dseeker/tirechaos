"""Actual current CDP page surface PNG; one command, no alternate viewport.

Official ChromeDevTools Page.captureScreenshot fromSurface and CSS metrics.
PNG is lossless; optimizeForSpeed affects encoding size/time only.
"""
import base64,contextlib,io,math,signal
from PIL import Image
METHOD="CDP Page.captureScreenshot fromSurface"

def bind_device_metrics(page,cdp,size,dpr):
    """Same capture session owns explicit requested initial/rotation metrics.

    Playwright context options alone can leave a newly attached CDP capture
    session at CSS raster size despite document DPR2. Never change zoom,
    screenshot scale, game quality, runtime CSS or canvas after capture.
    """
    assert len(size)==2 and all(type(n) is int and n>0 for n in size)
    assert math.isfinite(dpr) and dpr>0
    w,h=size
    target=cdp.send("Target.getTargetInfo")["targetInfo"]
    assert target["type"]=="page" and target["url"]==page.url and target["targetId"],target
    request={"width":w,"height":h,"deviceScaleFactor":dpr,"mobile":True,"screenWidth":w,"screenHeight":h,"screenOrientation":{"type":"landscapePrimary" if w>h else "portraitPrimary","angle":90 if w>h else 0}}
    cdp.send("Emulation.setDeviceMetricsOverride",request)
    after=cdp.send("Target.getTargetInfo")["targetInfo"]
    assert after["type"]=="page" and after["targetId"]==target["targetId"] and after["url"]==target["url"]==page.url
    return {"method":"CDP Emulation.setDeviceMetricsOverride","target_id":target["targetId"],"url_at_binding":target["url"],"requested":request,"actual_same_target_after_binding":True}

@contextlib.contextmanager
def screenshot_deadline(seconds=120.):
    # Playwright's sync CDP send has no per-command timeout. The Linux QA
    # runner uses an actual process deadline encompassing all screenshot
    # steps. No repeated capture/fallback if the deadline expires.
    assert signal.getitimer(signal.ITIMER_REAL)==(0.0,0.0),"existing deadline timer"
    previous=signal.getsignal(signal.SIGALRM)
    def expired(_signum,_frame):raise TimeoutError("Actual CDP surface screenshot exceeded bounded deadline")
    signal.signal(signal.SIGALRM,expired);signal.setitimer(signal.ITIMER_REAL,seconds)
    try:yield
    finally:
        signal.setitimer(signal.ITIMER_REAL,0.);signal.signal(signal.SIGALRM,previous)

def capture_page_surface(page,cdp,inner,visual,dpr):
    target=cdp.send("Target.getTargetInfo")["targetInfo"]
    assert target["type"]=="page" and target["url"]==page.url and target["targetId"],target
    metrics=cdp.send("Page.getLayoutMetrics")["cssVisualViewport"];vw,vh=visual[:2]
    assert abs(metrics["clientWidth"]-vw)<=1.5 and abs(metrics["clientHeight"]-vh)<=1.5 and abs(metrics["scale"]-1.)<=1e-5,(metrics,visual)
    raf=page.evaluate("() => new Promise(resolve => requestAnimationFrame(t => resolve(t)))")
    assert isinstance(raf,(float,int)) and math.isfinite(raf) and raf>=0
    expected=[round(n*dpr) for n in inner]
    assert math.isfinite(dpr) and dpr>0 and min(expected)>0
    answer=cdp.send("Page.captureScreenshot",{"format":"png","fromSurface":True,"captureBeyondViewport":False,"optimizeForSpeed":True})
    data=answer["data"];limit=expected[0]*expected[1]*4+1024*1024
    assert isinstance(data,str) and len(data)<=4*((limit+2)//3),"invalid actual PNG representation"
    raw=base64.b64decode(data,validate=True)
    assert 0<len(raw)<=limit
    with Image.open(io.BytesIO(raw)) as im:
        assert im.format=="PNG";size=list(im.size);im.verify()
    with Image.open(io.BytesIO(raw)) as im:im.load()
    assert size==expected,("actual compositor PNG must retain full device pixels",size,expected)
    return raw,{"actual_capture_method":METHOD,"target_id":target["targetId"],"url":target["url"],"actual_raf_time":raf,"actual_css_visual_metrics":metrics,"actual_device_dpr":dpr,"expected_pixel_size":expected,"actual_pixel_size":size}

def verify_same_target(page,cdp,record):
    after=cdp.send("Target.getTargetInfo")["targetInfo"]
    assert after["type"]=="page" and after["targetId"]==record["target_id"] and after["url"]==record["url"]==page.url,(after,record)
