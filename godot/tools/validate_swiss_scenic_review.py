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
         "03-bergwinkel-valley", "04-north-forest-valley", "05-near-ground-contact",
         "06-diagnostic-north-flank","07-diagnostic-southwest-flank")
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
    candidate = variant != "baseline"
    scenic = variant == "refined"
    require(re.fullmatch(r"[a-f0-9]{40}", commit) is not None, "invalid source SHA")
    manifest = json.loads((directory / "swiss-scenic-views.json").read_text())
    require(manifest["source_sha"] == commit, "source SHA mismatch")
    require(manifest["renderer"] == "forward_plus" and manifest["driver"] == "vulkan", "not Forward+ Vulkan")
    require(re.search("llvmpipe|lavapipe", manifest["device"], re.I), "not CPU Vulkan")
    require(all(manifest[k] is True for k in ("physical_units", "software_review", "photo_macro", "taa")), "profile mismatch")
    require(manifest["msaa"] == 1 and manifest["warmup_frames"] == 4 and manifest["first_warmup_frames"] == 14, "AA or warmup mismatch")
    require(manifest["candidate"] is candidate, "candidate mismatch")
    require(manifest["full_survey"] is True and manifest["scenic_requested"] is scenic and manifest["scenic_actual"] is scenic, "national/scenic source mismatch")
    if scenic:
        m=manifest["scenic_snapshot"]
        require(m["source_spacing_m"]==40 and m["source_posts"]==769*769 and m["max_core_source_error_m"]==0 and m["exact_source_posts"]>450000 and 900000<m["visual_triangles"]<1100000 and m["collision_shapes"]==0,"actual scenic source/mesh proof missing")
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

def compare(baseline, exposure, refined, commit, output=None):
    dirs=(Path(baseline),Path(exposure),Path(refined))
    a,b,c=(validate(d,v,commit) for d,v in zip(dirs,("baseline","exposure","refined")))
    def common(args):
        return sorted(x for x in args if not x.startswith("--capture-dir=") and x not in ("--swiss-daylight-exposure","--swiss-scenic-40m"))
    require(common(a["args"])==common(b["args"])==common(c["args"]),"non-matched flags")
    for x,y,z in zip(a["shots"],b["shots"],c["shots"]):
        require(all(x[k]==y[k]==z[k] for k in POSE if k!="manual_ev100"),"non-matched pose "+x["name"])
        require(abs(x["manual_ev100"]-y["manual_ev100"]-1.)<.00001 and y["manual_ev100"]==z["manual_ev100"],"EV isolation "+x["name"])
    for key in ("sun_lux","sun_direction","sun_temperature","sky_nits","sky_shader","ambient_energy","tonemap","tonemap_exposure","fog_density"):
        require(a["lighting"][key]==b["lighting"][key]==c["lighting"][key],"unmatched physical light "+key)
    require(a["shots"][0]["sha256"]!=b["shots"][0]["sha256"],"exposure unchanged")
    require(b["shots"][0]["sha256"]!=c["shots"][0]["sha256"],"summit geometry comparison identical")
    report={"source_sha":commit,"renderer":"actual CPU Vulkan Forward+","full2m_national_source_all_arms":True,"baseline_lighting":a["lighting"],"exposure_lighting":b["lighting"],"refined_lighting":c["lighting"],"scenic_source":c["scenic_snapshot"],"display_luma_8bit":[]}
    for x,y,z in zip(a["shots"],b["shots"],c["shots"]):
        name=x["name"]
        paths=[d/(name+".png") for d in dirs]
        base,exp,ref=[luminance(p) for p in paths]
        # Exposure-only and geometry-only images preserve the exact physical
        # camera and source lighting. Report pixel difference without calling
        # it a subjective visual quality score.
        import PIL.ImageChops
        diff=PIL.ImageChops.difference(Image.open(paths[1]).convert("RGB"),Image.open(paths[2]).convert("RGB"))
        change=sum(max(pixel)>4 for pixel in diff.getdata())*100/(480*270)
        report["display_luma_8bit"].append({"site":name,"baseline_ev100":x["manual_ev100"],"exposure_ev100":y["manual_ev100"],"baseline":base,"exposure":exp,"refined":ref,"geometry_changed_pixels_over4_pct":change,"draws":[x["draws"],y["draws"],z["draws"]],"primitives":[x["primitives"],y["primitives"],z["primitives"]]})
    if output:Path(output).write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2))
    print("Validated seven matched three-arm actual CPU Vulkan Forward+ views; no GPU frame-rate or AAA claim.")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--dir");p.add_argument("--variant",choices=("baseline","exposure","refined"))
    p.add_argument("--baseline");p.add_argument("--exposure");p.add_argument("--refined")
    p.add_argument("--commit",required=True);p.add_argument("--output")
    a=p.parse_args()
    if a.baseline and a.exposure and a.refined:compare(a.baseline,a.exposure,a.refined,a.commit,a.output)
    elif a.dir and a.variant:validate(a.dir,a.variant,a.commit);print("Validated seven exact actual Forward+ frames",a.variant)
    else:p.error("provide a variant or all three comparison directories")
