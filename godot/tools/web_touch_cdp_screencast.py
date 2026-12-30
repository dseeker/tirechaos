"""Alternate actual same-target CDP PNG compositor stream, never a fallback.

Chrome 151.0.7922.34 page_handler.cc uses ARGB for non-Android and PNG
encoder. Actual exact native-pixel fixture is required before game adoption.
"""
import base64,hashlib,io,math,time
from PIL import Image
from web_touch_cdp_surface import verify_same_target
METHOD="CDP Page.startScreencast PNG"
def validate_event(event,inner,expected,not_before,session_floor=0,raw_sink=None):
    assert isinstance(event,dict),event
    session=event.get("sessionId")
    assert type(session) is int and session>session_floor,("stale session",session,session_floor)
    meta=event.get("metadata")
    assert isinstance(meta,dict),meta
    for key in ("deviceWidth","deviceHeight","pageScaleFactor","offsetTop","scrollOffsetX","scrollOffsetY","timestamp"):
        n=meta.get(key);assert type(n) in (float,int) and math.isfinite(n),(key,meta)
    assert abs(meta["deviceWidth"]-inner[0])<=1.5 and abs(meta["deviceHeight"]-inner[1])<=1.5,meta
    assert abs(meta["pageScaleFactor"]-1.)<=1e-5 and abs(meta["offsetTop"])<=1.5 and abs(meta["scrollOffsetX"])<=1.5 and abs(meta["scrollOffsetY"])<=1.5,meta
    # Chromium's timestamp is receipt/metadata creation, not the underlying
    # engine simulation time. The fixture additionally verifies exact pixels.
    assert not_before<=meta["timestamp"]<=time.time()+1.,("stale/future frame event",meta,not_before)
    data=event.get("data");limit=expected[0]*expected[1]*4+1024*1024
    assert isinstance(data,str) and len(data)<=4*((limit+2)//3),"invalid actual PNG representation"
    raw=base64.b64decode(data,validate=True)
    assert 0<len(raw)<=limit
    if raw_sink is not None:raw_sink(raw)
    with Image.open(io.BytesIO(raw)) as im:
        assert im.format=="PNG";size=list(im.size);im.verify()
    with Image.open(io.BytesIO(raw)) as im:im.load()
    assert size==expected,("actual compositor PNG must retain native device pixels",size,expected)
    return raw,meta,session
def capture_screencast_surface(page,cdp,inner,visual,dpr,session_floor=0,raw_sink=None,phase_sink=None):
    started=time.monotonic()
    def phase(name,**details):
        if phase_sink is not None:phase_sink({"phase":name,"elapsed_seconds":time.monotonic()-started,**details})
    target=cdp.send("Target.getTargetInfo")["targetInfo"]
    assert target["type"]=="page" and target["url"]==page.url and target["targetId"],target
    metrics=cdp.send("Page.getLayoutMetrics")["cssVisualViewport"];vw,vh=visual[:2]
    assert abs(metrics["clientWidth"]-vw)<=1.5 and abs(metrics["clientHeight"]-vh)<=1.5 and abs(metrics["scale"]-1.)<=1e-5,(metrics,visual)
    raf=page.evaluate("() => new Promise(resolve => requestAnimationFrame(t => resolve(t)))")
    assert type(raf) in (float,int) and math.isfinite(raf) and raf>=0
    expected=[round(n*dpr) for n in inner]
    assert math.isfinite(dpr) and dpr>0 and min(expected)>0
    # One start, accept the first delivered frame only. No screenshot fallback,
    # filtering for pretty frames, or second stream attempt after failure.
    frames=[];visible=[]
    def on_frame(event):
        if not frames:frames.append(event)
    def on_visible(event):visible.append(event)
    cdp.on("Page.screencastFrame",on_frame);cdp.on("Page.screencastVisibilityChanged",on_visible)
    try:
        not_before=time.time()
        phase("stream_start_requested",target_id=target["targetId"],expected_pixel_size=expected)
        cdp.send("Page.startScreencast",{"format":"png","maxWidth":expected[0],"maxHeight":expected[1],"everyNthFrame":1})
        phase("stream_start_acknowledged")
        while not frames or not visible:page.wait_for_timeout(20)
        assert visible[0].get("visible") is True and visible[-1].get("visible") is True,visible
        raw,meta,session=validate_event(frames[0],inner,expected,not_before,session_floor,raw_sink)
        result={"actual_capture_method":METHOD,"target_id":target["targetId"],"url":target["url"],"actual_raf_time":raf,"actual_css_visual_metrics":metrics,"actual_device_dpr":dpr,"expected_pixel_size":expected,"actual_pixel_size":expected,"actual_screencast_metadata":meta,"actual_screencast_session_id":session,"actual_screencast_start_epoch":not_before,"actual_screencast_visible":list(visible)}
        phase("native_frame_validated",raw_sha256=hashlib.sha256(raw).hexdigest(),raw_bytes=len(raw),actual_capture=dict(result))
        phase("frame_ack_requested",actual_screencast_session_id=session)
        cdp.send("Page.screencastFrameAck",{"sessionId":session})
        phase("frame_acknowledged",actual_screencast_session_id=session)
        phase("stream_stop_requested")
        cdp.send("Page.stopScreencast")
        phase("stream_stop_acknowledged")
        result["actual_screencast_visible"]=list(visible)
        verify_same_target(page,cdp,result)
        phase("same_target_verified",target_id=target["targetId"])
        return raw,result
    finally:
        # Never issue an unbounded follow-up command on timeout: the caller
        # closes the failed target. Successful path already stopped stream.
        cdp.remove_listener("Page.screencastFrame",on_frame)
        cdp.remove_listener("Page.screencastVisibilityChanged",on_visible)
