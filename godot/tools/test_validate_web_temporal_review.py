"""Synthetic validator unit fixtures only; not game replay or GPU evidence."""
import base64
import copy
from io import BytesIO
import unittest
from PIL import Image
from validate_web_temporal_review import validate_capture, exact_pose_pairs, validate_engine_console, ENGINE_STRING, ENGINE_IDENTITY, ENGINE_BANNER


def fixture(mode="timing"):
    rows=[]
    f=BytesIO(); Image.new("RGB",(2,2)).save(f,format="PNG")
    png=base64.b64encode(f.getvalue()).decode()
    tf={"origin":[0,0,0],"basis":[[1,0,0],[0,1,0],[0,0,1]]}
    for i in range(120):
        running=i>=60
        row={"phase":"RUNNING" if running else "READY","process_frame":i+2,"physics_frame":i*4,"tick":i if running else 0,"run_id":1 if running else 0,"time_usec":1_000_000+i*33333,"scene_time":i/30,"distance":i*.1 if running else 0,"score":0,"hits":0,"quality":2,"scale":.8,"physics_paused":False,"time_scale":1,"tire":copy.deepcopy(tf),"camera":copy.deepcopy(tf),"velocity":[1,0,0],"angular_velocity":[1,0,0],"viewport":[2,2],"near":.1,"far":10,"fov":60,"world":"fixture-only","engine_version":ENGINE_STRING,"engine_identity":dict(ENGINE_IDENTITY),"render_method":"gl_compatibility","process_delta_seconds":1/15,"environment_clocks":{"world_life_clock":i/120},"shadow":{"backend":"world_ground_projected_mesh","shadow_map_enabled":False,"capacity":14,"peak_queries_per_tick":60,"hero_mesh_visible":False,"oriented_shape_bounds":False}}
        if mode=="images":row.update(png=png,image_process_frame=i+2,image_physics_frame=i*4,image_size=[2,2],terrain_probe_points=[])
        rows.append(row)
    return {"mode":mode,"ready":60,"running":60,"error":"","rows":rows}


def aligned_fixture():
    p=fixture("images")
    ready=p["rows"][59]
    anchor={"process_frame":ready["process_frame"],"physics_frame":ready["physics_frame"]}
    before={"state":"READY","run_id":0,"shots":5,"tick":0,"frozen":True}
    after={"state":"RUNNING","run_id":1,"shots":4,"tick":0,"frozen":False,"velocity":[1,0,0]}
    request={"process_frame":10,"physics_frame":32,"tick":0,"run_id":0,"keycode":32,"echo":False}
    pre=[]
    for i in range(1,7):
        tick=i*8
        pre.append({"tick":tick,"process_frame":anchor["process_frame"]+i,
            "physics_frame":anchor["physics_frame"]+tick,"scene_time":tick/120,
            "distance":tick*.05,"process_delta_seconds":1/15,"environment_clocks":{"world_life_clock":tick/120},"time_scale":1,
            "image_size":[2,2],"png_sha256":"a"*64})
    for i,r in enumerate(p["rows"][60:]):
        tick=56+i*8
        frame=anchor["process_frame"]+7+i
        physics=anchor["physics_frame"]+tick
        r.update(tick=tick,process_frame=frame,physics_frame=physics,scene_time=tick/120,
                 image_process_frame=frame,image_physics_frame=physics)
    p["alignment"]={"mode":"public_space_at_final_ready_draw","start_tick":56,"stride":8,"pre_roll":pre,
        "request_press":dict(request,pressed=True),"request_release":dict(request,pressed=False),
        "launch":dict(anchor,before=before,after=after,time_scale=1,physics_paused=False)}
    return p


class Verify(unittest.TestCase):
    def assert_reject(self,payload,mode="timing"):
        with self.assertRaises((ValueError,TypeError,KeyError)):validate_capture(payload,mode,.8)
    def test_synthetic_timing(self):
        r=validate_capture(fixture(),"timing",.8)
        self.assertEqual(len(r["rows"]),120)
        self.assertTrue(r["timing_valid_for_device_comparison"])
    def test_exact_engine_identity_rejects_old_prefix_or_wrong_structured_build(self):
        for key,value in (("engine_version","4.8.synthetic-only"),("engine_version","4.8.stable.official"),
                          ("engine_identity",dict(ENGINE_IDENTITY,hash="bad")),("engine_identity",dict(ENGINE_IDENTITY,major=True)),
                          ("render_method","forward_plus"),("environment_clocks",{}),("environment_clocks",{"world_life_clock":float("nan")})):
            p=fixture();p["rows"][0][key]=value;self.assert_reject(p)
    def test_independent_console_and_real_gl_fields(self):
        lines=[ENGINE_BANNER,"log: OpenGL API OpenGL ES 3.0 (WebGL 2.0 (OpenGL ES 3.0 Chromium)) - Compatibility - Using Device: WebKit - WebKit WebGL"]
        device={"webgl2_context":True,"gl_version":"WebGL 2.0 (OpenGL ES 3.0 Chromium)",
            "glsl_version":"WebGL GLSL ES 3.00 (OpenGL ES GLSL ES 3.0 Chromium)","browser_version":"synthetic"}
        validate_engine_console(lines,device)
        for events,dev in ((lines[1:],device),(lines+[ENGINE_BANNER],device),
                           ([lines[0],lines[1].replace("Compatibility","Forward+")],device),
                           (lines,dict(device,webgl2_context=False)),(lines,dict(device,gl_version="WebGL 1.0")),
                           (lines,dict(device,glsl_version="WebGL GLSL ES 1.00")),(lines,dict(device,browser_version=""))):
            with self.assertRaises(ValueError):validate_engine_console(events,dev)
    def test_aligned_schedule_and_real_launch_witness(self):
        p=aligned_fixture();w=validate_capture(p,"images",.8,require_aligned=True)
        self.assertEqual(len(w["rows"]),120)
        self.assertEqual(w["rows"][60]["tick"],56)
        self.assertEqual(w["rows"][-1]["tick"],528)
        self.assertEqual(w["alignment"],p["alignment"])
        with self.assertRaises(ValueError):validate_capture(p,"images",.8)
        with self.assertRaises(ValueError):validate_capture(fixture("images"),"images",.8,require_aligned=True)
    def test_aligned_rejects_missed_solver_ticks_and_wrong_delivery(self):
        mutations=[
            lambda p: p["rows"][60].update(tick=57),
            lambda p: p["rows"][90].update(physics_frame=p["rows"][90]["physics_frame"]+1,image_physics_frame=p["rows"][90]["image_physics_frame"]+1),
            lambda p: p["rows"][80].update(time_scale=.9),
            lambda p: p["alignment"]["pre_roll"][2].update(tick=25),
            lambda p: p["alignment"]["pre_roll"].pop(),
            lambda p: p["alignment"]["launch"]["after"].update(frozen=True),
            lambda p: p["alignment"]["launch"]["after"].update(tick=1),
            lambda p: p["alignment"]["launch"]["after"].update(velocity=[0,0,0]),
            lambda p: p["alignment"]["request_release"].update(process_frame=1000),
            lambda p: p["alignment"]["request_press"].update(keycode=31),
            lambda p: p["alignment"]["launch"].update(time_scale=.9),
            lambda p: p["alignment"]["launch"].update(process_frame=60),
        ]
        for change in mutations:
            p=aligned_fixture();change(p)
            with self.assertRaises(ValueError):validate_capture(p,"images",.8,require_aligned=True)
    def test_synthetic_images(self):
        r=validate_capture(fixture("images"),"images",.8)
        self.assertFalse(r["timing_valid_for_device_comparison"])
        self.assertIn("png_sha256",r["rows"][0])
    def test_bad_rows(self):
        for key,value in (("process_frame",99),("physics_frame",True),("time_usec",False),("distance",float("nan")),("scale",1.0),("physics_paused",True),("run_id",2),("time_scale",False),("png","x")):
            with self.subTest(key=key):
                p=fixture();p["rows"][65][key]=value;self.assert_reject(p)
    def test_mismatch_and_bad_image(self):
        for key,value in (("image_process_frame",999),("image_physics_frame",True),("image_size",[1,1]),("png","abc")):
            with self.subTest(key=key):
                p=fixture("images");p["rows"][0][key]=value;self.assert_reject(p,"images")
    def test_queue_error(self):
        p=fixture();p["rows"].pop();self.assert_reject(p)
        p=fixture();p["error"]="overflow";self.assert_reject(p)
    def test_exact_matching_only(self):
        x=fixture()["rows"]; y=copy.deepcopy(x);y[-1]["camera"]["origin"][0]=.0001
        self.assertEqual(len(exact_pose_pairs(x,y)),119)
    def test_candidate_actual_flag_required(self):
        p=fixture()
        with self.assertRaises(ValueError):validate_capture(p,"timing",.8,expected_circle=True)
        for row in p["rows"]:row["shadow"]["oriented_shape_bounds"]=True
        self.assertEqual(len(validate_capture(p,"timing",.8,expected_circle=True)["rows"]),120)
    def test_probe_invalid_or_repeated(self):
        p=fixture("images")
        probe={"id":0,"world":[0,0,0],"uv":[.5,.5]}
        p["rows"][0]["terrain_probe_points"]=[probe,probe]
        self.assert_reject(p,"images")
    def test_real_progress_guard(self):
        p=fixture()
        for row in p["rows"][60:]:row["distance"]=4.0
        self.assert_reject(p)


if __name__=="__main__":
    unittest.main()
