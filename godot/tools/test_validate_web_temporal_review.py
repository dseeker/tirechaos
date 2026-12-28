"""Synthetic validator unit fixtures only; not game replay or GPU evidence."""
import base64
import copy
from io import BytesIO
import unittest
from PIL import Image
from validate_web_temporal_review import validate_capture, exact_pose_pairs


def fixture(mode="timing"):
    rows=[]
    f=BytesIO(); Image.new("RGB",(2,2)).save(f,format="PNG")
    png=base64.b64encode(f.getvalue()).decode()
    tf={"origin":[0,0,0],"basis":[[1,0,0],[0,1,0],[0,0,1]]}
    for i in range(120):
        running=i>=60
        row={"phase":"RUNNING" if running else "READY","process_frame":i+2,"physics_frame":i*4,"tick":i if running else 0,"run_id":1 if running else 0,"time_usec":1_000_000+i*33333,"scene_time":i/30,"distance":i*.1 if running else 0,"score":0,"hits":0,"quality":2,"scale":.8,"physics_paused":False,"time_scale":1,"tire":copy.deepcopy(tf),"camera":copy.deepcopy(tf),"velocity":[1,0,0],"angular_velocity":[1,0,0],"viewport":[2,2],"near":.1,"far":10,"fov":60,"world":"fixture-only","engine_version":"4.8.synthetic-only","render_method":"gl_compatibility","shadow":{"backend":"world_ground_projected_mesh","shadow_map_enabled":False,"capacity":14,"peak_queries_per_tick":60,"hero_mesh_visible":False,"oriented_shape_bounds":False}}
        if mode=="images":row.update(png=png,image_process_frame=i+2,image_physics_frame=i*4,image_size=[2,2],terrain_probe_points=[])
        rows.append(row)
    return {"mode":mode,"ready":60,"running":60,"error":"","rows":rows}


class Verify(unittest.TestCase):
    def assert_reject(self,payload,mode="timing"):
        with self.assertRaises((ValueError,TypeError,KeyError)):validate_capture(payload,mode,.8)
    def test_synthetic_timing(self):
        r=validate_capture(fixture(),"timing",.8)
        self.assertEqual(len(r["rows"]),120)
        self.assertTrue(r["timing_valid_for_device_comparison"])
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
