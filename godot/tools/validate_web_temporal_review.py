"""Strict actual post-draw capture witness validator. No engine simulator.

The synthetic unit fixtures below test validation logic only.
"""
import base64
import hashlib
import math
import re
import statistics
import struct
from pathlib import Path
from validate_web_legal_launch_route import ROUTE as LEGAL_UI_ROUTE,validate_ui_input

FRAME_COUNT = 60
MAX_IMAGE_BYTES = 2_000_000
ENGINE_STRING = "4.8-stable (official)"
ENGINE_IDENTITY = {"major":4,"minor":8,"patch":0,"status":"stable","build":"official",
                   "hash":"6b1d9928daae3867beddb1110a99468b4b09cf34"}
ENGINE_BANNER = "log: Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org"
ALIGNED_START_TICK = 56
ALIGNED_STRIDE = 8
ALIGNED_PRE_ROLL = 6
DUST_CONTROL_MASK=1<<19
SHADOW_CONTRIBUTION_MASK=1<<18
DUST_CONTROL_SAMPLE_INDICES=(0,19,39,59)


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


def environment_clocks(value):
    return type(value) is dict and "world_life_clock" in value and set(value) <= {
        "world_life_clock","ground_wind_clock","meadow_wind_clock","regional_weather_clock"
    } and all(number(v) and v>=0 for v in value.values())


def validate_engine_identity(row):
    identity=row.get("engine_identity")
    require(type(identity) is dict and identity==ENGINE_IDENTITY
            and all(type(identity[k]) is int for k in ("major","minor","patch")), "exact structured actual engine identity")
    require(row.get("engine_version")==ENGINE_STRING and row.get("render_method")=="gl_compatibility",
            "actual engine string/renderer")


def validate_engine_console(events,device):
    # Independent engine banner and real browser GL context witness. Neither
    # accepts a guessed version prefix nor substitutes for per-frame identity.
    require(type(events) is list and events.count(ENGINE_BANNER)==1,"actual exact Godot engine console banner")
    require(len([s for s in events if s.startswith("log: OpenGL API OpenGL ES 3.0 (WebGL 2.0 (")
                 and " - Compatibility - Using Device: " in s])==1,"actual WebGL2 Compatibility console banner")
    require(type(device) is dict and device.get("webgl2_context") is True
            and type(device.get("gl_version")) is str and device["gl_version"].startswith("WebGL 2.0 (")
            and type(device.get("glsl_version")) is str and device["glsl_version"].startswith("WebGL GLSL ES 3.00 ("),
            "actual browser WebGL2 context/version")
    require(type(device.get("browser_version")) is str and bool(device["browser_version"].strip()),
            "actual Playwright browser.version")


def validate_alignment(alignment,rows):
    require(type(alignment) is dict and set(alignment)=={"mode","start_tick","stride","pre_roll","request_press","request_release","launch"},
            "actual aligned public launch witness fields")
    require(alignment["mode"]=="public_space_at_final_ready_draw" and alignment["start_tick"]==ALIGNED_START_TICK
            and alignment["stride"]==ALIGNED_STRIDE,"predeclared aligned capture schedule")
    press=alignment["request_press"];release=alignment["request_release"]
    launch=alignment["launch"];before=launch["before"];after=launch["after"]
    require(type(launch) is dict and set(launch)=={"process_frame","physics_frame","before","after","time_scale","physics_paused"},
            "actual launch anchor")
    for event,pressed in ((press,True),(release,False)):
        require(type(event) is dict and set(event)=={"process_frame","physics_frame","tick","run_id","keycode","pressed","echo"}
                and all(integer(event[k]) for k in ("process_frame","physics_frame","tick","run_id","keycode"))
                and event["keycode"]==32 and event["pressed"] is pressed and event["echo"] is False
                and event["tick"]==0 and event["run_id"]==before["run_id"],"real browser Space pair")
    require(press["process_frame"]<=release["process_frame"]<=launch["process_frame"]
            and press["physics_frame"]<=release["physics_frame"]<=launch["physics_frame"],"actual Space request before launch boundary")
    require(type(before) is dict and set(before)=={"state","run_id","shots","tick","frozen"}
            and before["state"]=="READY" and before["frozen"] is True and before["tick"]==0
            and integer(before["run_id"]) and integer(before["shots"]) and before["shots"]>0,
            "actual legal frozen READY launch source")
    require(type(after) is dict and set(after)=={"state","run_id","shots","tick","frozen","velocity"}
            and after["state"]=="RUNNING" and after["run_id"]==before["run_id"]+1
            and after["shots"]==before["shots"]-1 and after["tick"]==0 and after["frozen"] is False
            and vec(after["velocity"],3) and any(x!=0 for x in after["velocity"]),"actual public input launched at tick zero")
    require(launch["process_frame"]==rows[59]["process_frame"] and launch["physics_frame"]==rows[59]["physics_frame"]
            and launch["time_scale"]==1.0 and launch["physics_paused"] is False,
            "actual final READY draw anchors unchanged 1x solver")
    require(all(r["tick"]==0 and r["run_id"]==before["run_id"] for r in rows[:60]),"aligned READY state")
    pre=alignment["pre_roll"]
    require(type(pre) is list and len(pre)==ALIGNED_PRE_ROLL,"actual bounded pre-roll readbacks")
    for i,r in enumerate(pre,1):
        tick=i*ALIGNED_STRIDE
        require(type(r) is dict and set(r)=={"tick","process_frame","physics_frame","scene_time","distance",
                "process_delta_seconds","environment_clocks","time_scale","image_size","png_sha256"}
                and r["tick"]==tick and r["process_frame"]==launch["process_frame"]+i
                and r["physics_frame"]==launch["physics_frame"]+tick and r["time_scale"]==1.0,
                "exact actual pre-roll solver/draw identity")
        require(number(r["scene_time"]) and r["scene_time"]>0 and number(r["distance"]) and r["distance"]>=0
                and number(r["process_delta_seconds"]) and r["process_delta_seconds"]>=0
                and environment_clocks(r["environment_clocks"])
                and r["image_size"]==rows[60]["image_size"]
                and type(r["png_sha256"]) is str and re.fullmatch(r"[0-9a-f]{64}",r["png_sha256"]) is not None,
                "actual pre-roll readback identity")
        if i>1:require(r["scene_time"]>pre[i-2]["scene_time"],"actual pre-roll clock progression")
    for i,r in enumerate(rows[60:]):
        tick=ALIGNED_START_TICK+i*ALIGNED_STRIDE
        require(r["tick"]==tick and r["physics_frame"]==launch["physics_frame"]+tick
                and r["process_frame"]==launch["process_frame"]+ALIGNED_PRE_ROLL+1+i
                and r["time_scale"]==1.0 and r["run_id"]==after["run_id"],
                "actual moving tick/frame anchored to launch")
    require(rows[60]["scene_time"]>pre[-1]["scene_time"],"actual moving clock after pre-roll")


def validate_inspection(row):
    w=row.get("inspection")
    fields={"process_frame","physics_frame","tick","body","camera","eye","look","source_ground_y",
            "fov","near","far","viewport","scale","scaling_mode","msaa","taa","screen_aa","cull_mask",
            "shared_world","gameplay_camera_still_current","inspection_camera_current"}
    require(type(w) is dict and set(w)==fields,"actual separate inspection witness")
    require(all(w[k]==row[k] for k in ("process_frame","physics_frame","tick")) and w["body"]==row["tire"],
            "actual inspection and gameplay same frame/body")
    require(all(w[k] is True for k in ("shared_world","gameplay_camera_still_current","inspection_camera_current")),
            "actual shared world and independent camera")
    require(transform(w["camera"]) and vec(w["eye"],3) and vec(w["look"],3) and number(w["source_ground_y"]),
            "actual inspection coordinates")
    require(w["camera"]["origin"]==w["eye"],"actual inspection origin")
    center=row["tire"]["origin"]
    eye=[center[0]-2.2,max(center[1]+1.45,w["source_ground_y"]+1.25),center[2]+2.1]
    look=[center[0],center[1]-.08,center[2]]
    # Only declared float32 source formula audit; matching across arms is exact.
    require(all(math.isclose(a,b,abs_tol=.0001) for a,b in zip(w["eye"],eye))
            and all(math.isclose(a,b,abs_tol=.0001) for a,b in zip(w["look"],look)),
            "actual fixed inspection source-relative pose")
    require(w["fov"]==55 and math.isclose(w["near"],.05,abs_tol=1e-6) and w["far"]==1500,
            "actual fixed inspection optics")
    require(w["viewport"]==row["raster_viewport"]==row["image_size"]==[960,540] and w["scale"]==row["scale"],
            "actual separate raster dimensions / real selected scale")
    require(all(integer(w[k]) for k in ("scaling_mode","msaa","screen_aa","cull_mask")) and type(w["taa"]) is bool,
            "actual inspection render budget")


def validate_dust_control(row,index,output=None):
    w=row.get("dust_control")
    fields={"root_mask","full_mask","isolated_mask","original_layers","actual_dust_layers","other_layer_users",
        "gameplay_includes_dust","full_inspection_includes_dust","isolated_only_dust_excluded",
        "actual_seed","actual_use_fixed_seed","actual_fixed_fps","actual_fractional_delta","actual_speed_scale",
        "actual_process_delta_seconds","actual_emitting","actual_process_internal","actual_visible_in_tree",
        "actual_local_coordinates","actual_lifetime","actual_amount","actual_visibility_aabb",
        "actual_emitter_position","actual_physics_interpolation_mode","process_frame","physics_frame","tick","camera"}
    require(type(w) is dict and set(w)==fields,"actual additive dust control witness")
    require(w["original_layers"]==1 and w["actual_dust_layers"]==DUST_CONTROL_MASK and w["other_layer_users"]==0,
            "actual unique dust render layer")
    require(all(integer(w[k]) for k in ("root_mask","full_mask","isolated_mask","actual_seed","actual_fixed_fps","actual_amount","actual_physics_interpolation_mode")),
            "actual dust masks/seed/settings types")
    require(w["root_mask"]==w["full_mask"]==row["inspection"]["cull_mask"] and w["root_mask"]&DUST_CONTROL_MASK!=0
            and w["root_mask"]&1!=0 and w["isolated_mask"]==(w["full_mask"]&~DUST_CONTROL_MASK),
            "actual root and full retain dust, extra removes exactly dust bit")
    require(all(w[k] is True for k in ("gameplay_includes_dust","full_inspection_includes_dust","isolated_only_dust_excluded")),
            "actual independent dust view")
    require(all(type(w[k]) is bool for k in ("actual_use_fixed_seed","actual_fractional_delta","actual_emitting","actual_process_internal","actual_visible_in_tree","actual_local_coordinates")),
            "actual emitter state")
    require(all(number(w[k]) and w[k]>=0 for k in ("actual_speed_scale","actual_process_delta_seconds","actual_lifetime"))
            and w["actual_lifetime"]>0 and w["actual_amount"]>0 and vec(w["actual_emitter_position"],3),
            "actual untouched emitter timing and position")
    bbox=w["actual_visibility_aabb"]
    require(type(bbox) is dict and set(bbox)=={"position","size"} and vec(bbox["position"],3)
            and vec(bbox["size"],3) and min(bbox["size"])>=0,"actual configured visibility AABB")
    require(all(w[k]==row[k] for k in ("tick","process_frame","physics_frame")) and w["camera"]==row["inspection"]["camera"],
            "actual exact simultaneous inspection pose/frame")
    selected=index%FRAME_COUNT in DUST_CONTROL_SAMPLE_INDICES
    if not selected:
        require("dust_control_png" not in row and "dust_control_image_size" not in row,"unexpected extra diagnostic raster")
        return None
    require(type(row.get("dust_control_png")) is str and len(row["dust_control_png"])<=MAX_IMAGE_BYTES*4//3+4,
            "bounded actual extra raster")
    raw=base64.b64decode(row["dust_control_png"],validate=True)
    require(24<=len(raw)<=MAX_IMAGE_BYTES and raw.startswith(b"\x89PNG\r\n\x1a\n") and row["dust_control_image_size"]==row["image_size"]==[960,540],
            "actual extra PNG header/size")
    from io import BytesIO
    from PIL import Image
    with Image.open(BytesIO(raw)) as im:
        im.load()
        require(list(im.size)==row["dust_control_image_size"],"actual decoded extra raster size")
    if output is not None:(Path(output)/f"dust-control-{row['phase'].lower()}-{index:03d}.png").write_bytes(raw)
    return hashlib.sha256(raw).hexdigest()


def validate_shadow_contribution(row,index,output=None):
    w=row.get("shadow_contribution")
    fields={"dedicated_layer","original_root_mask","original_full_mask","original_dust_free_mask","without_mask","other_layer_users","same_world","same_pose","original_views_include_all_shadow_slots","without_excludes_only_shadow_slots","slots","process_frame","physics_frame","tick","camera"}
    require(type(w) is dict and set(w)==fields,"actual additive shadow contribution witness")
    d=row["dust_control"]
    require(w["dedicated_layer"]==SHADOW_CONTRIBUTION_MASK and w["other_layer_users"]==0 and w["original_root_mask"]==d["root_mask"] and w["original_full_mask"]==d["full_mask"] and w["original_dust_free_mask"]==d["isolated_mask"],"actual original full and dust-free camera masks preserved")
    require(w["original_root_mask"]&SHADOW_CONTRIBUTION_MASK!=0 and w["original_full_mask"]&SHADOW_CONTRIBUTION_MASK!=0 and w["original_dust_free_mask"]&SHADOW_CONTRIBUTION_MASK!=0 and w["without_mask"]==w["original_dust_free_mask"]&~SHADOW_CONTRIBUTION_MASK,"actual no-shadow view excludes exactly one unique visual layer")
    require(all(w[k] is True for k in ("same_world","same_pose","original_views_include_all_shadow_slots","without_excludes_only_shadow_slots")) and all(w[k]==row[k] for k in ("tick","process_frame","physics_frame")) and w["camera"]==row["inspection"]["camera"]==d["camera"],"actual exact shared world/camera/frame/solver identity")
    slots=w["slots"]
    require(type(slots) is list and len(slots)==14,"exact actual projector slot capacity")
    for i,slot in enumerate(slots):
        require(type(slot) is dict and set(slot)=={"slot","original_layer","actual_layer","visible","strength","viewport_vertices"} and slot["slot"]==i and slot["original_layer"]==1 and slot["actual_layer"]==SHADOW_CONTRIBUTION_MASK and type(slot["visible"]) is bool,"actual unchanged material projection draw layer identity")
        require((slot["strength"] is None and slot["visible"] is False) or (number(slot["strength"]) and 0<=slot["strength"]<=.65),"actual numeric visible strength; unset inactive invisible preserved as null")
        vertices=slot["viewport_vertices"]
        require(type(vertices) is list and len(vertices)%3==0 and len(vertices)<=256 and (slot["visible"] or not vertices),"actual existing projected triangle list")
        require(all(type(v) is dict and set(v)=={"pixel","behind"} and vec(v["pixel"],2) and type(v["behind"]) is bool for v in vertices),"actual camera projected slot geometry")
    selected=index%FRAME_COUNT in DUST_CONTROL_SAMPLE_INDICES
    if not selected:
        require(not any(k in row for k in ("without_shadow_png","without_shadow_image_size")),"unexpected extra shadow contribution raster")
        return None
    require(type(row.get("without_shadow_png")) is str and len(row["without_shadow_png"])<=MAX_IMAGE_BYTES*4//3+4,"bounded actual no-shadow raster")
    raw=base64.b64decode(row["without_shadow_png"],validate=True)
    require(24<=len(raw)<=MAX_IMAGE_BYTES and raw.startswith(b"\x89PNG\r\n\x1a\n") and row["without_shadow_image_size"]==row["dust_control_image_size"]==row["image_size"]==[960,540],"actual simultaneous no-shadow PNG")
    from io import BytesIO
    from PIL import Image
    with Image.open(BytesIO(raw)) as im:
        im.load()
        require(list(im.size)==row["image_size"],"actual decoded no-shadow PNG")
    if output is not None:(Path(output)/f"{row['phase'].lower()}-{index:03d}-without-shadow.png").write_bytes(raw)
    return hashlib.sha256(raw).hexdigest()


def validate_capture(payload, mode, scale, output=None, expected_circle=False, require_aligned=False, expected_ui_route=None):
    require(mode in ("images", "timing", "inspection","inspection-dust-control","inspection-shadow-contribution") and payload.get("mode") == mode, "mode")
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
        validate_engine_identity(row)
        require(number(row.get("process_delta_seconds")) and row["process_delta_seconds"]>=0,"actual process delta")
        require(environment_clocks(row.get("environment_clocks")),"actual world/material animation clocks")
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
        if mode in ("images","inspection","inspection-dust-control","inspection-shadow-contribution"):
            if mode in ("inspection","inspection-dust-control","inspection-shadow-contribution"): validate_inspection(row)
            else: require("inspection" not in row and "raster_viewport" not in row,"inspection cannot substitute for gameplay images")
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
            if mode in ("inspection-dust-control","inspection-shadow-contribution"):
                extra_sha=validate_dust_control(row,i,output)
                if extra_sha is not None:
                    clean.pop("dust_control_png")
                    clean["dust_control_png_sha256"]=extra_sha
            else:
                require(not any(k in row for k in ("dust_control","dust_control_png","dust_control_image_size")),"extra dust control cannot substitute for original raster")
            if mode=="inspection-shadow-contribution":
                shadow_sha=validate_shadow_contribution(row,i,output)
                if shadow_sha is not None:
                    clean.pop("without_shadow_png")
                    clean["without_shadow_png_sha256"]=shadow_sha
            else:
                require(not any(k in row for k in ("shadow_contribution","without_shadow_png","without_shadow_image_size")),"extra shadow contribution cannot substitute for original raster")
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
            require(not any(k in row for k in ("png","image_process_frame","image_physics_frame","image_size","terrain_probe_points","dust_control","dust_control_png","dust_control_image_size","shadow_contribution","without_shadow_png","without_shadow_image_size")), "readback in timing arm")
            require(not shadow.get("hero_mesh_world_points") and not shadow.get("hero_mesh_viewport_points"), "mesh readback in timing arm")
        rows_out.append(clean)
    for phase in ("READY","RUNNING"):
        require(len(elapsed[phase]) == FRAME_COUNT-1, "timing sequence")
    require(rows[-1]["physics_frame"] > rows[FRAME_COUNT]["physics_frame"] and rows[-1]["tick"] > rows[FRAME_COUNT]["tick"] and rows[-1]["distance"] > rows[FRAME_COUNT]["distance"], "no actual rolling progression")
    timing = {}
    for phase, values in elapsed.items():
        ordered=sorted(values)
        timing[phase]={"median_ms":statistics.median(values),"p95_ms":ordered[math.ceil(.95*len(values))-1],"p99_ms":ordered[math.ceil(.99*len(values))-1],"long_over_50ms":sum(v>50 for v in values)}
    result={"rows":rows_out,"timing_diagnostics":timing,"timing_valid_for_device_comparison":mode=="timing"}
    if require_aligned:
        require(mode in ("images","inspection","inspection-dust-control","inspection-shadow-contribution"),"aligned route must retain actual images")
        validate_alignment(payload.get("alignment"),rows_out)
        result["alignment"]=payload["alignment"]
    else:
        require(mode not in ("inspection","inspection-dust-control","inspection-shadow-contribution"),"inspection requires exact aligned launch")
        require("alignment" not in payload,"unexpected aligned launch witness")
    if expected_ui_route is not None:
        require(expected_ui_route==LEGAL_UI_ROUTE and require_aligned,"explicit actual legal UI route requires original alignment")
        result["legal_ui_route"]=validate_ui_input(payload.get("legal_ui_route"),result["alignment"],rows_out[0])
    else:
        require("legal_ui_route" not in payload,"unexpected actual legal UI route witness")
    return result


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

def exact_inspection_pose_pairs(a,b):
    """Separate diagnostic. No substitution for actual gameplay camera proof."""
    import json
    fields=("phase","process_frame","physics_frame","tick","scene_time","world","tire","velocity",
            "angular_velocity","distance","score","hits","time_scale","environment_clocks")
    inspection_fields=("camera","eye","look","source_ground_y","fov","near","far","viewport",
                       "scaling_mode","msaa","taa","screen_aa","cull_mask")
    def key(row):
        return json.dumps([*[row[k] for k in fields],*[row["inspection"][k] for k in inspection_fields]],
                          sort_keys=True,separators=(",",":"))
    other={}
    for row in b:other.setdefault(key(row),[]).append(row)
    result=[]
    for row in a:
        matches=other.get(key(row),[])
        if matches:result.append((row,matches.pop(0)))
    return result
