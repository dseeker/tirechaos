"""Synthetic strict additive dust diagnostic validation only."""
import base64,copy,unittest
from io import BytesIO
from PIL import Image
from validate_web_temporal_review import DUST_CONTROL_MASK,validate_dust_control
from test_web_inspection_raster import witness

def fixture():
    r=witness();r["phase"]="READY";r["tick"]=0
    mask=r["inspection"]["cull_mask"]
    r["dust_control"]={"root_mask":mask,"full_mask":mask,"isolated_mask":mask&~DUST_CONTROL_MASK,
        "original_layers":1,"actual_dust_layers":DUST_CONTROL_MASK,"other_layer_users":0,
        "gameplay_includes_dust":True,"full_inspection_includes_dust":True,"isolated_only_dust_excluded":True,
        "actual_seed":123,"actual_use_fixed_seed":False,"actual_fixed_fps":0,"actual_fractional_delta":True,
        "actual_speed_scale":1.0,"actual_process_delta_seconds":.067,"actual_emitting":True,"actual_process_internal":True,
        "actual_visible_in_tree":True,"actual_local_coordinates":False,"actual_lifetime":.82,"actual_amount":22,
        "actual_visibility_aabb":{"position":[-4,-4,-4],"size":[8,8,8]},"actual_emitter_position":[0,0,0],
        "actual_physics_interpolation_mode":0,"process_frame":r["process_frame"],"physics_frame":r["physics_frame"],"tick":r["tick"],
        "camera":copy.deepcopy(r["inspection"]["camera"])}
    return r
class Verify(unittest.TestCase):
    def test_exact_witness_and_eight_predeclared_rasters(self):
        r=fixture()
        self.assertIsNone(validate_dust_control(r,1))
        f=BytesIO();Image.new("RGB",(960,540)).save(f,format="PNG")
        r["dust_control_png"]=base64.b64encode(f.getvalue()).decode()
        r["dust_control_image_size"]=[960,540]
        self.assertEqual(len(validate_dust_control(r,0)),64)
        self.assertEqual(len(validate_dust_control(r,119)),64)
        with self.assertRaises(ValueError):validate_dust_control(r,1)
    def test_actual_unique_layer_and_preserved_original_cameras(self):
        r=fixture()
        for key,value in (("other_layer_users",1),("original_layers",2),("actual_dust_layers",1),("root_mask",1),("full_mask",1),("isolated_mask",0),("gameplay_includes_dust",False),("full_inspection_includes_dust",False),("isolated_only_dust_excluded",False),("tick",1),("actual_seed",-1),("actual_process_delta_seconds",float("nan")),("actual_visibility_aabb",{})):
            bad=copy.deepcopy(r);bad["dust_control"][key]=value
            with self.assertRaises(ValueError):validate_dust_control(bad,1)
    def test_exact_simultaneous_pose_and_required_extra_frame(self):
        r=fixture()
        with self.assertRaises(ValueError):validate_dust_control(r,0)
        r["dust_control"]["camera"]["origin"][0]+=.001
        with self.assertRaises(ValueError):validate_dust_control(r,1)
if __name__=="__main__":unittest.main()
