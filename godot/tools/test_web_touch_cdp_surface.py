"""Deterministic CDP surface witness controls; no actual browser claim."""
import base64,io,time,unittest
from PIL import Image
from web_touch_cdp_surface import capture_page_surface,verify_same_target,screenshot_deadline,METHOD
URL="http://127.0.0.1:8123/fixture"
class Page:
    url=URL
    def evaluate(self,script):
        assert "requestAnimationFrame" in script
        return 12.5
def png(size,fmt="PNG"):
    f=io.BytesIO();Image.new("RGB",size,(22,44,66)).save(f,format=fmt);return base64.b64encode(f.getvalue()).decode()
class CDP:
    def __init__(self):self.target={"type":"page","url":URL,"targetId":"actual-session-target"};self.metrics={"clientWidth":60,"clientHeight":40,"scale":1};self.data=png((120,80));self.calls=[]
    def send(self,name,args=None):
        self.calls.append((name,args))
        if name=="Target.getTargetInfo":return {"targetInfo":dict(self.target)}
        if name=="Page.getLayoutMetrics":return {"cssVisualViewport":dict(self.metrics)}
        if name=="Page.captureScreenshot":
            assert args=={"format":"png","fromSurface":True,"captureBeyondViewport":False,"optimizeForSpeed":True}
            return {"data":self.data}
        raise AssertionError(name)
class TestSurface(unittest.TestCase):
    def capture(self,c):return capture_page_surface(Page(),c,[60,40],[60,40,0,0],2)
    def test_exact_png_full_device_same_target_one_command(self):
        c=CDP();raw,r=self.capture(c);verify_same_target(Page(),c,r)
        self.assertEqual(r["actual_capture_method"],METHOD);self.assertEqual(r["actual_pixel_size"],[120,80])
        self.assertEqual(r["target_id"],"actual-session-target");self.assertEqual(raw,base64.b64decode(c.data))
        self.assertEqual(sum(name=="Page.captureScreenshot" for name,_ in c.calls),1)
    def test_wrong_target_rejected_before_capture(self):
        c=CDP();c.target["url"]="http://127.0.0.1/other"
        with self.assertRaises(AssertionError):self.capture(c)
        self.assertNotIn("Page.captureScreenshot",[n for n,_ in c.calls])
    def test_changed_target_after_rejected(self):
        c=CDP();_,r=self.capture(c);c.target["targetId"]="other"
        with self.assertRaises(AssertionError):verify_same_target(Page(),c,r)
    def test_wrong_layout_or_scale_rejected(self):
        c=CDP();c.metrics["scale"]=.75
        with self.assertRaises(AssertionError):self.capture(c)
    def test_wrong_device_dimensions_rejected(self):
        c=CDP();c.data=png((60,40))
        with self.assertRaises(AssertionError):self.capture(c)
    def test_non_png_rejected(self):
        c=CDP();c.data=png((120,80),"JPEG")
        with self.assertRaises(AssertionError):self.capture(c)
    def test_bad_base64_rejected(self):
        c=CDP();c.data="bad!"
        with self.assertRaises(Exception):self.capture(c)
    def test_bounded_deadline_and_cleanup(self):
        import signal
        with self.assertRaises(TimeoutError):
            with screenshot_deadline(.01):time.sleep(.1)
        self.assertEqual(signal.getitimer(signal.ITIMER_REAL),(0.,0.))
if __name__=="__main__":unittest.main(verbosity=2)
