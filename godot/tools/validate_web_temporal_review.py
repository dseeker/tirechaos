"""Strict actual post-draw capture witness validator. No engine simulator.

The synthetic unit fixtures below test validation logic only.
"""
import base64
import hashlib
import math
import statistics
import struct
from pathlib import Path

FRAME_COUNT = 60
MAX_IMAGE_BYTES = 2_000_000


def require(condition, label):
    if not condition:
        raise ValueError(label)


def number(value):
    return type(value) in (float, int) and math.isfinite(value)


def integer(value):
    return type(value) is int and value >= 0


def vec(value, size):
    return type(value) is list and len(value) == size and all(map(number, value))


def transform(value):
    return type(value) is dict and vec(value.get("origin"), 3) and type(value.get("basis")) is list and len(value["basis"]) == 3 and all(vec(v, 3) for v in value["basis"])


def validate_capture(payload, mode, scale, output=None, expected_circle=False):
    require(mode in ("images", "timing") and payload.get("mode") == mode, "mode")
    require(payload.get("error") == "", "observer error")
    require(type(payload.get("ready")) is int and payload["ready"] == FRAME_COUNT and type(payload.get("running")) is int and payload["running"] == FRAME_COUNT, "phase counts")
    rows = payload.get("rows")
    require(type(rows) is list and len(rows) == FRAME_COUNT * 2, "row count")
    rows_out = []
    elapsed = {}
    ready_run = None
    seen = set()
    for i, row in enumerate(rows):
        phase = "READY" if i < FRAME_COUNT else "RUNNING"
        require(type(row) is dict and row.get("phase") == phase, "phase")
        for key in ("process_frame", "physics_frame", "tick", "run_id", "time_usec", "score", "hits", "quality"):
            require(integer(row.get(key)), key)
        frame = row["process_frame"]
        require(frame not in seen, "duplicate actual process frame")
        seen.add(frame)
        require(row["physics_paused"] is False, "game paused")
        require(number(row["time_scale"]) and 0 < row["time_scale"] <= 1, "time scale")
        require(number(row["distance"]) and row["distance"] >= 0 and number(row["scene_time"]) and row["scene_time"]>=0, "distance/scene time")
        require(row["quality"] == 2 and number(row["scale"]) and math.isclose(row["scale"], scale, abs_tol=1e-5), "actual high scale")
        require(transform(row.get("tire")) and transform(row.get("camera")) and vec(row.get("velocity"),3) and vec(row.get("angular_velocity"),3), "physical pose")
        require(vec(row.get("viewport"),2) and min(row["viewport"]) > 0, "viewport")
        require(all(number(row.get(k)) for k in ("near","far","fov")) and 0 < row["near"] < row["far"] and 0 < row["fov"] < 180, "camera")
        require(type(row.get("world")) is str and bool(row["world"]), "scene")
        require(type(row.get("engine_version")) is str and row["engine_version"].startswith("4.8.") and row.get("render_method")=="gl_compatibility", "actual engine/renderer")
        shadow = row.get("shadow")
        require(type(shadow) is dict and shadow.get("backend") == "world_ground_projected_mesh" and shadow.get("shadow_map_enabled") is False, "shadow backend")
        require(type(shadow.get("oriented_shape_bounds")) is bool and shadow["oriented_shape_bounds"]==expected_circle, "actual circle adapter state")
        require(integer(shadow.get("capacity")) and shadow["capacity"] == 14 and integer(shadow.get("peak_queries_per_tick")) and 0 <= shadow["peak_queries_per_tick"] <= 60, "shadow budget")
        if phase == "RUNNING":
            require(row["distance"] >= 4, "legal moving prefix")
            if ready_run is None:
                ready_run = row["run_id"]
            require(row["run_id"] == ready_run, "run changed")
        if i and rows[i-1]["phase"] == phase:
            prev = rows[i-1]
            require(frame == prev["process_frame"] + 1 and row["physics_frame"] >= prev["physics_frame"] and row["time_usec"] > prev["time_usec"], "missing or reordered render")
            elapsed.setdefault(phase, []).append((row["time_usec"] - prev["time_usec"])/1000)
        clean = dict(row)
        if mode == "images":
            require(integer(row.get("image_process_frame")) and row["image_process_frame"] == frame and integer(row.get("image_physics_frame")) and row["image_physics_frame"] == row["physics_frame"], "image/telemetry ID mismatch")
            require(type(row.get("png")) is str and len(row["png"]) <= MAX_IMAGE_BYTES * 4//3+4, "image bound")
            raw = base64.b64decode(row["png"], validate=True)
            require(24 <= len(raw) <= MAX_IMAGE_BYTES and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[12:16] == b"IHDR", "PNG header")
            require(type(row.get("image_size")) is list and len(row["image_size"]) == 2 and all(map(integer,row["image_size"])), "image dimensions")
            require(list(struct.unpack(">II",raw[16:24])) == row["image_size"] and min(row["image_size"]) > 0, "PNG dimensions")
            # Full decode mandatory, not just signature and size.
            from io import BytesIO
            from PIL import Image
            with Image.open(BytesIO(raw)) as im:
                im.load()
                require(list(im.size) == row["image_size"], "decoded dimensions")
            clean.pop("png")
            clean["png_sha256"] = hashlib.sha256(raw).hexdigest()
            if output is not None:
                (Path(output) / f"{phase.lower()}-{i:03d}.png").write_bytes(raw)
            probes=row.get("terrain_probe_points")
            require(type(probes) is list and len(probes)<=36, "actual terrain probe bound")
            ids=set()
            for probe in probes:
                require(type(probe) is dict and integer(probe.get("id")) and probe["id"] not in ids and vec(probe.get("world"),3) and vec(probe.get("uv"),2) and all(0<=v<=1 for v in probe["uv"]), "actual terrain probe")
                ids.add(probe["id"])
            if shadow.get("hero_mesh_visible"):
                points = shadow.get("hero_mesh_world_points")
                pixels = shadow.get("hero_mesh_viewport_points")
                require(type(points) is list and type(pixels) is list and len(points) == len(pixels) > 2 and all(vec(v,3) for v in points) and all(vec(v,2) for v in pixels), "actual visible mesh geometry")
        else:
            require(not any(k in row for k in ("png","image_process_frame","image_physics_frame","image_size","terrain_probe_points")), "readback in timing arm")
            require(not shadow.get("hero_mesh_world_points") and not shadow.get("hero_mesh_viewport_points"), "mesh readback in timing arm")
        rows_out.append(clean)
    for phase in ("READY","RUNNING"):
        require(len(elapsed[phase]) == FRAME_COUNT-1, "timing sequence")
    require(rows[-1]["physics_frame"] > rows[FRAME_COUNT]["physics_frame"] and rows[-1]["tick"] > rows[FRAME_COUNT]["tick"] and rows[-1]["distance"] > rows[FRAME_COUNT]["distance"], "no actual rolling progression")
    timing = {}
    for phase, values in elapsed.items():
        ordered=sorted(values)
        timing[phase]={"median_ms":statistics.median(values),"p95_ms":ordered[math.ceil(.95*len(values))-1],"p99_ms":ordered[math.ceil(.99*len(values))-1],"long_over_50ms":sum(v>50 for v in values)}
    return {"rows":rows_out,"timing_diagnostics":timing,"timing_valid_for_device_comparison":mode=="timing"}


def exact_pose_pairs(a, b):
    """No world-pose interpolation or tolerance invented for unmatched routes."""
    fields=("phase","tick","scene_time","world","tire","velocity","angular_velocity","camera","fov","near","far","viewport","distance","score","hits","time_scale")
    def key(row):
        import json
        return json.dumps([row[k] for k in fields],sort_keys=True,separators=(",",":"))
    other={}
    for row in b:
        other.setdefault(key(row),[]).append(row)
    pairs=[]
    for row in a:
        matches=other.get(key(row),[])
        if matches:
            pairs.append((row,matches.pop(0)))
    return pairs
