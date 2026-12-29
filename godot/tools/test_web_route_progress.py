"""Synthetic route-monitor ordering checks only; no actual gameplay evidence."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from test_web_temporal_review import monitor_actual_route, progress_row, actual_impact
from aggregate_web_circle_raster import route_progress_witness


def state(tick,score=0,hits=0,audio=0,countdown=False):
    return {"run_id":1,"state":"RESULTS" if countdown else "RUNNING","tick":tick,"distance":float(tick),
            "stage_score":score,"career_unique_hits":hits,"audio_events":audio,
            "qa_descent_events":{"career_auto_countdown":{"run_id":1}} if countdown else {}}


class Page:
    def __init__(self,statuses):self.statuses=statuses;self.index=0;self.clock=0.
    def evaluate(self,_):return self.statuses[min(self.index,len(self.statuses)-1)]
    def wait_for_timeout(self,ms):self.clock+=ms/1000;self.index+=1
    def monotonic(self):return self.clock


class Progress(unittest.TestCase):
    def run_monitor(self,statuses):
        page=Page(statuses);samples={}
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/"route-progress.jsonl"
            with patch("test_web_temporal_review.time.monotonic",page.monotonic):
                result=monitor_actual_route(page,samples,path,300)
            rows=[json.loads(line) for line in path.read_text().splitlines()]
        return result,samples,rows

    def test_impact_later_than_old_300s_is_observed_inside_same_route_bound(self):
        # Synthetic tick progress only. Old independent 300-second predicate
        # would fail; actual single route monitor still requires the hit.
        statuses=[state(i) for i in range(65)]+[state(65,10,1,1),state(66,10,1,1,True)]
        result,samples,rows=self.run_monitor(statuses)
        self.assertTrue(actual_impact(samples["impact"]))
        self.assertEqual(samples["route_stop_reason"],"actual_natural_countdown")
        self.assertGreater(rows[-1]["elapsed_wall_s"],300)
        samples["result"]=result
        route_progress_witness(rows,samples)

    def test_actual_countdown_without_hit_retained_but_not_accepted(self):
        result,samples,rows=self.run_monitor([state(1),state(2,countdown=True)])
        self.assertNotIn("impact",samples)
        self.assertTrue(rows[-1]["countdown_seen"])
        samples["result"]=result
        with self.assertRaises(ValueError):route_progress_witness(rows,samples)

    def test_stalled_route_raw_progress_retained(self):
        page=Page([state(1)]);samples={}
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/"route-progress.jsonl"
            with patch("test_web_temporal_review.time.monotonic",page.monotonic):
                with self.assertRaises(TimeoutError):monitor_actual_route(page,samples,path,300)
            rows=[json.loads(line) for line in path.read_text().splitlines()]
        self.assertEqual(samples["route_stop_reason"],"actual_no_physics_progress")
        self.assertEqual(samples["route_last_status"]["tick"],1)
        self.assertGreaterEqual(rows[-1]["elapsed_wall_s"],90)
        self.assertFalse(rows[-1]["countdown_seen"])

if __name__=="__main__":
    unittest.main()
