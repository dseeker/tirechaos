"""Synthetic image/ROI diagnostic tests only; no quality or gameplay evidence."""
import base64
import copy
from io import BytesIO
import unittest
from PIL import Image
from diagnose_web_circle_ready import compare_pair, source_grass_control
from test_validate_web_temporal_review import fixture


def image_row(color):
    r=fixture("images")["rows"][0]
    f=BytesIO();Image.new("RGB",(32,32),color).save(f,format="PNG")
    r.update(png=base64.b64encode(f.getvalue()).decode(),image_size=[32,32],viewport=[32,32])
    r["shadow"].update(hero_mesh_visible=True,hero_mesh_viewport_points=[[1,1],[4,1],[1,4]])
    r["terrain_probe_points"]=[{"id":0,"world":[0,0,0],"uv":[.85,.85]},
                               {"id":1,"world":[1,0,0],"uv":[.15,.15]}]
    return r


class ReadyDiagnostic(unittest.TestCase):
    def test_predeclared_source_rois_and_clocks(self):
        a=image_row((10,20,30));b=image_row((11,20,30))
        b["environment_clocks"]["world_life_clock"]=1.0
        result=compare_pair(a,b)
        self.assertEqual(result["source_grass_probes"],1)
        self.assertEqual(result["source_grass_control_roi"]["pixels"],25)
        self.assertEqual(result["source_grass_control_roi"]["changed_pixels"],25)
        self.assertFalse(result["actual_animation_clocks_exact"])
        self.assertFalse(result["raw_png_equal"])
    def test_identical_and_missing_world_probe(self):
        a=image_row((10,20,30));b=copy.deepcopy(a)
        b["terrain_probe_points"][0]["world"]=[7,0,0]
        result=compare_pair(a,b)
        self.assertTrue(result["raw_png_equal"])
        self.assertEqual(result["source_grass_probes"],0)
        self.assertIsNone(result["source_grass_control_roi"]["changed_pixels"])
        self.assertTrue(result["actual_animation_clocks_exact"])


if __name__=="__main__":
    unittest.main()
