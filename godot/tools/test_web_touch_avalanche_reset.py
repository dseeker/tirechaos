"""Synthetic deterministic controls for actual Avalanche QA lifecycle gates."""
import copy,unittest
from web_touch_avalanche_reset import verify_planning_return,verify_fresh_countdown
def snap(phase,attempts,released,active,frame=10):
    return {"q":{"state":{"scene":"res://scenes/avalanche.tscn","scene_instance_id":11,"layout":32,"budget_used":100,"tire_count":100,"actual_avalanche_layout_sha256":"a"*64,"physics_tick":frame*8,"frame":frame,"phase":phase,"attempts":attempts,"released":released,"active":active,"hits":0,"score_base":0,"score_final":0,"elapsed":0,"last_record_saved":False,"preview_mode":False,"career_save_file_exists":False,"career_save_sha256":""}}}
class AvalancheResetTests(unittest.TestCase):
    def setUp(self):
        self.running=snap("RELEASE",1,13,13)
        self.planning=snap("PLANNING",1,31,0,20)
        self.countdown=snap("COUNTDOWN",2,0,0,21)
    def test_return_clears_active_and_retains_historical_release_count(self):
        r=verify_planning_return(self.running,self.planning)
        self.assertEqual((r["actual_active_after"],r["actual_retained_released"]),(0,31))
    def test_fresh_actual_countdown_zeroes_run_and_increments_attempt(self):
        r=verify_fresh_countdown(self.planning,self.countdown)
        self.assertEqual((r["actual_released"],r["actual_attempts"]),(0,2))
    def test_second_return_from_countdown(self):
        self.assertTrue(verify_planning_return(self.countdown,snap("PLANNING",2,0,0,22))["actual_planning_return"])
    def test_active_body_left_rejected(self):
        self.planning["q"]["state"]["active"]=1
        with self.assertRaises(AssertionError):verify_planning_return(self.running,self.planning)
    def test_layout_digest_change_rejected_even_same_count(self):
        self.planning["q"]["state"]["actual_avalanche_layout_sha256"]="b"*64
        with self.assertRaises(AssertionError):verify_planning_return(self.running,self.planning)
    def test_attempt_change_on_return_rejected(self):
        self.planning["q"]["state"]["attempts"]=2
        with self.assertRaises(AssertionError):verify_planning_return(self.running,self.planning)
    def test_fresh_attempt_not_incremented_rejected(self):
        self.countdown["q"]["state"]["attempts"]=1
        with self.assertRaises(AssertionError):verify_fresh_countdown(self.planning,self.countdown)
    def test_fresh_release_counter_not_zero_rejected(self):
        self.countdown["q"]["state"]["released"]=31
        with self.assertRaises(AssertionError):verify_fresh_countdown(self.planning,self.countdown)
    def test_fresh_score_or_hits_not_zero_rejected(self):
        for field in ("hits","score_base","score_final"):
            row=copy.deepcopy(self.countdown);row["q"]["state"][field]=1
            with self.assertRaises(AssertionError):verify_fresh_countdown(self.planning,row)
    def test_career_save_change_rejected(self):
        for row,digest in ((self.planning,"a"*64),(self.countdown,"b"*64)):
            row["q"]["state"].update(career_save_file_exists=True,career_save_sha256=digest)
        with self.assertRaises(AssertionError):verify_fresh_countdown(self.planning,self.countdown)
    def test_actual_absent_file_explicitly_observed(self):
        r=verify_planning_return(self.running,self.planning)
        self.assertIs(r["actual_career_save_file_exists"],False)
        self.assertEqual(r["actual_career_save_sha256"],"")
    def test_actual_existing_unchanged_file_accepted(self):
        for row in (self.running,self.planning):
            row["q"]["state"].update(career_save_file_exists=True,career_save_sha256="b"*64)
        r=verify_planning_return(self.running,self.planning)
        self.assertIs(r["actual_career_save_file_exists"],True)
        self.assertEqual(r["actual_career_save_sha256"],"b"*64)
    def test_missing_presence_or_hash_rejected_even_both_missing(self):
        for key in ("career_save_file_exists","career_save_sha256"):
            before=copy.deepcopy(self.running);after=copy.deepcopy(self.planning)
            del before["q"]["state"][key];del after["q"]["state"][key]
            with self.assertRaises(AssertionError):verify_planning_return(before,after)
    def test_legacy_webstatus_only_is_not_absence(self):
        for row in (self.running,self.planning):
            del row["q"]["state"]["career_save_file_exists"];del row["q"]["state"]["career_save_sha256"]
            row["w"]={"actual_career_file_sha256":""}
        with self.assertRaises(AssertionError):verify_planning_return(self.running,self.planning)
    def test_false_presence_with_nonempty_hash_rejected(self):
        for row in (self.running,self.planning):row["q"]["state"]["career_save_sha256"]="c"*64
        with self.assertRaises(AssertionError):verify_planning_return(self.running,self.planning)
    def test_present_empty_or_invalid_hash_rejected_even_unchanged(self):
        for digest in ("","bad","A"*64,"a"*63,None):
            before=copy.deepcopy(self.running);after=copy.deepcopy(self.planning)
            for row in (before,after):row["q"]["state"].update(career_save_file_exists=True,career_save_sha256=digest)
            with self.assertRaises(AssertionError):verify_planning_return(before,after)
    def test_non_boolean_presence_rejected_even_unchanged(self):
        for value in (0,1,None,"false"):
            before=copy.deepcopy(self.running);after=copy.deepcopy(self.planning)
            for row in (before,after):row["q"]["state"]["career_save_file_exists"]=value
            with self.assertRaises(AssertionError):verify_planning_return(before,after)
    def test_presence_change_rejected_even_valid_pair(self):
        self.countdown["q"]["state"].update(career_save_file_exists=True,career_save_sha256="d"*64)
        with self.assertRaises(AssertionError):verify_fresh_countdown(self.planning,self.countdown)
    def test_wrong_phase_or_scene_rejected(self):
        self.countdown["q"]["state"]["phase"]="RELEASE"
        with self.assertRaises(AssertionError):verify_fresh_countdown(self.planning,self.countdown)
        self.planning["q"]["state"]["scene_instance_id"]=22
        with self.assertRaises(AssertionError):verify_planning_return(self.running,self.planning)
if __name__=="__main__":unittest.main(verbosity=2)
