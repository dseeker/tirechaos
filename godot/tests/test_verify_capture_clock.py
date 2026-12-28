"""Pure synthetic verifier fixtures only — no rendered images or physical gameplay."""
import copy
import json
import math
from pathlib import Path
import tempfile
import unittest
import warnings
import zipfile

from verify_capture_clock import MAX_MANIFEST_BYTES, ZIP_MANIFEST, read_manifest, validate_manifest

SHA="a"*40

def synthetic_manifest():
    # The first warm sample has no prior frame and cannot be accepted.
    # All rows are fabricated deliberately for verifier logic tests.
    step=1/30
    p=100;t=400;scale=1.0
    warm=[];clock=[];images=[]
    def row(advance,after,accepted):
        nonlocal p,t,scale
        p+=advance;t+=4*advance
        result={"process_frame":p,"physics_tick":t,"actual_scaled_delta":step*scale,
                "actual_step_scale":scale,"actual_unscaled_delta":step,
                "process_advance":advance,"physics_advance":4*advance,"valid_process":accepted,
                "post_process_frame":p,"post_physics_tick":t,"actual_time_scale_after":after,"accepted":accepted}
        scale=after
        return result
    warm.append(row(0,1.0,False))
    for _ in range(3):warm.append(row(1,1.0,True))
    for i in range(150):
        after=0.3 if 10<=i<130 else 1.0
        r=row(1,after,True);clock.append(r)
        images.append({"frame":i,"logical_seconds":i/30,"engine_process_frame":r["post_process_frame"],
                       "physics_tick":r["post_physics_tick"],"time_factor":after})
    return {"source_sha":SHA,"fps":30,"verdict":"PASS","errors":[],"capture_start_engine_frame":clock[0]["process_frame"],"rows":images,
            "actual_capture_clock":{"definition":"actual Godot process/physics observations; not synthesized timeline",
                                    "fps":30,"physics_hz":120,"expected_ticks":4,"prior_jitter":0.5,
                                    "warmup_consecutive":3,"warmup_rows":warm,"frame_rows":clock,
                                    "actual_unscaled_total":math.fsum(r["actual_unscaled_delta"] for r in clock),"actual_physics_ticks":600}}

class CaptureClockVerifier(unittest.TestCase):
    def assert_reject(self,change):
        d=synthetic_manifest();change(d)
        with self.assertRaises(ValueError):
            validate_manifest(d,SHA)

    def test_synthetic_valid_clock_matches_image_telemetry(self):
        found=validate_manifest(synthetic_manifest(),SHA)
        self.assertEqual(found["clock_rows"],150)
        self.assertEqual(found["matched_image_telemetry_rows"],150)
        self.assertEqual(found["actual_advancing_physics_ticks"],600)
        self.assertAlmostEqual(found["actual_unscaled_seconds"],5.0)
        self.assertEqual(found["last_actual_process_frame"]-found["first_actual_process_frame"],149)

    def test_source_verdict_old_manifest_fields_reject(self):
        with self.assertRaises(ValueError):validate_manifest(synthetic_manifest(),"b"*40)
        with self.assertRaises(ValueError):validate_manifest(synthetic_manifest(),True)
        for change in (
            lambda d:d.pop("actual_capture_clock"),
            lambda d:d.update(verdict="REJECT"),
            lambda d:d.update(errors=["not real"]),
            lambda d:d.update(fps=25),
            lambda d:d.update(fps=True),
            lambda d:d["actual_capture_clock"].update(fps=25),
            lambda d:d["actual_capture_clock"].update(physics_hz=60),
            lambda d:d["actual_capture_clock"].update(expected_ticks=5),
            lambda d:d["actual_capture_clock"].update(definition="simulated"),
        ):
            with self.subTest(change=change):self.assert_reject(change)

    def test_warmup_consecutive_and_scale_reject(self):
        for change in (
            lambda d:d["actual_capture_clock"].update(warmup_consecutive=2),
            lambda d:d["actual_capture_clock"].update(warmup_consecutive=True),
            lambda d:d["actual_capture_clock"]["warmup_rows"].pop(),
            lambda d:d["actual_capture_clock"]["warmup_rows"].extend([{}]*10),
            lambda d:d["actual_capture_clock"]["warmup_rows"][0].update(accepted=True),
            lambda d:d["actual_capture_clock"]["warmup_rows"][-2].update(valid_process=False,accepted=False),
            lambda d:d["actual_capture_clock"]["warmup_rows"][-1].update(post_process_frame=999),
            lambda d:d["actual_capture_clock"]["warmup_rows"][-1].update(actual_time_scale_after=.5),
            lambda d:d["actual_capture_clock"]["warmup_rows"][-1].update(actual_step_scale=.9),
            lambda d:d["actual_capture_clock"]["warmup_rows"][-1].update(physics_advance=3),
            lambda d:d["actual_capture_clock"]["warmup_rows"][-1].update(process_advance=2),
        ):
            with self.subTest(change=change):self.assert_reject(change)

    def test_capture_counts_identity_and_actual_advance_reject(self):
        def row(d,i=5):return d["actual_capture_clock"]["frame_rows"][i]
        for change in (
            lambda d:d["actual_capture_clock"]["frame_rows"].pop(),
            lambda d:d["actual_capture_clock"]["frame_rows"].append({}),
            lambda d:d["rows"].pop(),
            lambda d:d["rows"].append({}),
            lambda d:row(d,0).update(process_frame=row(d,0)["process_frame"]+1),
            lambda d:row(d,0).update(physics_tick=row(d,0)["physics_tick"]+1),
            lambda d:row(d).update(process_frame=row(d,4)["process_frame"]),
            lambda d:row(d).update(physics_tick=row(d,4)["physics_tick"]),
            lambda d:row(d).update(process_advance=0),
            lambda d:row(d).update(physics_advance=5),
            lambda d:row(d).update(post_process_frame=row(d)["process_frame"]+1),
            lambda d:row(d).update(post_physics_tick=row(d)["physics_tick"]+1),
            lambda d:row(d).update(accepted=False),
            lambda d:row(d).update(valid_process=False),
            lambda d:d["rows"][5].update(frame=4),
            lambda d:d["rows"][5].update(engine_process_frame=d["rows"][4]["engine_process_frame"]),
            lambda d:d["rows"][5].update(physics_tick=d["rows"][4]["physics_tick"]),
            lambda d:d["rows"][5].update(logical_seconds=99),
            lambda d:d.update(capture_start_engine_frame=d["capture_start_engine_frame"]+1),
        ):
            with self.subTest(change=change):self.assert_reject(change)

    def test_scaled_unscaled_delta_and_previous_completed_scale_reject(self):
        def row(d,i=11):return d["actual_capture_clock"]["frame_rows"][i]
        for change in (
            lambda d:row(d).update(actual_scaled_delta=.033333),
            lambda d:row(d).update(actual_step_scale=1.0,actual_scaled_delta=1/30),
            lambda d:row(d).update(actual_time_scale_after=.5),
            lambda d:d["rows"][11].update(time_factor=.5),
            lambda d:row(d).update(actual_unscaled_delta=.036,actual_scaled_delta=.036*.3),
            lambda d:row(d).update(actual_step_scale=0),
            lambda d:row(d).update(actual_scaled_delta=0),
            lambda d:row(d).update(actual_scaled_delta=1e308,actual_unscaled_delta=1e308,actual_step_scale=1e308),
        ):
            with self.subTest(change=change):self.assert_reject(change)

    def test_strict_individual_and_cumulative_tolerances_independent(self):
        d=synthetic_manifest()
        # Each delta individually remains within .002, but 150 drifted
        # actual rows exceed the total 5 s window. Update truthful stored
        # cumulative total too; the independent cumulative gate must reject.
        for r in d["actual_capture_clock"]["frame_rows"]:
            r["actual_unscaled_delta"]=1/30+.0001
            r["actual_scaled_delta"]=r["actual_unscaled_delta"]*r["actual_step_scale"]
        d["actual_capture_clock"]["actual_unscaled_total"]=math.fsum(r["actual_unscaled_delta"] for r in d["actual_capture_clock"]["frame_rows"])
        with self.assertRaisesRegex(ValueError,"cumulative unscaled"):
            validate_manifest(d,SHA)
        for change in (
            lambda d:d["actual_capture_clock"].update(actual_unscaled_total=5.0005),
            lambda d:d["actual_capture_clock"].update(actual_unscaled_total=5.0021),
            lambda d:d["actual_capture_clock"].update(actual_physics_ticks=599),
            lambda d:d["actual_capture_clock"].update(actual_physics_ticks=True),
        ):
            with self.subTest(change=change):self.assert_reject(change)

    def test_bool_nonfinite_and_other_invalid_types_reject(self):
        for change in (
            lambda d:d["actual_capture_clock"].update(prior_jitter=float("nan")),
            lambda d:d["actual_capture_clock"].update(prior_jitter=-1),
            lambda d:d["actual_capture_clock"]["frame_rows"][0].update(physics_advance=True),
            lambda d:d["actual_capture_clock"]["frame_rows"][0].update(process_frame=True),
            lambda d:d["actual_capture_clock"]["frame_rows"][0].update(actual_scaled_delta=True),
            lambda d:d["actual_capture_clock"]["frame_rows"][0].update(actual_time_scale_after=float("inf")),
            lambda d:d["actual_capture_clock"]["frame_rows"][0].update(accepted=1),
            lambda d:d["rows"][0].update(time_factor=True),
            lambda d:d["rows"][0].update(physics_tick="416"),
            lambda d:d["rows"][0].update(frame=False),
        ):
            with self.subTest(change=change):self.assert_reject(change)

    def test_json_and_zip_only_manifest_bounds_duplicates_and_no_extraction(self):
        good=json.dumps(synthetic_manifest()).encode()
        with tempfile.TemporaryDirectory() as td:
            p=Path(td)/"take.json"
            p.write_bytes(good)
            self.assertEqual(validate_manifest(read_manifest(p),SHA)["clock_rows"],150)
            bad=(b"{",b"\\xff",b'{"source_sha":"x","source_sha":"x"}',b'{"x":{"a":1,"a":2}}',b'{"x":NaN}',b'{"x":Infinity}',b'{"x":1e309}')
            for raw in bad:
                p.write_bytes(raw)
                with self.subTest(raw=raw),self.assertRaises(ValueError):read_manifest(p)
            # Sparse on disk, verifies bound rather than allocating a huge fixture.
            with p.open("wb") as f:f.truncate(MAX_MANIFEST_BYTES+1)
            with self.assertRaises(ValueError):read_manifest(p)
            zpath=Path(td)/"result.zip"
            with zipfile.ZipFile(zpath,"w") as z:
                z.writestr(ZIP_MANIFEST,good)
                z.writestr("../../never-extract.txt",b"no extraction")
            self.assertEqual(validate_manifest(read_manifest(zpath),SHA)["clock_rows"],150)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore",UserWarning)
                with zipfile.ZipFile(zpath,"w") as z:
                    z.writestr(ZIP_MANIFEST,good);z.writestr(ZIP_MANIFEST,good)
            with self.assertRaises(ValueError):read_manifest(zpath)
            with zipfile.ZipFile(zpath,"w") as z:z.writestr("wrong/take.json",good)
            with self.assertRaises(ValueError):read_manifest(zpath)
            zpath.write_bytes(b"not-a-zip")
            with self.assertRaises(ValueError):read_manifest(zpath)

if __name__=="__main__":
    unittest.main()
