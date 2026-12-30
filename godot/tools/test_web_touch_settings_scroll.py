#!/usr/bin/env python3
"""Synthetic platform-independent actual Settings scroll proof controls."""
import copy,unittest
from web_touch_settings_scroll import KEY,measured_scrollbar,verify_scroll_arbitration
def snap(cap,value=0,events=0,distance=0):
    return {"q":{"controls":{KEY:{"class":"ScrollContainer","visible":True,"enabled":True,"fully_visible":True,"scroll":[0,value],"actual_vertical_scrollbar":{"maximum":700+cap,"page":700,"value":value,"capacity":cap,"visible":cap>0,"mode":1}}},"state":{"scene_instance_id":11,"settings_values":{"quality":2,"ambience":1},"settings_file_sha256":"","career_save_sha256":"","actual_render_scale_3d":1.0,"touch_adapter":{"scroll_drag_events":events,"scroll_distance_logical":distance,"active_finger":-1}}},"viewport":{"inner":[960,540]},"canvas":{"backing":[1920,1080]}}
class SettingsScrollTests(unittest.TestCase):
    def setUp(self):self.a=snap(250);self.b=snap(250,40,2,40)
    def test_measured_full_fit_is_not_scrollable(self):self.assertEqual(measured_scrollbar(snap(0))["capacity"],0)
    def test_measured_overflow_and_real_scroll_no_mutation(self):self.assertTrue(verify_scroll_arbitration(self.a,self.b)["actual_settings_and_save_unchanged"])
    def test_no_overflow_rejected(self):
        with self.assertRaises(AssertionError):verify_scroll_arbitration(snap(0),snap(0))
    def test_bad_capacity_rejected(self):
        self.a["q"]["controls"][KEY]["actual_vertical_scrollbar"]["capacity"]=999
        with self.assertRaises(AssertionError):measured_scrollbar(self.a)
    def test_actual_disabled_scrollbar_rejected(self):
        self.a["q"]["controls"][KEY]["actual_vertical_scrollbar"]["mode"]=0
        with self.assertRaises(AssertionError):measured_scrollbar(self.a)
    def test_no_scroll_movement_rejected(self):
        with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,snap(250,0,2,40))
    def test_no_engine_scroll_drag_rejected(self):
        with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,snap(250,40,0,40))
    def test_audio_slider_mutation_rejected(self):
        self.b["q"]["state"]["settings_values"]["ambience"]=.5
        with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,self.b)
    def test_actual_config_or_career_change_rejected(self):
        for key in ("settings_file_sha256","career_save_sha256"):
            b=copy.deepcopy(self.b);b["q"]["state"][key]="changed"
            with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,b)
    def test_actual_quality_or_backing_change_rejected(self):
        self.b["q"]["state"]["actual_render_scale_3d"]=.8
        with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,self.b)
        self.b["q"]["state"]["actual_render_scale_3d"]=1.0;self.b["canvas"]["backing"]=[960,540]
        with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,self.b)
    def test_stuck_finger_rejected(self):
        self.b["q"]["state"]["touch_adapter"]["active_finger"]=1
        with self.assertRaises(AssertionError):verify_scroll_arbitration(self.a,self.b)
if __name__=="__main__":unittest.main(verbosity=2)
