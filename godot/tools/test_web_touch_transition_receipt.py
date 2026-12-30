"""Synthetic validator tests; no game, browser or route acceptance."""
import copy
import unittest
from web_touch_transition_receipt import verify_transition_receipt

def fixture():
    keys=("touch_press","touch_release","touch_cancel","touch_drag","mouse_button","key")
    c=dict.fromkeys(keys,0)
    prior={"q":{"input_history":[],"input_counters":c}}
    rows=[{"kind":"touch_press","seq":1,"frame":5,"tick":40,"index":1,"position":[100,200],"pressed":True,"canceled":False},
          {"kind":"touch_release","seq":2,"frame":6,"tick":48,"index":1,"position":[100,200],"pressed":False,"canceled":False}]
    final_c=dict(c,touch_press=1,touch_release=1)
    final={"q":{"input_history":copy.deepcopy(rows),"input_counters":copy.deepcopy(final_c)},
           "raw_receipt":{"schema":1,"seq":2,"rows":[dict(row,engine_monotonic_ms=100+10*i) for i,row in enumerate(copy.deepcopy(rows))],"counters":final_c}}
    return prior,final

class TransitionReceiptTests(unittest.TestCase):
    def test_exact(self):
        a,b=fixture();self.assertTrue(verify_transition_receipt(a,b)["actual_full_input_match"])
    def reject(self,mutate):
        a,b=fixture();mutate(a,b)
        with self.assertRaises((AssertionError, KeyError, TypeError)):verify_transition_receipt(a,b)
    def test_missing_receipt(self):self.reject(lambda a,b:b.pop("raw_receipt"))
    def test_press_only(self):self.reject(lambda a,b:b["raw_receipt"]["rows"].pop())
    def test_full_snapshot_stale(self):self.reject(lambda a,b:b["q"]["input_history"].pop())
    def test_wrong_id(self):self.reject(lambda a,b:b["raw_receipt"]["rows"][1].update(index=2))
    def test_wrong_point(self):self.reject(lambda a,b:b["raw_receipt"]["rows"][1].update(position=[101,200]))
    def test_cancel(self):self.reject(lambda a,b:b["raw_receipt"]["rows"][1].update(canceled=True))
    def test_duplicate(self):self.reject(lambda a,b:b["raw_receipt"]["rows"].append(copy.deepcopy(b["raw_receipt"]["rows"][1])))
    def test_reverse_time(self):self.reject(lambda a,b:b["raw_receipt"]["rows"][1].update(engine_monotonic_ms=90))
    def test_extra_mouse(self):self.reject(lambda a,b:b["q"]["input_counters"].update(mouse_button=1))
    def test_wrong_raw_counter(self):self.reject(lambda a,b:b["raw_receipt"]["counters"].update(touch_release=0))

if __name__=="__main__":unittest.main()
