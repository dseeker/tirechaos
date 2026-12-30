#!/usr/bin/env python3
"""Synthetic platform-independent aggregate regression, not browser/game evidence."""
import copy,hashlib,json,pathlib,tempfile,unittest
from PIL import Image,UnidentifiedImageError
from verify_web_touch_partition import RUNTIME,RTREE,verify_route,sha_file
QA="a"*40
TARGET="synthetic-cdp-target"
def request(w,h):
    return {"width":w,"height":h,"deviceScaleFactor":2,"mobile":True,"screenWidth":w,"screenHeight":h,"screenOrientation":{"type":"landscapePrimary" if w>h else "portraitPrimary","angle":90 if w>h else 0}}
def binding(w,h,phase,url):
    return {"phase":phase,"method":"CDP Emulation.setDeviceMetricsOverride","target_id":TARGET,"url_at_binding":url,"actual_same_target_after_binding":True,"requested":request(w,h)}
def fixture(folder,group):
    browser=folder/"browser";browser.mkdir()
    files={n:{"bytes":3 if n.endswith(("html","js")) else 2*1024*1024,"sha256":hashlib.sha256(n.encode()).hexdigest()} for n in ("index.html","index.js","index.pck","index.wasm")}
    bodies=[];paced=[]
    for n,f in files.items():
        small=n.endswith(("html","js"))
        bodies.append({"path":n,"expected":f,"actual_sha256":f["sha256"],"actual_bytes":f["bytes"],"actual_status":200,"loading_finished":True,"loading_failed":False,"cached":False,"small_body_retrieved":small,"small_body_hard_cap":1024*1024,"stream_enabled":not small,"streamed_bytes":0 if small else f["bytes"],"stream_events":0 if small else 2})
        if not small:
            count=(f["bytes"]+65535)//65536
            paced.append({"path":n,"complete":True,"actual_bytes_written":f["bytes"],"actual_sha256_written":f["sha256"],"chunk_bytes":65536,"requested_inter_chunk_delay_seconds":.002,"chunks":count,"delay_calls":count-1,"qa_transport_pace_only":True,"not_real_load_or_gpu_performance":True})
    state={"renderer":"gl_compatibility","physics_engine":"Jolt Physics","physics_hz":120,"settings_values":{"quality":2},"actual_render_scale_3d":1.0,"scene_instance_id":11,"world_instance_id":22}
    labels=["actual-responsive-owner-ready","actual-control-hub-open","actual-control-hub-visible","actual-rotation-820x1180","actual-rotation-1180x820","actual-control-career-selection","actual-control-career-return","actual-touch-copy-runtime-ready"]
    evidence=[{"label":n,"actual":{"q":{"state":state}}} for n in labels]
    evidence[-1]["actual_touch_copy_proof"]={"expected":False,"actual_feature":{"runtime_effective":False,"saved":False,"default_on":False},"actual_existing_main_menu_label":"MAIN MENU [F8]"}
    rotation=[];screens=[];attempts=[];url="http://127.0.0.1:8123/fixture";bindings=[binding(1180,820,"initial-before-navigation","about:blank")]
    for j,(w,h) in enumerate(((820,1180),(1180,820))):
        seq=10+j*10;back=[2*w,2*h]
        samples=[{"consistent":True,"seq":seq+i,"frame":seq+i,"inner":[w,h],"actual_responsive_owner":{"requested":False,"expected_layout":"legacy","actual_owner":None},"actual_minimum_target":86 if w<h else 60,"expected_minimum_logical":86 if w<h else 60,"backing":back,"root_backing":back,"shell_backing":back} for i in (1,2)]
        rotation.append({"requested_css_size":[w,h],"accepted":True,"before_seq":seq,"first_settled_seq":seq+1,"final_settled_seq":seq+2,"before_frame":seq,"final_frame":seq+2,"actual_owner_before":None,"actual_owner_after":None,"samples":samples})
        bindings.append(binding(w,h,"actual-rotation",url))
        label="synthetic-layout-"+str(j);path=browser/(label+".png");Image.new("RGB",tuple(back),(30+j,70,100)).save(path)
        digest=sha_file(path)
        cap={"status":"GREEN","actual_capture_method":"CDP Page.captureScreenshot fromSurface","target_id":TARGET,"url":url,"actual_pixel_size":back,"expected_pixel_size":back,"actual_device_dpr":2,"image_sha256":digest,"original_timeout_seconds":120,"actual_capture_elapsed_seconds":1.0,"before_seq":seq+2,"before_frame":seq+2,"fresh_seq":seq+3,"fresh_frame":seq+3,"after_seq":seq+4,"after_frame":seq+4}
        read=lambda frame:{"viewport":{"inner":[w,h]},"canvas":{"backing":back},"q":{"seq":frame,"state":{**state,"frame":frame}}}
        screens.append({"path":path.name,"sha256":digest,"pixel_size":back,"actual_surface_capture":cap,"actual_readback":read(seq+3),"actual_readback_after":read(seq+4)})
        attempts.append({"label":label,"status":"GREEN"})
    x={"status":"GREEN","actual_group_complete":True,"route_group":group,"profile":"dedicated-ipad","runtime_commit":RUNTIME,"runtime_tree":RTREE,"qa_commit":QA,"layout_arm":"default" if group=="layout-default" else "negative","source_export_exact_after":True,"actual_hardware_ipad":False,"public_media_eligible":False,"actual_completed_geographic_stages":[],"actual_capture_profile":"existing-from-surface","actual_native_screen_initial":None,"requested_mode_ids":[],"actual_completed_mode_ids":[],"actual_touch_core":False,"actual_same_origin_persistence":False,"actual_all_modes":False,"actual_browser_response_sha256":bodies,"actual_cdp_stream_report":{"stream_errors":[]},"actual_initial_paced_large_responses":paced,"actual_actions":[{"synthetic":True}],"actual_measured_touch_targets":[{"qualifies":True}],"actual_state_evidence":evidence,"actual_dom_cancel_witnesses":[{"synthetic":True}],"actual_device_metrics_bindings":bindings,"actual_rotation_witnesses":rotation,"actual_action_sheet_scroll_witnesses":[],"actual_screenshots":screens,"actual_screenshot_attempts":attempts}
    return x,{"files":files}
class AggregateRotationTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.folder=pathlib.Path(self.temp.name);self.group="layout-default"
        self.x,self.seal=fixture(self.folder,self.group)
    def tearDown(self):self.temp.cleanup()
    def verify(self):
        report=self.folder/"browser/actual-touch-e2e.json";report.write_text(json.dumps(self.x))
        result=verify_route(self.folder,self.group,self.seal,QA)
        self.assertEqual(result["actual_route_report_sha256"],sha_file(report))
        self.assertEqual(result["actual_screenshots"],2)
        return result
    def test_default_rotation_preserves_path_digest_and_full_png_decode(self):
        self.assertEqual(self.verify()["status"],"GREEN")
    def test_negative_rotation_preserves_path_digest_and_full_png_decode(self):
        self.group="layout-negative";self.x["route_group"]=self.group;self.x["layout_arm"]="negative"
        self.assertEqual(self.verify()["status"],"GREEN")
    def test_wrong_png_digest_rejected(self):
        self.x["actual_screenshots"][0]["sha256"]="0"*64
        with self.assertRaises(AssertionError):self.verify()
    def test_valid_header_corrupt_png_even_with_matching_hash_rejected(self):
        row=self.x["actual_screenshots"][0];p=self.folder/"browser"/row["path"]
        p.write_bytes(p.read_bytes()[:24]+b"not-real-PNG-chunks")
        row["sha256"]=row["actual_surface_capture"]["image_sha256"]=sha_file(p)
        with self.assertRaises((AssertionError,UnidentifiedImageError,OSError,SyntaxError,ValueError)):self.verify()
    def test_wrong_same_target_rejected(self):
        self.x["actual_screenshots"][0]["actual_surface_capture"]["target_id"]="different"
        with self.assertRaises(AssertionError):self.verify()
    def test_missing_initial_binding_rejected(self):
        self.x["actual_device_metrics_bindings"].pop(0)
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_rotation_owner_rejected(self):
        self.x["actual_rotation_witnesses"][0]["samples"][-1]["actual_responsive_owner"]["requested"]=True
        with self.assertRaises(AssertionError):self.verify()
    def test_wrong_runtime_rejected(self):
        self.x["runtime_commit"]="0"*40
        with self.assertRaises(AssertionError):self.verify()
if __name__=="__main__":unittest.main(verbosity=2)
