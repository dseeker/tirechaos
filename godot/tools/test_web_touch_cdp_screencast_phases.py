"""Deterministic phase diagnostics only; never browser or game evidence."""
import base64,hashlib,io,time,unittest
from PIL import Image
from web_touch_cdp_screencast import capture_screencast_surface
class FakePage:
    url="about:synthetic"
    def evaluate(self,_):return 1.
    def wait_for_timeout(self,_):raise AssertionError("fixture delivered own frame synchronously")
class FakeCDP:
    def __init__(self,fail=None):
        self.fail=fail;self.listeners={};self.calls=[];self.target_count=0
        data=io.BytesIO();Image.new("RGB",(8,6),(17,34,51)).save(data,format="PNG");self.raw=data.getvalue()
    def on(self,name,fn):self.listeners[name]=fn
    def remove_listener(self,name,fn):assert self.listeners.pop(name)==fn
    def send(self,name,args=None):
        self.calls.append(name)
        if name=="Target.getTargetInfo":
            self.target_count+=1
            return {"targetInfo":{"type":"page","targetId":"other" if self.fail=="target" and self.target_count>1 else "target","url":FakePage.url}}
        if name=="Page.getLayoutMetrics":return {"cssVisualViewport":{"clientWidth":4,"clientHeight":3,"scale":1.}}
        if name=="Page.startScreencast":
            self.listeners["Page.screencastVisibilityChanged"]({"visible":True})
            self.listeners["Page.screencastFrame"]({"sessionId":1,"metadata":{"deviceWidth":4,"deviceHeight":3,"pageScaleFactor":1.,"offsetTop":0,"scrollOffsetX":0,"scrollOffsetY":0,"timestamp":time.time()},"data":base64.b64encode(b"not-a-png" if self.fail=="pixels" else self.raw).decode()})
        elif name=="Page.screencastFrameAck" and self.fail=="ack":raise TimeoutError("synthetic acknowledgment blocked")
        elif name=="Page.stopScreencast" and self.fail=="stop":raise TimeoutError("synthetic stop blocked")
        return {}
class Phases(unittest.TestCase):
    def run_capture(self,cdp):
        self.phases=[];self.raw=[]
        return capture_screencast_surface(FakePage(),cdp,[4,3],[4,3,0,0],2,raw_sink=self.raw.append,phase_sink=self.phases.append)
    def names(self):return [r["phase"] for r in self.phases]
    def test_complete_order(self):
        c=FakeCDP();raw,record=self.run_capture(c)
        self.assertEqual(raw,c.raw);self.assertEqual(record["actual_pixel_size"],[8,6])
        self.assertEqual(self.names(),["stream_start_requested","stream_start_acknowledged","native_frame_validated","frame_ack_requested","frame_acknowledged","stream_stop_requested","stream_stop_acknowledged","same_target_verified"])
        self.assertFalse(c.listeners)
    def test_stop_failure_preserves_raw_metadata_and_ack_but_not_green(self):
        c=FakeCDP("stop")
        with self.assertRaises(TimeoutError):self.run_capture(c)
        self.assertEqual(self.raw,[c.raw]);self.assertEqual(self.phases[2]["raw_sha256"],hashlib.sha256(c.raw).hexdigest())
        self.assertEqual(self.names()[-2:],["frame_acknowledged","stream_stop_requested"])
        self.assertNotIn("stream_stop_acknowledged",self.names());self.assertNotIn("same_target_verified",self.names())
        self.assertEqual(c.calls.count("Page.startScreencast"),1);self.assertEqual(c.calls.count("Page.stopScreencast"),1)
    def test_ack_failure_not_stop(self):
        c=FakeCDP("ack")
        with self.assertRaises(TimeoutError):self.run_capture(c)
        self.assertEqual(self.names()[-1],"frame_ack_requested");self.assertNotIn("frame_acknowledged",self.names());self.assertNotIn("Page.stopScreencast",c.calls)
    def test_wrong_target_after_stop_not_green(self):
        c=FakeCDP("target")
        with self.assertRaises(AssertionError):self.run_capture(c)
        self.assertEqual(self.names()[-1],"stream_stop_acknowledged");self.assertNotIn("same_target_verified",self.names())
    def test_bad_pixels_no_qualified_frame(self):
        c=FakeCDP("pixels")
        with self.assertRaises((AssertionError,OSError)):self.run_capture(c)
        self.assertNotIn("native_frame_validated",self.names());self.assertNotIn("Page.screencastFrameAck",c.calls)
if __name__=="__main__":unittest.main()
