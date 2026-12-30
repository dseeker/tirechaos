"""Synthetic aggregate transport controls only; no actual Web or hardware proof."""
import copy,hashlib,json,pathlib,tempfile,unittest
from PIL import Image
from verify_web_touch_partition import screen_manifest
class GeoCaptureControls(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp=tempfile.TemporaryDirectory()
        cls.folder=pathlib.Path(cls.temp.name)
        cls.image=cls.folder/"geographic-4-map-ready.png"
        Image.new("RGB",(2360,1640),(17,34,51)).save(cls.image)
        cls.digest=hashlib.sha256(cls.image.read_bytes()).hexdigest()
    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()
    def setUp(self):
        self.native=[{"devicePixelRatio":2,"width":1180,"height":820}]
        state={"scene_instance_id":1,"world_instance_id":2,"actual_geographic_stage":4,"career_mode":3,"body_instance_id":3,"state":"READY","explore_visible":True,"launch_serial":0,"camera_manual_view":0,"body_frozen":True,"frame":2,"actual_render_scale_3d":1.0,"settings_values":{"quality":2},"renderer":"gl_compatibility","physics_engine":"Jolt Physics","physics_hz":120}
        before={"q":{"seq":2,"state":state},"viewport":{"inner":[1180,820],"dpr":2},"canvas":{"backing":[2360,1640]}}
        after=copy.deepcopy(before);after["q"]["seq"]=3;after["q"]["state"]["frame"]=3
        cap={"status":"GREEN","actual_capture_method":"CDP Page.startScreencast PNG","target_id":"test-target","url":"synthetic","actual_native_screen":copy.deepcopy(self.native),"actual_screencast_session_id":1,"actual_screencast_metadata":{"deviceWidth":1180,"deviceHeight":820,"pageScaleFactor":1.,"offsetTop":0,"scrollOffsetX":0,"scrollOffsetY":0,"timestamp":100.5},"actual_screencast_start_epoch":100.,"actual_screencast_visible":[{"visible":True}],"label":"geographic-4-map-ready","actual_pixel_size":[2360,1640],"expected_pixel_size":[2360,1640],"actual_device_dpr":2,"image_sha256":self.digest,"original_timeout_seconds":120,"actual_capture_elapsed_seconds":1.,"before_seq":1,"before_frame":1,"fresh_seq":2,"fresh_frame":2,"after_seq":3,"after_frame":3}
        frame_capture={k:copy.deepcopy(cap[k]) for k in ("actual_capture_method","target_id","url","actual_device_dpr","expected_pixel_size","actual_pixel_size","actual_screencast_metadata","actual_screencast_session_id","actual_screencast_start_epoch")}
        names=["stream_start_requested","stream_start_acknowledged","native_frame_validated","frame_ack_requested","frame_acknowledged","stream_stop_requested","stream_stop_acknowledged","same_target_verified","post_frame_verified"]
        self.phases=[{"phase":n,"elapsed_seconds":i/10.} for i,n in enumerate(names)]
        self.phases[2].update(raw_sha256=self.digest,raw_bytes=self.image.stat().st_size,actual_capture=frame_capture)
        for i in (3,4):self.phases[i]["actual_screencast_session_id"]=1
        self.phases[7]["target_id"]=self.phases[8]["target_id"]=cap["target_id"]
        self.phases[8].update(actual_after_seq=3,actual_after_frame=3)
        cap.update(actual_capture_phase_trace=self.phases,actual_capture_last_phase="post_frame_verified",actual_capture_phase_sidecar="geographic-4-map-ready-capture-phases.json")
        self.row={"path":self.image.name,"sha256":self.digest,"pixel_size":[2360,1640],"actual_readback":before,"actual_readback_after":after,"actual_surface_capture":cap}
        self.persist_phases()
    def persist_phases(self):
        cap=self.row["actual_surface_capture"];side=self.folder/cap["actual_capture_phase_sidecar"]
        side.write_text(json.dumps({"label":cap["label"],"status":"UNQUALIFIED_PHASE_EVIDENCE","actual_native_screen_initial":self.native,"source_before_seq":cap["before_seq"],"source_before_frame":cap["before_frame"],"phases":self.phases}))
        cap["actual_capture_phase_sidecar_sha256"]=hashlib.sha256(side.read_bytes()).hexdigest()
    def verify(self,rows=None):
        screen_manifest(rows or [self.row],self.folder,True,self.native)
    def test_exact_native(self):self.verify()
    def test_original_method_not_geographic(self):
        self.row["actual_surface_capture"]["actual_capture_method"]="CDP Page.captureScreenshot fromSurface"
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_native_display(self):
        self.row["actual_surface_capture"]["actual_native_screen"][0]["devicePixelRatio"]=1
        with self.assertRaises(AssertionError):self.verify()
    def test_stale_session(self):
        with self.assertRaises(AssertionError):self.verify([self.row,copy.deepcopy(self.row)])
    def test_hidden_frame(self):
        self.row["actual_surface_capture"]["actual_screencast_visible"].append({"visible":False})
        with self.assertRaises(AssertionError):self.verify()
    def test_stale_metadata(self):
        self.row["actual_surface_capture"]["actual_screencast_metadata"]["timestamp"]=99.
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_canvas(self):
        self.row["actual_readback_after"]["canvas"]["backing"]=[1180,820]
        with self.assertRaises(AssertionError):self.verify()
    def test_missing_stop_ack_even_with_valid_frame(self):
        del self.phases[6]
        self.persist_phases()
        with self.assertRaises(AssertionError):self.verify()
    def test_state_change(self):
        self.row["actual_readback_after"]["q"]["state"]["explore_visible"]=False
        with self.assertRaises(AssertionError):self.verify()
if __name__=="__main__":unittest.main()
