#!/usr/bin/env python3
"""Additive verifier of the actual Godot capture-clock witness, not raster/solver QA."""
import argparse
import json
import math
from pathlib import Path
import re
import sys
import zipfile

FPS=30
PHYSICS_HZ=120
TICKS_PER_FRAME=4
FRAME_COUNT=150
STEP=1/FPS
TOL=.002
WARM_LIMIT=12
WARM_REQUIRED=3
MAX_MANIFEST_BYTES=32*1024*1024
ZIP_MANIFEST="frames/take.json"

def require(ok,message):
    if not ok:
        raise ValueError(message)

def exact_int(value,label,minimum=0):
    require(type(value) is int and value>=minimum,f"Invalid integer {label}")
    return value

def number(value,label,positive=False):
    require(type(value) in (int,float),f"Invalid number {label}")
    try:
        finite=math.isfinite(value)
    except OverflowError:
        finite=False
    require(finite and (not positive or value>0),f"Invalid finite/positive number {label}")
    return value

def boolean(value,label):
    require(type(value) is bool,f"Invalid boolean {label}")
    return value

def near(a,b):
    # Godot JSON serializes finite float observations to roughly 15 decimal
    # digits. This much tighter arithmetic check is distinct from the tested
    # .002 scheduler tolerance and does not change it.
    try:
        return math.isclose(a,b,rel_tol=1e-10,abs_tol=1e-10)
    except (OverflowError,TypeError):
        return False

def unique_pairs(pairs):
    out={}
    for key,value in pairs:
        require(key not in out,f"Duplicate JSON field {key}")
        out[key]=value
    return out

def reject_constant(token):
    raise ValueError(f"Nonfinite JSON number {token}")

def finite_float(token):
    value=float(token)
    require(math.isfinite(value),f"Nonfinite JSON number {token}")
    return value

def read_manifest(path:Path):
    try:
        if path.suffix.lower()==".zip" or zipfile.is_zipfile(path):
            with zipfile.ZipFile(path) as archive:
                matches=[info for info in archive.infolist() if info.filename==ZIP_MANIFEST]
                require(len(matches)==1,"ZIP must contain exactly one frames/take.json")
                entry=matches[0]
                require(not entry.is_dir() and entry.file_size<=MAX_MANIFEST_BYTES,"Oversized or invalid ZIP manifest")
                with archive.open(entry) as f:
                    raw=f.read(MAX_MANIFEST_BYTES+1)
        else:
            with path.open("rb") as f:
                raw=f.read(MAX_MANIFEST_BYTES+1)
        require(len(raw)<=MAX_MANIFEST_BYTES,"Capture manifest exceeds 32 MiB")
        return json.loads(raw.decode("utf-8"),object_pairs_hook=unique_pairs,parse_constant=reject_constant,parse_float=finite_float)
    except (OSError,UnicodeError,json.JSONDecodeError,zipfile.BadZipFile,RuntimeError,RecursionError) as error:
        raise ValueError(f"Cannot read capture manifest: {error}") from error

def validate_clock_row(row,previous,label,warm):
    require(type(row) is dict,f"Malformed clock row {label}")
    p=exact_int(row.get("process_frame"),label+".process_frame")
    t=exact_int(row.get("physics_tick"),label+".physics_tick")
    post_p=exact_int(row.get("post_process_frame"),label+".post_process_frame")
    post_t=exact_int(row.get("post_physics_tick"),label+".post_physics_tick")
    advance_p=exact_int(row.get("process_advance"),label+".process_advance")
    advance_t=exact_int(row.get("physics_advance"),label+".physics_advance")
    scaled=number(row.get("actual_scaled_delta"),label+".actual_scaled_delta",True)
    unscaled=number(row.get("actual_unscaled_delta"),label+".actual_unscaled_delta",True)
    step_scale=number(row.get("actual_step_scale"),label+".actual_step_scale",True)
    after_scale=number(row.get("actual_time_scale_after"),label+".actual_time_scale_after",True)
    valid=boolean(row.get("valid_process"),label+".valid_process")
    accepted=boolean(row.get("accepted"),label+".accepted")
    require(step_scale>=.001 and near(scaled,unscaled*step_scale),f"Scaled/unscaled delta mismatch {label}")
    require(post_p>=p and post_t>=t,f"Post observation precedes sample {label}")
    if previous is None:
        require(warm and advance_p==advance_t==0 and near(step_scale,1.0),f"Invalid first warm sample {label}")
        measured=False
    else:
        require(p>previous["process_frame"] and t>=previous["physics_tick"] and
                p>previous["post_process_frame"] and t>=previous["post_physics_tick"],f"Duplicate or reversed clock IDs {label}")
        require(advance_p==p-previous["process_frame"] and advance_t==t-previous["physics_tick"],f"False advance counters {label}")
        require(near(step_scale,previous["actual_time_scale_after"]),f"Step scale disagrees with prior completed frame {label}")
        measured=(advance_p==1 and advance_t==TICKS_PER_FRAME and abs(unscaled-STEP)<TOL)
    same=(post_p==p and post_t==t)
    require(not valid or measured,f"Claimed valid process does not meet actual cadence {label}")
    should_accept=valid and same and (not warm or (near(step_scale,1.0) and near(after_scale,1.0)))
    require(accepted==should_accept,f"Inconsistent acceptance witness {label}")
    if not warm:
        require(measured and valid and accepted,f"Actual captured frame rejected {label}")
    return row

def validate_manifest(doc,expected_sha):
    require(type(expected_sha) is str and re.fullmatch(r"[a-f0-9]{40}",expected_sha) is not None,"Expected exact source SHA must be 40 lowercase hex chars")
    require(type(doc) is dict,"Malformed take manifest")
    require(doc.get("source_sha")==expected_sha,"Wrong actual capture source SHA")
    clock=doc.get("actual_capture_clock")
    require(type(clock) is dict,"Missing actual_capture_clock witness (historical or incomplete take)")
    require(doc.get("verdict")=="PASS" and type(doc.get("errors")) is list and not doc["errors"],"Capture manifest verdict/errors rejected")
    require(exact_int(doc.get("fps"),"fps")==FPS and exact_int(clock.get("fps"),"clock.fps")==FPS,"Wrong declared 30 fps")
    require(exact_int(clock.get("physics_hz"),"clock.physics_hz")==PHYSICS_HZ and exact_int(clock.get("expected_ticks"),"clock.expected_ticks")==TICKS_PER_FRAME,"Wrong required 120Hz/four-tick cadence")
    require(clock.get("definition")=="actual Godot process/physics observations; not synthesized timeline","Wrong actual clock witness definition")
    require(number(clock.get("prior_jitter"),"clock.prior_jitter")>=0,"Invalid prior jitter")
    warm=clock.get("warmup_rows");frames=clock.get("frame_rows");images=doc.get("rows")
    require(type(warm) is list and WARM_REQUIRED+1<=len(warm)<=WARM_LIMIT,"Missing or unbounded actual warmup")
    require(type(frames) is list and len(frames)==FRAME_COUNT and type(images) is list and len(images)==FRAME_COUNT,"Require exactly 150 actual clock rows and 150 image telemetry rows")
    prior=None
    consecutive=0
    for i,row in enumerate(warm):
        prior=validate_clock_row(row,prior,f"warm[{i}]",True)
        consecutive=consecutive+1 if row["accepted"] else 0
    require(consecutive>=WARM_REQUIRED and exact_int(clock.get("warmup_consecutive"),"warmup_consecutive")==consecutive,"Final warmup must contain three consecutive accepted actual 1x frames")
    warm_last=prior
    capture_start=exact_int(doc.get("capture_start_engine_frame"),"capture_start_engine_frame")
    unscaled=[];ticks=[]
    for i,(row,image) in enumerate(zip(frames,images)):
        prior=validate_clock_row(row,prior,f"frame[{i}]",False)
        require(type(image) is dict,f"Malformed image telemetry row {i}")
        require(exact_int(image.get("frame"),f"image[{i}].frame")==i,f"Wrong/duplicate image index {i}")
        require(exact_int(image.get("engine_process_frame"),f"image[{i}].engine_process_frame")==row["post_process_frame"] and
                exact_int(image.get("physics_tick"),f"image[{i}].physics_tick")==row["post_physics_tick"],f"Image/clock actual process or physics ID mismatch {i}")
        require(near(number(image.get("time_factor"),f"image[{i}].time_factor",True),row["actual_time_scale_after"]),f"Image/clock post time scale mismatch {i}")
        require(near(number(image.get("logical_seconds"),f"image[{i}].logical_seconds"),i/FPS),f"Wrong declared logical frame index {i}")
        if i==0:
            require(capture_start==row["process_frame"],"Capture start process ID mismatch")
        unscaled.append(row["actual_unscaled_delta"]);ticks.append(row["physics_advance"])
    elapsed=math.fsum(unscaled);tick_total=sum(ticks)
    stored_elapsed=number(clock.get("actual_unscaled_total"),"actual_unscaled_total",True)
    stored_ticks=exact_int(clock.get("actual_physics_ticks"),"actual_physics_ticks")
    require(abs(elapsed-FRAME_COUNT*STEP)<TOL and abs(stored_elapsed-FRAME_COUNT*STEP)<TOL and near(elapsed,stored_elapsed),"Actual cumulative unscaled time is not measured 5 seconds within strict .002 or stored total mismatches")
    require(tick_total==FRAME_COUNT*TICKS_PER_FRAME==stored_ticks and prior["physics_tick"]-warm_last["physics_tick"]==tick_total,"Actual cumulative advancing physics ticks must be exactly 600")
    return {"source_sha":expected_sha,"clock_rows":len(frames),"matched_image_telemetry_rows":len(images),"warmup_consecutive":consecutive,
            "actual_unscaled_seconds":elapsed,"actual_advancing_physics_ticks":tick_total,
            "first_actual_process_frame":frames[0]["process_frame"],"last_actual_process_frame":frames[-1]["process_frame"]}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--take",type=Path,required=True,help="Actual take.json or raw ZIP with frames/take.json")
    parser.add_argument("--expect-source-sha",required=True)
    args=parser.parse_args()
    try:
        summary=validate_manifest(read_manifest(args.take),args.expect_source_sha)
    except ValueError as error:
        print(f"REJECT actual capture clock: {error}",file=sys.stderr)
        return 1
    print("PASS actual capture clock witness only (not image/solver/decode validation)",json.dumps(summary,sort_keys=True))
    return 0

if __name__=="__main__":
    sys.exit(main())
