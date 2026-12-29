"""Synthetic logic mutation tests, not actual tiny engine rendering."""
import copy,unittest
from test_web_current_projected_shadow_raster import ARMS,SPINS,ENGINE_IDENTITY,ENGINE_FILES,compare
from web_current_projected_shadow_tiny_raster import contribution,support_mask
from PIL import Image

def fixture():
    cases={}
    for n in ARMS:
        samples=[]
        for i,k in enumerate(SPINS):
            extent=1 if n=="positive" else 1+.08*i
            samples.append({"spin_degrees":k,"body":{"pose":k},"camera":{"fixed":True},"body_bounds":{"size":[extent,1,1]},"actual_shadow_bounds":{"size":[extent,1,1]},"shadow_contribution":{"exact":n=="positive"},"without_sha256":f"no{k}","with_sha256":f"with{k}-{n=='positive'}","actual_contribution":{"signed_rgb_delta_sha256":f"{n=='positive'}-{k}"}})
        cases[n]={"actual_engine_identity":ENGINE_IDENTITY,"actual_browser_device":{"synthetic":True},"browser_version":"151.0.7922.34","actual_engine_file_sha256":ENGINE_FILES,"actual_exact_tiny_pck_sha256":"synthetic-same","raw_png_sha256":{"stock":"same"},"actual_static_contribution":{"same":True},"actual_spin_samples":samples}
    return cases
class Verify(unittest.TestCase):
    def test_strict_negative_and_independent_background(self):
        c=fixture();r=compare(c)
        self.assertTrue(r["actual_negative_pixels_geometry_contribution_exact"])
        self.assertTrue(r["actual_no_shadow_background_all_arms_exact"])
        self.assertFalse(r["temporal_quality_accepted"])
        for arm,key,val in (("negative","with_sha256","other"),("negative","actual_shadow_bounds",{"size":[2,1,1]}),("positive","without_sha256","different"),("positive","body",{"pose":"different"})):
            q=copy.deepcopy(c);q[arm]["actual_spin_samples"][1][key]=val
            with self.assertRaises(AssertionError):compare(q)
    def test_no_positive_geometry_or_pixel_exercise_rejected(self):
        c=fixture()
        for row in c["positive"]["actual_spin_samples"]:row["actual_shadow_bounds"]={"size":[1+row["spin_degrees"]*.01,1,1]}
        with self.assertRaises(AssertionError):compare(c)
        c=fixture()
        for a,b in zip(c["stock"]["actual_spin_samples"],c["positive"]["actual_spin_samples"]):b["with_sha256"]=a["with_sha256"];b["actual_contribution"]=a["actual_contribution"]
        with self.assertRaises(AssertionError):compare(c)
    def test_exact_signed_delta_and_source_triangle_support(self):
        row={"shadow_contribution":{"slots":[{"visible":True,"viewport_vertices":[{"pixel":[2,2],"behind":False},{"pixel":[6,2],"behind":False},{"pixel":[6,6],"behind":False}]}]}}
        mask=support_mask(row,(32,32))
        a=Image.new("RGB",(32,32),(200,200,200));b=a.copy();a.putpixel((5,3),(100,190,200))
        r=contribution(a,b,mask)
        self.assertEqual(r["changed_outside_projected_source_guard"],0)
        self.assertNotEqual(r["signed_rgb_delta_sha256"],contribution(b,a,mask)["signed_rgb_delta_sha256"])
        a.putpixel((30,30),(10,20,30))
        self.assertEqual(contribution(a,b,mask)["changed_outside_projected_source_guard"],1)
        row["shadow_contribution"]["slots"][0]["viewport_vertices"][0]["behind"]=True
        with self.assertRaises(ValueError):support_mask(row,(32,32))
if __name__=="__main__":unittest.main()
