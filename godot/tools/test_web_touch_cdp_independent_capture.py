"""Synthetic controls for exact independent session cleanup contract only."""
import base64,io,json,time,unittest
from PIL import Image
from web_touch_cdp_independent_capture import capture_independent_screencast
class Page:
    url="about:synthetic"
    def evaluate(self,_):return 1.
    def wait_for_timeout(self,_):raise AssertionError("all synthetic protocol events must arrive")
class Main:
    def __init__(self):self.calls=[]
    def send(self,name,args=None):
        self.calls.append(name);return {"targetInfo":{"type":"page","targetId":"page","url":Page.url}}
class Parent:
    def __init__(self,fail=None):
        self.fail=fail;self.listeners={};self.calls=[];self.inner=[];self.attached=False
        f=io.BytesIO();Image.new("RGB",(8,6),(17,34,51)).save(f,format="PNG");self.raw=f.getvalue()
    def on(self,name,fn):self.listeners[name]=fn
    def remove_listener(self,name,fn):assert self.listeners.pop(name)==fn
    def event(self,name,row):self.listeners[name](row)
    def inner_event(self,msg):
        self.event("Target.receivedMessageFromTarget",{"sessionId":"outer","targetId":"page","message":json.dumps(msg)})
    def send(self,name,args=None):
        self.calls.append(name);args=args or {}
        if name=="Target.attachToTarget":
            assert args=={"targetId":"page","flatten":False}
            self.attached=True
            self.event("Target.attachedToTarget",{"sessionId":"outer","targetInfo":{"targetId":"wrong" if self.fail=="attach" else "page","type":"page"},"waitingForDebugger":False})
            return {"sessionId":"outer"}
        if name=="Target.sendMessageToTarget":
            assert args["sessionId"]=="outer"
            if not self.attached:
                if self.fail=="stale":return {}
                raise RuntimeError("No session with given id")
            msg=json.loads(args["message"]);method=msg["method"];self.inner.append(method)
            result={}
            if method=="Target.getTargetInfo":result={"targetInfo":{"type":"page","targetId":"wrong" if self.fail=="target" else "page","url":Page.url}}
            if method=="Page.getLayoutMetrics":result={"cssVisualViewport":{"clientWidth":4,"clientHeight":3,"scale":1.}}
            if method=="Page.startScreencast":
                self.inner_event({"method":"Page.screencastVisibilityChanged","params":{"visible":True}})
                self.inner_event({"method":"Page.screencastFrame","params":{"sessionId":1,"metadata":{"deviceWidth":4,"deviceHeight":3,"pageScaleFactor":1.,"offsetTop":0,"scrollOffsetX":0,"scrollOffsetY":0,"timestamp":time.time()},"data":base64.b64encode(b"invalid" if self.fail=="png" else self.raw).decode()}})
            if method=="Page.screencastFrameAck" and self.fail=="ack":
                self.inner_event({"id":msg["id"],"error":{"message":"synthetic ack failure"}});return {}
            self.inner_event({"id":msg["id"],"result":result});return {}
        if name=="Target.detachFromTarget":
            assert args=={"sessionId":"outer"}
            if self.fail=="detach":raise TimeoutError("synthetic detach blocked")
            self.attached=False
            self.event("Target.detachedFromTarget",{"sessionId":"outer","targetId":"wrong" if self.fail=="event" else "page"})
            return {}
        if name=="Target.getTargetInfo":
            return {"targetInfo":{"type":"page","targetId":"page","url":Page.url}}
        raise AssertionError(name)
class Controls(unittest.TestCase):
    def run_capture(self,parent):
        self.main=Main();self.partial=[]
        return capture_independent_screencast(Page(),self.main,parent,[4,3],[4,3,0,0],2,record_sink=lambda x:self.partial.append(dict(x)))
    def test_exact_detach(self):
        p=Parent();raw,r=self.run_capture(p)
        self.assertEqual(raw,p.raw);self.assertTrue(r["actual_browser_detached"] and r["actual_main_session_still_live"]);self.assertFalse(p.attached)
        self.assertEqual(p.calls.count("Target.attachToTarget"),1);self.assertEqual(p.calls.count("Target.detachFromTarget"),1)
        self.assertNotIn("Page.stopScreencast",p.inner);self.assertNotIn("Runtime.runIfWaitingForDebugger",p.inner)
    def test_wrong_attach_target(self):
        with self.assertRaises(AssertionError):self.run_capture(Parent("attach"))
    def test_wrong_child_target(self):
        with self.assertRaises(AssertionError):self.run_capture(Parent("target"))
    def test_invalid_png_never_ack(self):
        p=Parent("png")
        with self.assertRaises((AssertionError,OSError)):self.run_capture(p)
        self.assertNotIn("Page.screencastFrameAck",p.inner)
    def test_ack_failure_no_detach_commit(self):
        p=Parent("ack")
        with self.assertRaises(AssertionError):self.run_capture(p)
        self.assertFalse(self.partial[-1]["actual_frame_acknowledged"]);self.assertNotIn("Target.detachFromTarget",p.calls)
    def test_detach_timeout_not_green(self):
        p=Parent("detach")
        with self.assertRaises(TimeoutError):self.run_capture(p)
        self.assertTrue(self.partial[-1]["actual_frame_acknowledged"]);self.assertFalse(self.partial[-1]["actual_browser_detached"])
    def test_wrong_detach_event(self):
        with self.assertRaises(AssertionError):self.run_capture(Parent("event"))
    def test_stale_session_not_rejected(self):
        with self.assertRaises(AssertionError):self.run_capture(Parent("stale"))
if __name__=="__main__":unittest.main()
