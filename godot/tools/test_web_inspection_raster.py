"""Synthetic and actual parser witnesses are distinct from Web raster evidence."""
import copy
import unittest
from validate_web_temporal_review import validate_inspection, exact_inspection_pose_pairs, exact_pose_pairs
from test_validate_web_temporal_review import aligned_fixture

def witness():
    row=aligned_fixture()["rows"][60]
    row["raster_viewport"]=[960,540];row["image_size"]=[960,540]
    row["inspection"]={"process_frame":row["process_frame"],"physics_frame":row["physics_frame"],"tick":row["tick"],
        "body":copy.deepcopy(row["tire"]),"camera":{"origin":[-2.2,1.45,2.1],"basis":[[1,0,0],[0,1,0],[0,0,1]]},
        "eye":[-2.2,1.45,2.1],"look":[0,-.08,0],"source_ground_y":0,"fov":55,"near":.05,"far":1500,
        "viewport":[960,540],"scale":row["scale"],"scaling_mode":0,"msaa":0,"taa":False,"screen_aa":0,"cull_mask":1048575,
        "shared_world":True,"gameplay_camera_still_current":True,"inspection_camera_current":True}
    return row

class Inspection(unittest.TestCase):
    def test_strict_actual_source_pose_fields(self):
        row=witness();validate_inspection(row)
        for k,v in (("shared_world",False),("gameplay_camera_still_current",False),("inspection_camera_current",False),
                    ("tick",57),("eye",[1,1,1]),("look",[0,0,0]),("fov",60),("near",.03),("scale",1.0),("viewport",[959,540])):
            bad=copy.deepcopy(row);bad["inspection"][k]=v
            with self.assertRaises(ValueError):validate_inspection(bad)
    def test_actual_gameplay_camera_drift_never_accepted_by_old_gate(self):
        a=witness();b=copy.deepcopy(a)
        b["camera"]["origin"][0]+=.001
        self.assertEqual(len(exact_pose_pairs([a],[b])),0)
        self.assertEqual(len(exact_inspection_pose_pairs([a],[b])),1)
    def test_no_tolerance_in_matched_physics_or_inspection_pose(self):
        a=witness()
        for change in (lambda b:b["tire"]["origin"].__setitem__(0,1e-8),lambda b:b["inspection"]["camera"]["origin"].__setitem__(0,-2.200001),
                       lambda b:b["environment_clocks"].update(world_life_clock=.003),lambda b:b.update(tick=57),
                       lambda b:b.update(physics_frame=b["physics_frame"]+1)):
            b=copy.deepcopy(a);change(b)
            self.assertEqual(exact_inspection_pose_pairs([a],[b]),[])
    def test_sampling_budget_difference_is_not_a_pose_mismatch(self):
        a=witness();b=copy.deepcopy(a);b["scale"]=b["inspection"]["scale"]=1.0
        validate_inspection(b)
        self.assertEqual(len(exact_inspection_pose_pairs([a],[b])),1)
if __name__=="__main__":unittest.main()
