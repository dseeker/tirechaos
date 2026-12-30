"""Strict deterministic controls; not actual browser proof."""
import base64,io,time,unittest
from PIL import Image
from web_touch_cdp_screencast import validate_event
def png(w,h,fmt="PNG"):
    p=io.BytesIO();Image.new("RGB",(w,h),(12,34,56)).save(p,format=fmt)
    return base64.b64encode(p.getvalue()).decode("ascii")
class Controls(unittest.TestCase):
    def setUp(self):
        self.now=time.time()
        self.event={"sessionId":2,"metadata":{"deviceWidth":4,"deviceHeight":3,"pageScaleFactor":1.,"offsetTop":0,"scrollOffsetX":0,"scrollOffsetY":0,"timestamp":self.now},"data":png(8,6)}
    def verify(self):
        return validate_event(self.event,[4,3],[8,6],self.now-.1,1)
    def test_exact_png(self):
        raw,meta,session=self.verify()
        self.assertEqual(raw,base64.b64decode(self.event["data"]));self.assertEqual(session,2)
    def test_stale_session(self):
        self.event["sessionId"]=1
        with self.assertRaises(AssertionError):self.verify()
    def test_stale_time(self):
        self.event["metadata"]["timestamp"]-=1.
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_device_css(self):
        self.event["metadata"]["deviceWidth"]=8
        with self.assertRaises(AssertionError):self.verify()
    def test_zoom(self):
        self.event["metadata"]["pageScaleFactor"]=.5
        with self.assertRaises(AssertionError):self.verify()
    def test_scroll_offset(self):
        self.event["metadata"]["scrollOffsetY"]=10
        with self.assertRaises(AssertionError):self.verify()
    def test_css_only_png(self):
        self.event["data"]=png(4,3)
        with self.assertRaises(AssertionError):self.verify()
    def test_not_png(self):
        self.event["data"]=png(8,6,"JPEG")
        with self.assertRaises(AssertionError):self.verify()
if __name__=="__main__":unittest.main()
