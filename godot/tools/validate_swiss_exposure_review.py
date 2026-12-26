"""Fail-closed evidence validation, not a visual quality score."""
import argparse
import hashlib
import json
import math
import re
import struct
from PIL import Image
from statistics import median
from pathlib import Path

SITES = ("01-summit-east-valley", "02-southwest-rock-snowline",
         "03-bergwinkel-valley", "04-north-forest-valley", "05-near-ground-contact")
POSE = ("source_xz_m", "terrain_altitude_m", "ground_world", "eye_world",
        "target_world", "physical_vertical_fov_deg", "physical_focal_mm", "manual_ev100")
ERROR = re.compile(r"SCRIPT ERROR:|SHADER ERROR:|Shader compilation failed|Parse Error:", re.I)
def require(condition, label):
    if not condition:
        raise ValueError(label)
def finite(value):
    if isinstance(value, dict):
        return bool(value) and all(finite(v) for v in value.values())
    if isinstance(value, list):
        return bool(value) and all(finite(v) for v in value)
    return type(value) in (float, int) and math.isfinite(value)

def validate(directory, variant, commit):
    directory = Path(directory)
    candidate = variant == "candidate"
    require(re.fullmatch(r"[a-f0-9]{40}", commit) is not None, "invalid source SHA")
    manifest = json.loads((directory / "swiss-exposure-views.json").read_text())
    require(manifest["source_sha"] == commit, "source SHA mismatch")
    require(manifest["renderer"] == "forward_plus" and manifest["driver"] == "vulkan", "not Forward+ Vulkan")
    require(re.search("llvmpipe|lavapipe", manifest["device"], re.I), "not CPU Vulkan")
    require(all(manifest[k] is True for k in ("physical_units", "software_review", "photo_macro", "taa")), "profile mismatch")
    require(manifest["msaa"] == 1 and manifest["warmup_frames"] == 4 and manifest["first_warmup_frames"] == 14, "AA or warmup mismatch")
    require(manifest["candidate"] is candidate, "candidate mismatch")
    shader = "res://shaders/swiss_geospatial_detail.gdshader"
    require(manifest["surface_detail"] is True, "surface material mismatch")
    lighting = manifest["lighting"]
    require(lighting["camera_shutter"] == (320 if candidate else 640), "actual camera shutter mismatch")
    require(lighting["ssao"] is True and lighting["ssil"] is True and lighting["volumetric_fog"] is True, "actual lighting profile mismatch")
    require(manifest["shader"] == shader, "actual shader mismatch")
    vk = (directory / "vulkaninfo.txt").read_text()
    require("PHYSICAL_DEVICE_TYPE_CPU" in vk and re.search("llvmpipe|lavapipe", vk, re.I), "missing Vulkan CPU evidence")
    log = (directory / "render.log").read_text()
    require("SWISS FORWARD REVIEW DEVICE " in log and "ACTUAL SWISS SURFACE VIEW " in log, "missing renderer or frame evidence")
    require(not ERROR.search(log) and not ERROR.search((directory / "import.log").read_text()), "compile failure")
    rows = manifest["shots"]
    require(tuple(row["name"] for row in rows) == SITES, "missing or reordered sites")
    for i, row in enumerate(rows):
        site = row["name"]
        data = (directory / (site + ".png")).read_bytes()
        require(data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR", "not PNG: " + site)
        require(struct.unpack(">II", data[16:24]) == (480, 270) and (row["width"], row["height"]) == (480,270), "size mismatch")
        require(hashlib.sha256(data).hexdigest() == row["sha256"], "hash mismatch: " + site)
        require(row["draws"] > 0 and row["primitives"] > 0, "missing draw evidence: " + site)
        require(all(finite(row[k]) for k in POSE), "invalid pose: " + site)
        frames = 14 if i == 0 else 4
        require(row["frames"] == frames and len(re.findall(r"SWISS FORWARD REVIEW FRAME " + site + r" \d+ draws=[1-9]\d* primitives=[1-9]\d*", log)) == frames, "missing warmup evidence: " + site)
    return manifest

def luminance(path):
    img = Image.open(path).convert("RGB")
    # Output image luminance metrics in display-referred 0..255, not nits.
    vals = sorted(.2126*r + .7152*g + .0722*b for r,g,b in img.getdata())
    return {"mean": sum(vals)/len(vals), "median": median(vals), "p10": vals[len(vals)//10], "p90": vals[len(vals)*9//10], "dark_lt32_pct": 100*sum(v<32 for v in vals)/len(vals)}

def compare(baseline, candidate, commit, output=None):
    a, b = validate(baseline, "baseline", commit), validate(candidate, "candidate", commit)
    def common(args):
        return sorted(x for x in args if not x.startswith("--capture-dir=") and x != "--swiss-daylight-exposure")
    require(common(a["args"]) == common(b["args"]), "non-matched flags")
    for x, y in zip(a["shots"], b["shots"]):
        require(all(x[k] == y[k] for k in POSE if k != "manual_ev100") and abs(x["manual_ev100"] - y["manual_ev100"] - 1.0)<.00001, "non-matched pose: " + x["name"])
    require(any(x["sha256"] != y["sha256"] for x, y in zip(a["shots"], b["shots"])), "all frames identical")
    for key in ("sun_lux","sun_direction","sun_temperature","sky_nits","sky_shader","ambient_energy","tonemap","tonemap_exposure","fog_density"):
        require(a["lighting"][key] == b["lighting"][key], "unmatched physical source: "+key)
    metrics = [{"site":row["name"],"baseline_ev100":row["manual_ev100"],"candidate_ev100":row["manual_ev100"]-1,"baseline":luminance(Path(baseline)/(row["name"]+".png")),"candidate":luminance(Path(candidate)/(row["name"]+".png"))} for row in a["shots"]]
    report={"source_sha":commit,"baseline_lighting":a["lighting"],"candidate_lighting":b["lighting"],"display_luma_8bit":metrics}
    if output: Path(output).write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2))
    print("Validated 5 matched software Forward+ exposure pairs; not GPU performance or visual quality acceptance.")

if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--dir")
    p.add_argument("--variant", choices=("baseline","candidate"))
    p.add_argument("--baseline")
    p.add_argument("--candidate")
    p.add_argument("--commit", required=True)
    p.add_argument("--output")
    opt = p.parse_args()
    if opt.baseline and opt.candidate:
        compare(opt.baseline, opt.candidate, opt.commit, opt.output)
    elif opt.dir and opt.variant:
        validate(opt.dir, opt.variant, opt.commit)
        print("Validated five actual software Forward+ frames:", opt.variant)
    else:
        p.error("provide a variant directory or both comparison directories")
