"""Actual nested capture-only CDP session, source-backed browser detach.

Only a tiny actual pinned transport fixture qualifies this experiment. No
game integration, no stop-command fallback, no renderer resume call.
"""
import json,math,time,hashlib
from web_touch_cdp_screencast import validate_event
METHOD="CDP Page.startScreencast PNG; browser Target.detachFromTarget"
class CaptureOnlyTarget:
    def __init__(self,page,browser_cdp,target_id):
        self.page=page;self.browser=browser_cdp;self.target=target_id;self.session_id=None
        self.attach_rows=[];self.detach_rows=[];self.responses={};self.listeners={};self.serial=0
        self.browser.on("Target.attachedToTarget",self._attached)
        self.browser.on("Target.detachedFromTarget",self._detached)
        self.browser.on("Target.receivedMessageFromTarget",self._received)
        ans=self.browser.send("Target.attachToTarget",{"targetId":target_id,"flatten":False})
        self.session_id=ans["sessionId"];assert self.session_id
        while not any(r.get("sessionId")==self.session_id for r in self.attach_rows):self.page.wait_for_timeout(20)
        rows=[r for r in self.attach_rows if r.get("sessionId")==self.session_id]
        assert len(rows)==1 and rows[0]["targetInfo"]["targetId"]==target_id and rows[0]["targetInfo"]["type"]=="page" and rows[0]["waitingForDebugger"] is False,rows
        self.actual_attach=rows[0]
    def _attached(self,row):self.attach_rows.append(row)
    def _detached(self,row):self.detach_rows.append(row)
    def _received(self,row):
        if row.get("sessionId")!=self.session_id:return
        assert row.get("targetId",self.target)==self.target,row
        msg=json.loads(row["message"])
        if "id" in msg:
            assert msg["id"] not in self.responses,msg
            self.responses[msg["id"]]=msg
        elif "method" in msg:
            for fn in list(self.listeners.get(msg["method"],[])):fn(msg.get("params",{}))
    def send(self,method,params=None):
        self.serial+=1;ident=self.serial
        envelope={"id":ident,"method":method,"params":params or {}}
        self.browser.send("Target.sendMessageToTarget",{"sessionId":self.session_id,"message":json.dumps(envelope)})
        while ident not in self.responses:self.page.wait_for_timeout(20)
        ans=self.responses.pop(ident)
        assert "error" not in ans and "result" in ans,(method,ans)
        return ans["result"]
    def on(self,method,fn):self.listeners.setdefault(method,[]).append(fn)
    def remove_listener(self,method,fn):self.listeners[method].remove(fn)
    def detach_verified(self):
        # Do not use Playwright CDPSession.detach() here: 1.62 first sends
        # Runtime.runIfWaitingForDebugger to renderer. This is the actual
        # browser Target handler's directly acknowledged detach command.
        assert not self.detach_rows or not any(r.get("sessionId")==self.session_id for r in self.detach_rows)
        ack=self.browser.send("Target.detachFromTarget",{"sessionId":self.session_id});assert ack=={},ack
        while not any(r.get("sessionId")==self.session_id for r in self.detach_rows):self.page.wait_for_timeout(20)
        rows=[r for r in self.detach_rows if r.get("sessionId")==self.session_id]
        assert len(rows)==1 and rows[0].get("targetId")==self.target,rows
        # Actual browser protocol rejection, not an already-closed local
        # Playwright wrapper. The parent browser connection stays live.
        request={"sessionId":self.session_id,"message":json.dumps({"id":self.serial+1,"method":"Target.getTargetInfo","params":{}})}
        try:self.browser.send("Target.sendMessageToTarget",request)
        except Exception as exc:
            err=str(exc);assert "No session with given id" in err,err
        else:raise AssertionError("detached browser session still accepts commands")
        self.browser.remove_listener("Target.attachedToTarget",self._attached)
        self.browser.remove_listener("Target.detachedFromTarget",self._detached)
        self.browser.remove_listener("Target.receivedMessageFromTarget",self._received)
        return {"actual_browser_detach_command":"Target.detachFromTarget","actual_browser_detach_response":ack,"actual_detached_event":rows[0],"actual_stale_session_protocol_error":err}
def capture_independent_screencast(page,main_cdp,browser_cdp,inner,visual,dpr,raw_sink=None,record_sink=None):
    main=main_cdp.send("Target.getTargetInfo")["targetInfo"]
    assert main["type"]=="page" and main["url"]==page.url and main["targetId"],main
    child=CaptureOnlyTarget(page,browser_cdp,main["targetId"])
    target=child.send("Target.getTargetInfo")["targetInfo"]
    assert target["type"]=="page" and target["url"]==main["url"] and target["targetId"]==main["targetId"],target
    metrics=child.send("Page.getLayoutMetrics")["cssVisualViewport"];vw,vh=visual[:2]
    assert abs(metrics["clientWidth"]-vw)<=1.5 and abs(metrics["clientHeight"]-vh)<=1.5 and abs(metrics["scale"]-1.)<=1e-5,(metrics,visual)
    raf=page.evaluate("() => new Promise(resolve => requestAnimationFrame(t => resolve(t)))")
    assert type(raf) in (float,int) and math.isfinite(raf) and raf>=0
    expected=[round(n*dpr) for n in inner]
    assert math.isfinite(dpr) and dpr>0 and min(expected)>0
    frames=[];visible=[]
    def on_frame(event):
        if not frames:frames.append(event)
    def on_visible(event):visible.append(event)
    child.on("Page.screencastFrame",on_frame);child.on("Page.screencastVisibilityChanged",on_visible)
    not_before=time.time()
    child.send("Page.startScreencast",{"format":"png","maxWidth":expected[0],"maxHeight":expected[1],"everyNthFrame":1})
    while not frames or not visible:page.wait_for_timeout(20)
    assert visible and all(r.get("visible") is True for r in visible),visible
    raw,meta,session=validate_event(frames[0],inner,expected,not_before,0,raw_sink)
    result={"actual_capture_method":METHOD,"target_id":target["targetId"],"url":target["url"],"actual_raf_time":raf,"actual_css_visual_metrics":metrics,"actual_device_dpr":dpr,"expected_pixel_size":expected,"actual_pixel_size":expected,"actual_screencast_metadata":meta,"actual_screencast_session_id":session,"actual_screencast_start_epoch":not_before,"actual_screencast_visible":list(visible),"actual_outer_capture_session_id":child.session_id,"actual_browser_attach_event":child.actual_attach,"actual_raw_sha256":hashlib.sha256(raw).hexdigest(),"actual_native_frame_validated":True,"actual_frame_acknowledged":False,"actual_browser_detached":False}
    if record_sink:record_sink(result)
    ack=child.send("Page.screencastFrameAck",{"sessionId":session});assert ack=={},ack
    result.update(actual_frame_acknowledged=True,actual_frame_ack_response=ack)
    if record_sink:record_sink(result)
    child.remove_listener("Page.screencastFrame",on_frame);child.remove_listener("Page.screencastVisibilityChanged",on_visible)
    # Preselected genuine browser-side lifecycle boundary; never call
    # Page.stopScreencast or retry after a failed stop.
    result.update(child.detach_verified());result["actual_browser_detached"]=True
    if record_sink:record_sink(result)
    main_after=main_cdp.send("Target.getTargetInfo")["targetInfo"]
    browser_after=browser_cdp.send("Target.getTargetInfo",{"targetId":main["targetId"]})["targetInfo"]
    assert all(r["type"]=="page" and r["targetId"]==main["targetId"] and r["url"]==main["url"]==page.url for r in (main_after,browser_after))
    result.update(actual_main_session_still_live=True,actual_main_target_after=main_after,actual_browser_target_after=browser_after)
    if record_sink:record_sink(result)
    return raw,result
