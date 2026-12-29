"""Synthetic diagnostic math check only; never game or GPU evidence."""
import tempfile
from pathlib import Path
import unittest
from PIL import Image
from measure_web_temporal_raster import measure


class Raster(unittest.TestCase):
    def test_world_terrain_pair_and_mesh_triangle(self):
        rows=[]
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)
            for i,phase in enumerate(("READY","READY","RUNNING","RUNNING")):
                Image.new("RGB",(10,10),(10+i,20+i,30+i)).save(path/f"{phase.lower()}-{i:03d}.png")
                rows.append({"phase":phase,"process_frame":i,"time_usec":i*1000,"png_sha256":"synthetic-only","viewport":[10,10],"fov":60,"camera":{"x":1},"tire":{"x":1},"terrain_probe_points":[{"id":0,"world":[1,2,3],"uv":[.5,.5]}],"shadow":{"hero_mesh_visible":True,"hero_mesh_world_points":[[0,0,0],[1,0,0],[0,0,1]],"hero_mesh_viewport_points":[[2,2],[8,2],[2,8]]}})
            r=measure(rows,path)
            self.assertFalse(r["temporal_quality_accepted"])
            for p in ("READY","RUNNING"):
                self.assertEqual(r["summary"][p]["world_area_min_max"],[.5,.5])
                self.assertEqual(r["summary"][p]["world_aligned_probe_pairs"],1)
                self.assertAlmostEqual(r["summary"][p]["mean_luma_change"],1)
                self.assertEqual(r["summary"][p]["same_camera_transitions"],1)

    def test_timing_without_png_rejected(self):
        with self.assertRaises(ValueError):measure([{"phase":"READY"}],".")
