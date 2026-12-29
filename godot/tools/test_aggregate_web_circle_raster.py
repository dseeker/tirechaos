"""Synthetic aggregate logic tests only, never actual route/render evidence."""
import copy
import unittest
from aggregate_web_circle_raster import compare_arms
from test_validate_web_temporal_review import fixture
from validate_web_temporal_review import ENGINE_IDENTITY, ENGINE_STRING


def synthetic():
    rows=fixture("images")["rows"]
    for row in rows:
        row["png_sha256"]="a"*64
        row["shadow"].update(hero_mesh_visible=True,hero_mesh_bounds={"size":[1,1,1]},hero_strength=.39,hero_mesh_world_points=[[0,0,0],[1,0,0],[0,0,1]])
    result={"manifest":{"device":{"renderer":"synthetic SwiftShader","browser_version":"synthetic 1"},"engine_versions":[ENGINE_STRING],"engine_identity":dict(ENGINE_IDENTITY)},"route":{"synthetic":True},"rows":rows,"raster":{}}
    out={name:copy.deepcopy(result) for name in ("stock","positive","negative")}
    for row in out["positive"]["rows"]:
        row["shadow"]["oriented_shape_bounds"]=True
        row["shadow"]["hero_mesh_bounds"]["size"]=[.8,1,.8]
        row["png_sha256"]="b"*64
    return out


class Aggregate(unittest.TestCase):
    def rejection(self,arms):
        with self.assertRaises(ValueError):compare_arms(arms)
    def test_synthetic_exact_pairs(self):
        r=compare_arms(synthetic())
        self.assertEqual(r["matched"]["positive"]["matched_actual_frames"],120)
        self.assertFalse(r["temporal_quality_accepted"])
        self.assertFalse(r["hardware_performance_accepted"])
    def test_missing_arm(self):
        x=synthetic();x.pop("negative");self.rejection(x)
    def test_unmatched_physics_and_order(self):
        x=synthetic();x["positive"]["rows"][61]["camera"]["origin"][0]=.01;self.rejection(x)
        x=synthetic();r=x["positive"]["rows"];r[61],r[62]=r[62],r[61];self.rejection(x)
    def test_renderer_version_and_route(self):
        for key in ("device","engine_versions","engine_identity"):
            x=synthetic();x["positive"]["manifest"][key]=None;self.rejection(x)
        x=synthetic();x["negative"]["route"]={"different":True};self.rejection(x)
        x=synthetic();x["positive"]["manifest"]["device"]["browser_version"]="synthetic 2";self.rejection(x)
    def test_negative_raster_and_geometry(self):
        x=synthetic();x["negative"]["rows"][0]["png_sha256"]="c"*64;self.rejection(x)
        x=synthetic();x["negative"]["rows"][0]["shadow"]["hero_mesh_bounds"]["size"]=[0,0,0];self.rejection(x)
    def test_positive_hidden_or_unexercised(self):
        x=synthetic();x["positive"]["rows"][0]["shadow"]["hero_mesh_visible"]=False;self.rejection(x)
        x=synthetic()
        for row in x["positive"]["rows"]:row["shadow"]["hero_mesh_bounds"]["size"]=[1,1,1]
        self.rejection(x)
        x=synthetic()
        for row in x["positive"]["rows"]:row["png_sha256"]="a"*64
        self.rejection(x)
