#!/usr/bin/env python3
"""Independent actual capture/trace gate. No images are generated or edited.
A green result means structural/raster/trace proof is ready for human glyph review,
not that the HUD is visually approved or photorealistic.
"""
import argparse
import hashlib
import json
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image

RUNTIME = "94bc2bf26c6c6eb63ac46cd0881c83748e37e511"
PINS = {
    "scripts/descent.gd": "24a7320af1e5e59d22daecba26e95024792133e9df553887cf3b895141bdd8b5",
    "scripts/descent_hud_art.gd": "9b92b99110f26bfc228b53491fff4bdd0a3648ddb99b425291ddd21a45392a6f",
    "scripts/cinematic_hud_art.gd": "79e8ab280c59e0a07401f691249cff68954545829cc6b994cafe11872589b039",
    "scripts/descent_camera.gd": "dbfe8923761421a0594ef3e3746538ce7299f6ff4f0c08be455f4a567b033700",
    "scripts/impact_cinematic.gd": "efc13bf712218c6593d851fcd6e63e63667879019587c2930b66ff47528e8842",
    "scripts/career_movable_prop.gd": "37c2e320aa83fcb113dd92b270ba688c272adbb9f1b44aa2a579dc94bf2e663c",
    "scripts/lab_trace.gd": "8f18d81a4e8ac099e4b197366949913c7c75d1bbb611915269d868b8853ffd2b",
    "scripts/hud_motion_review.gd": "e01f82f6fc8a16c4c242bddbc516945f372029ae9de140148a4ebc4258366a39",
    "tests/dynamic_crate_route.gd": "092a0ff52dc95f37e2e555673fed79e84d876ed6333c4b9de04a77a7b7e6a771",
}
PHASES = ("ordinary_skate", "enter_orbit", "slow_orbit", "resume_mid", "resume_late", "restored_skate", "manual_hero")
SIZES = ((1280, 720), (1680, 720), (1024, 768))
STYLES = {"stock": "res://scripts/descent_hud_art.gd", "cinematic": "res://scripts/cinematic_hud_art.gd"}
SHOTS = ["AUTO DIRECTOR", "CHASE", "GOPRO", "DRONE", "OVERHEAD", "HERO", "LAUNCH", "FORMATION DRONE", "SKATE CAM"]
DRAW_FIELDS = {"phase", "post_process_frame", "post_physics_tick", "same_runtime_state", "draw_calls", "primitives", "png", "sha256", "size"}

class Rejected(ValueError):
    pass

def need(ok, message):
    if not ok:
        raise Rejected(message)

def sha(path):
    need(path.is_file() and not path.is_symlink(), f"missing regular file {path.name}")
    return hashlib.sha256(path.read_bytes()).hexdigest()

def num(v):
    return not isinstance(v, bool) and isinstance(v, (int, float)) and math.isfinite(v)

def vec(v):
    return isinstance(v, list) and len(v) == 3 and all(num(x) for x in v)

def near(a, b, tol=1e-6):
    return num(a) and num(b) and abs(a-b) <= tol

def phase_for(row, phase):
    need(row["state"] == "RUNNING" and row["hud_visible"] is True and row["slow_enabled"] is True and row["paused"] is False and row["replaying"] is False and row["reduced_motion"] is False and row["wildlife_active"] is False, f"{phase}: actual active gameplay/HUD")
    f, t, shot, manual = (row[k] for k in ("factor", "elapsed", "shot", "manual"))
    need(num(f) and num(t) and .29999 <= f <= 1.00001 and near(row["time_scale"], f), f"{phase}: actual numeric time scaling")
    for key in ("camera_position", "camera_x", "camera_y", "camera_z", "tire_position", "tire_velocity", "tire_spin"):
        need(vec(row[key]), f"{phase}: finite {key}")
    need(num(row["fov"]) and 5 < row["fov"] < 165 and row["mass_kg"] == 205 and bool(row["surface"]), f"{phase}: actual tire and projection/surface")
    if phase == "ordinary_skate":
        need(shot == 8 and manual == 0 and not row["active"] and not row["actual_named_hit"] and near(f, 1), "pre-impact ordinary Skate")
    elif phase == "restored_skate":
        need(shot == 8 and manual == 0 and not row["active"] and row["actual_named_hit"] and near(t, 4) and near(f, 1), "actual completed orbit restored Skate")
    elif phase == "manual_hero":
        need(shot == manual == 5 and not row["active"] and row["actual_named_hit"] and row["manual_sent"] is True and near(f, 1), "manual Hero, no automatic cue")
    else:
        need(shot == 5 and manual == 0 and row["active"] is True and row["actual_named_hit"] is True and row["subject_full_envelope"] is True, f"{phase}: actual automatic orbit and whole tire in frame")
        limit = {
            "enter_orbit": t < .75 and f > .7,
            "slow_orbit": .35 < t < 2.8 and f <= .34,
            "resume_mid": t > 2 and .45 <= f <= .85,
            "resume_late": t > 2 and .85 < f < .999,
        }
        need(limit[phase], f"{phase}: real ramp evidence")

def text_for(row, phase, positive, style):
    if positive:
        label = "IMPACT ORBIT" if phase in ("enter_orbit", "slow_orbit") else "RESUMING" if phase in ("resume_mid", "resume_late") else SHOTS[row["shot"]]
        active = phase in ("enter_orbit", "slow_orbit", "resume_mid", "resume_late")
        cue = f"{label}  /  {row['factor']:.2f}×" if active else ""
        badge = f"{row['mode_prefix']} / {label}  ·  {row['surface']}"
        if active:
            badge += f"  ·  {row['factor']:.2f}×"
        need(row["draw_source_badge"] == row["badge_label"] == badge and row["draw_source_cue"] == cue, f"{phase}: source true cue/badge mismatch")
        if cue:
            need(row["title_label"] == cue, f"{phase}: actual title state mismatch")
        else:
            need(row["title_label"] in ("CONTACT  /  LIVE", "IMPACT ANALYTICS"), f"{phase}: stale actual title")
    else:
        cue = ""
        if row["slow_time"] > 0:
            cue = f"IMPACT CAM  /  {row['factor']:.1f}×" if style == "cinematic" else "IMPACT CAM   /   0.3×"
        need(row["draw_source_cue"] == cue and row["draw_source_badge"] == row["badge_label"], f"{phase}: expected legacy draw path")
        # Stock badge may genuinely lag a render because legacy _update_hud
        # does not run with the new truth refresh. It remains evidence, not
        # something this verifier silently normalizes to the new policy.

def pixel(path, row, wh, style):
    need(sha(path) == row["sha256"], f"{path.name}: raw byte SHA mismatch")
    with Image.open(path) as im:
        need(im.format == "PNG" and im.size == wh and im.mode in ("RGB", "RGBA"), f"{path.name}: actual source PNG dimensions/type")
        im.verify()
    with Image.open(path) as im:
        im.load()
        rgb = np.asarray(im.convert("RGB"))
    h, w = rgb.shape[:2]
    need(w == wh[0] and h == wh[1], "decoded dimensions mismatch")
    scene = rgb[int(h*.30):int(h*.84), int(w*.26):int(w*.74)]
    need(float(np.std(scene)) > 8 and len(np.unique(scene[::4, ::4].reshape(-1, 3), axis=0)) > 100, f"{path.name}: center gameplay region flat/empty")
    fit = min(w/1280, h/720)
    x0, x1 = int(25*fit), int((428 if style == "cinematic" else 534)*fit)
    y0, y1 = int((75 if style == "cinematic" else 85)*fit), int((102 if style == "cinematic" else 112)*fit)
    badge = rgb[y0:y1, x0:x1]
    need(badge.size > 0 and float(np.std(badge)) > 9, f"{path.name}: badge raster region empty")
    # Independent human review is still mandatory. Color/contrast cannot
    # establish glyph identity or absence of clipped/overlapping strings.
    return {"scene_stddev": float(np.std(scene)), "badge_stddev": float(np.std(badge)), "badge_roi_xyxy": [x0, y0, x1, y1]}

def verify(folder, expected_sha, style, arm, wh):
    need(re.fullmatch(r"[0-9a-f]{40}", expected_sha) is not None, "explicit immutable source SHA")
    need(style in STYLES and arm in ("default", "positive", "negative") and wh in SIZES, "exact expected arm/style/size")
    manifest_path = folder / "hud-raster-manifest.json"
    need(manifest_path.is_file() and not manifest_path.is_symlink(), "missing actual HUD raster manifest")
    d = json.loads(manifest_path.read_text())
    need(d["schema"] == 1 and d["source_sha"] == expected_sha and d["runtime_sha"] == RUNTIME and d["source_sha256"] == PINS, "exact runtime/source pins")
    need(d["style"] == style and d["arm"] == arm and tuple(d["actual_size"]) == wh and d["renderer"] == "forward_plus" and d["driver"] == "vulkan" and d["display"] not in ("", "headless") and bool(d["device"]), "actual matching native renderer and arm")
    need(d["verdict"] == "CAPTURED_PENDING_INDEPENDENT_PIXEL_REVIEW" and d["failures"] == [], "runtime capture not complete")
    need(d["staged_start_not_natural"] is True and d["normal_game_camera_after_release"] is True and d["no_manual_hud_refresh"] is True, "declared actual staging scope")
    need(d["runtime_trace"] == "runtime.jsonl" and sha(folder / "runtime.jsonl") == d["runtime_trace_sha256"], "actual runtime trace SHA mismatch")
    trace = [json.loads(line) for line in (folder / "runtime.jsonl").read_text().splitlines() if line.strip()]
    need(trace and trace[0]["event"] == "session_start" and trace[-1]["event"] == "session_end", "complete actual trace")
    need(trace[0]["data"]["renderer"] == "forward_plus" and trace[0]["data"]["display_driver"] == d["display"] and trace[0]["data"]["physics_hz"] == 120 and trace[0]["data"]["sample_stride"] == 1, "trace renderer/tick identity")
    need(all(row["seq"] == i+1 for i, row in enumerate(trace)) and all(a["physics_tick"] <= b["physics_tick"] for a, b in zip(trace, trace[1:])), "complete ordered runtime events")
    route, target = d["actual_source_swept_route"], d["target_id"]
    need(target == "B0-SITE-01" and route["id"] == target and route["tire_id"] == "monster_truck" and route["tire_mass_kg"] == 205 and vec(route["start"]) and vec(route["velocity"]) and .02 < route["safe"] < route["unsafe"] < 1 and near(math.sqrt(sum(x*x for x in route["velocity"])), 100/3.6, .05), "actual swept authored staging")
    events = {name: [r for r in trace if r["event"] == name and r["data"].get("target", r["data"].get("id")) == target] for name in ("career_hit", "career_moving_prop_impact", "career_moving_crate_release", "impact_cinematic_enter")}
    need(all(events.values()), "actual named hit/manifold/moving crate/orbit events absent")
    hit, impact, released, enter = [events[name][0] for name in events]
    need(hit["data"]["evidence_type"] in ("solver_manifold", "solver_body_delta") and hit["data"]["speed_mps"] >= 25 and hit["data"]["evidence_ns"] > 0 and impact["data"]["direct"] is True and impact["data"]["impulse_ns"] > 0 and impact["data"]["source_mass_kg"] == 205 and impact["data"]["fracture_gate"]["fractured"] is True and released["data"]["pieces"] >= 3, "actual high-speed dynamic physical crate fracture")
    exits = [r for r in trace if r["event"] == "impact_cinematic_exit" and r["data"].get("reason") == "complete"]
    need(exits and near(exits[0]["data"]["elapsed_real_s"], 4) and hit["physics_tick"] <= enter["physics_tick"] < exits[0]["physics_tick"], "actual complete 4s orbit before resume")
    need(set(d["rows"]) == set(PHASES), "exact required frame phases")
    obs = d["observations"]
    need(isinstance(obs, list) and len(obs) > 7 and all(a["process_frame"] < b["process_frame"] and a["physics_tick"] <= b["physics_tick"] for a, b in zip(obs, obs[1:])), "increasing late process observations")
    by_frame = {r["process_frame"]: r for r in obs}
    need(len(by_frame) == len(obs), "duplicate actual process observations")
    prior = -1
    hashes = set()
    images = []
    need({p.name for p in folder.glob("*.png")} == {phase+".png" for phase in PHASES}, "missing/extra raw PNGs")
    for phase in PHASES:
        row = d["rows"][phase]
        need(row["phase"] == phase and row["png"] == phase+".png" and tuple(row["size"]) == wh and row["hud_style_script"] == STYLES[style], f"{phase}: actual phase/source style identity")
        need(row["same_runtime_state"] is True and row["process_frame"] == row["post_process_frame"] and row["physics_tick"] == row["post_physics_tick"] and row["process_frame"] > prior and row["draw_calls"] > 0 and row["primitives"] > 0, f"{phase}: same actual postdraw witness/order")
        need(row["relative_tick"] == row["physics_tick"]-d["release_tick"] and by_frame.get(row["process_frame"]) == {k:v for k,v in row.items() if k not in DRAW_FIELDS}, f"{phase}: exact independent late source observation")
        phase_for(row, phase)
        text_for(row, phase, arm == "positive", style)
        if phase == "ordinary_skate":
            need(row["physics_tick"] < hit["physics_tick"], "pre-hit real frame order")
        elif phase in ("enter_orbit", "slow_orbit", "resume_mid", "resume_late"):
            need(row["tracked_id"] == target and enter["physics_tick"] <= row["physics_tick"] <= exits[0]["physics_tick"], f"{phase}: named live orbit physical trace")
        else:
            need(row["physics_tick"] >= exits[0]["physics_tick"], f"{phase}: restored after real exit")
        need(row["sha256"] not in hashes, f"{phase}: repeated raw image")
        hashes.add(row["sha256"]);prior=row["process_frame"]
        images.append({"phase":phase,"file":row["png"],"sha256":row["sha256"],"source_badge":row["draw_source_badge"],"source_cue":row["draw_source_cue"],"pixels":pixel(folder / row["png"],row,wh,style)})
    return {"verdict":"RAW_ACTUAL_RASTER_TRACE_PASS_PENDING_INDEPENDENT_GLYPH_INSPECTION","source_sha":expected_sha,"style":style,"arm":arm,"size":wh,"actual_images":images,"observations":len(obs),"runtime_trace_sha256":d["runtime_trace_sha256"],"hit_speed_mps":hit["data"]["speed_mps"],"impulse_ns":hit["data"]["evidence_ns"],"actual_pieces":released["data"]["pieces"],"device":d["device"],"independent_manual_acceptance_required": True}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder", type=Path);p.add_argument("--source-sha", required=True);p.add_argument("--style",choices=STYLES,required=True);p.add_argument("--arm",choices=("default","positive","negative"),required=True);p.add_argument("--size",required=True)
    a=p.parse_args()
    try:
        wh=tuple(int(x) for x in a.size.split("x"))
        print(json.dumps(verify(a.folder,a.source_sha,a.style,a.arm,wh),indent=2))
    except (Rejected, KeyError, TypeError, ValueError, OSError, IndexError, AttributeError) as e:
        print(json.dumps({"verdict":"REJECT","reason":str(e)},indent=2));return 1
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
