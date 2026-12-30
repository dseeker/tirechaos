"""Synthetic aggregate transport controls only; no actual Web or hardware proof."""
import copy,hashlib,json,pathlib,tempfile,unittest
from PIL import Image
from verify_web_touch_partition import screen_manifest
class IndependentSwissCaptureControls(unittest.TestCase):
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
        cap={"status":"GREEN","actual_capture_method":"CDP Page.startScreencast PNG; browser Target.detachFromTarget","target_id":"test-target","url":"synthetic","actual_native_screen":copy.deepcopy(self.native),"actual_screencast_session_id":1,"actual_screencast_metadata":{"deviceWidth":1180,"deviceHeight":820,"pageScaleFactor":1.,"offsetTop":0,"scrollOffsetX":0,"scrollOffsetY":0,"timestamp":100.5},"actual_screencast_start_epoch":100.,"actual_screencast_visible":[{"visible":True}],"label":"geographic-4-map-ready","actual_pixel_size":[2360,1640],"expected_pixel_size":[2360,1640],"actual_device_dpr":2,"image_sha256":self.digest,"original_timeout_seconds":120,"actual_capture_elapsed_seconds":1.,"before_seq":1,"before_frame":1,"fresh_seq":2,"fresh_frame":2,"after_seq":3,"after_frame":3}
        cap.update(actual_outer_capture_session_id="outer-capture",actual_browser_attach_event={"sessionId":"outer-capture","targetInfo":{"targetId":"test-target","type":"page"},"waitingForDebugger":False},actual_raw_sha256=self.digest,actual_native_frame_validated=True,actual_frame_acknowledged=True,actual_frame_ack_response={},actual_browser_detached=True,actual_browser_detach_command="Target.detachFromTarget",actual_browser_detach_response={},actual_detached_event={"sessionId":"outer-capture","targetId":"test-target"},actual_stale_session_protocol_error="No session with given id",actual_main_session_still_live=True,actual_main_target_after={"type":"page","targetId":"test-target","url":"synthetic"},actual_browser_target_after={"type":"page","targetId":"test-target","url":"synthetic"})
        keys=("actual_capture_method","target_id","url","actual_device_dpr","expected_pixel_size","actual_pixel_size","actual_screencast_metadata","actual_screencast_session_id","actual_screencast_start_epoch","actual_outer_capture_session_id","actual_browser_attach_event","actual_raw_sha256")
        one={k:copy.deepcopy(cap[k]) for k in keys};one.update(actual_native_frame_validated=True,actual_frame_acknowledged=False,actual_browser_detached=False)
        two=copy.deepcopy(one);two.update(actual_frame_acknowledged=True,actual_frame_ack_response={})
        three=copy.deepcopy(two);three.update({k:copy.deepcopy(cap[k]) for k in ("actual_browser_detached","actual_browser_detach_command","actual_browser_detach_response","actual_detached_event","actual_stale_session_protocol_error")})
        four=copy.deepcopy(three);four.update({k:copy.deepcopy(cap[k]) for k in ("actual_main_session_still_live","actual_main_target_after","actual_browser_target_after")})
        self.phases=[{"phase":n,"elapsed_seconds":i/10.,"actual_capture":v} for i,(n,v) in enumerate(zip(("native_frame_validated","frame_acknowledged","browser_detach_verified","same_main_target_verified"),(one,two,three,four)))]
        self.phases.append({"phase":"post_frame_verified","elapsed_seconds":.8,"target_id":cap["target_id"],"actual_after_seq":3,"actual_after_frame":3})
        cap.update(actual_capture_phase_trace=self.phases,actual_capture_last_phase="post_frame_verified",actual_capture_phase_sidecar="geographic-4-map-ready-capture-phases.json")
        self.row={"path":self.image.name,"sha256":self.digest,"pixel_size":[2360,1640],"actual_readback":before,"actual_readback_after":after,"actual_surface_capture":cap}
        self.persist_phases()
    def persist_phases(self):
        cap=self.row["actual_surface_capture"];side=self.folder/cap["actual_capture_phase_sidecar"]
        side.write_text(json.dumps({"label":cap["label"],"status":"UNQUALIFIED_PHASE_EVIDENCE","actual_native_screen_initial":self.native,"source_before_seq":cap["before_seq"],"source_before_frame":cap["before_frame"],"phases":self.phases}))
        cap["actual_capture_phase_sidecar_sha256"]=hashlib.sha256(side.read_bytes()).hexdigest()
    def verify(self,rows=None):
        screen_manifest(rows or [self.row],self.folder,True,self.native,True)
    def test_exact_native_independent(self):self.verify()
    def test_original_method_not_independent(self):
        self.row["actual_surface_capture"]["actual_capture_method"]="CDP Page.startScreencast PNG"
        with self.assertRaises(AssertionError):self.verify()
    def test_stale_outer_id_rejected(self):
        with self.assertRaises(AssertionError):self.verify([self.row,copy.deepcopy(self.row)])
    def test_missing_detach_phase(self):
        del self.phases[2];self.persist_phases()
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_actual_detach_event(self):
        for v in self.phases[2:4]:v["actual_capture"]["actual_detached_event"]["targetId"]="other"
        self.row["actual_surface_capture"]["actual_detached_event"]["targetId"]="other";self.persist_phases()
        with self.assertRaises(AssertionError):self.verify()
    def test_stale_session_must_reject_actual_protocol(self):
        for v in self.phases[2:4]:v["actual_capture"]["actual_stale_session_protocol_error"]="local closure"
        self.row["actual_surface_capture"]["actual_stale_session_protocol_error"]="local closure";self.persist_phases()
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_main_target_after_detach(self):
        self.phases[3]["actual_capture"]["actual_main_target_after"]["targetId"]="other"
        self.row["actual_surface_capture"]["actual_main_target_after"]["targetId"]="other";self.persist_phases()
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_native_backing(self):
        self.row["actual_readback_after"]["canvas"]["backing"]=[1180,820]
        with self.assertRaises(AssertionError):self.verify()
if __name__=="__main__":unittest.main()
