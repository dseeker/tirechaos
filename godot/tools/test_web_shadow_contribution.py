"""Synthetic validator/diagnostic unit fixtures, not game or raster evidence."""
import base64,copy,unittest
from io import BytesIO
from PIL import Image,ImageDraw
from validate_web_temporal_review import DUST_CONTROL_MASK,SHADOW_CONTRIBUTION_MASK,validate_shadow_contribution
from test_web_dust_control import fixture as dust_fixture
from diagnose_web_shadow_contribution import contribution,support_mask

def fixture():
    r=dust_fixture();d=r["dust_control"];layer=SHADOW_CONTRIBUTION_MASK
    r["shadow_contribution"]={"dedicated_layer":layer,"original_root_mask":d["root_mask"],"original_full_mask":d["full_mask"],"original_dust_free_mask":d["isolated_mask"],"without_mask":d["isolated_mask"]&~layer,"other_layer_users":0,"same_world":True,"same_pose":True,"original_views_include_all_shadow_slots":True,"without_excludes_only_shadow_slots":True,"slots":[{"slot":i,"original_layer":1,"actual_layer":layer,"visible":i==0,"strength":.39,"viewport_vertices":[{"pixel":xy,"behind":False}for xy in ([2,2],[6,2],[6,6])] if i==0 else []}for i in range(14)],"process_frame":r["process_frame"],"physics_frame":r["physics_frame"],"tick":r["tick"],"camera":copy.deepcopy(r["inspection"]["camera"])}
    return r
class Verify(unittest.TestCase):
    def test_exact_slot_layer_and_mask_witness(self):
        r=fixture()
        self.assertIsNone(validate_shadow_contribution(r,1))
        for key,value in (("other_layer_users",1),("dedicated_layer",DUST_CONTROL_MASK),("original_root_mask",1),("original_full_mask",1),("original_dust_free_mask",1),("without_mask",0),("same_world",False),("same_pose",False),("original_views_include_all_shadow_slots",False),("without_excludes_only_shadow_slots",False),("tick",1),("slots",[])):
            bad=copy.deepcopy(r);bad["shadow_contribution"][key]=value
            with self.assertRaises(ValueError):validate_shadow_contribution(bad,1)
        for key,value in (("slot",4),("actual_layer",1),("original_layer",2),("strength",float("nan")),("viewport_vertices",[{"pixel":[0,0],"behind":False}])):
            bad=copy.deepcopy(r);bad["shadow_contribution"]["slots"][0][key]=value
            with self.assertRaises(ValueError):validate_shadow_contribution(bad,1)
    def test_unset_inactive_invisible_strength_only(self):
        r=fixture()
        r["shadow_contribution"]["slots"][1]["strength"]=None
        self.assertIsNone(validate_shadow_contribution(r,1))
        r["shadow_contribution"]["slots"][0]["strength"]=None
        with self.assertRaises(ValueError):validate_shadow_contribution(r,1)
    def test_exact_extra_frame_and_decoded_png(self):
        r=fixture()
        with self.assertRaises(ValueError):validate_shadow_contribution(r,0)
        f=BytesIO();Image.new("RGB",(960,540)).save(f,format="PNG")
        r["without_shadow_png"]=base64.b64encode(f.getvalue()).decode()
        r["dust_control_image_size"]=r["without_shadow_image_size"]=[960,540]
        self.assertEqual(len(validate_shadow_contribution(r,0)),64)
        self.assertEqual(len(validate_shadow_contribution(r,119)),64)
        with self.assertRaises(ValueError):validate_shadow_contribution(r,1)
        r["shadow_contribution"]["camera"]["origin"][0]+=.001
        with self.assertRaises(ValueError):validate_shadow_contribution(r,0)
    def test_projected_geometry_support_exact_signed_rgb(self):
        r=fixture()
        mask=support_mask(r,(32,32))
        a=Image.new("RGB",(32,32),(200,200,200));b=a.copy()
        a.putpixel((5,3),(100,190,200))
        report=contribution(a,b,mask)
        self.assertEqual(report["changed_pixels"],1)
        self.assertEqual(report["changed_outside_projected_source_guard"],0)
        self.assertEqual(report["absolute_rgb_delta_sum"],110)
        self.assertNotEqual(report["signed_rgb_delta_sha256"],contribution(b,a,mask)["signed_rgb_delta_sha256"])
        a.putpixel((30,30),(10,20,30))
        self.assertEqual(contribution(a,b,mask)["changed_outside_projected_source_guard"],1)
        r["shadow_contribution"]["slots"][0]["viewport_vertices"][0]["behind"]=True
        with self.assertRaises(ValueError):support_mask(r,(32,32))
if __name__=="__main__":unittest.main()
