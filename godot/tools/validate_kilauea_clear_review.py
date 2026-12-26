"""Actual matched Kilauea renderer evidence; not a visual quality score."""
import argparse,hashlib,json,math,re,struct
from pathlib import Path
from statistics import median
from PIL import Image,ImageChops,ImageStat
SITES=("01-wide-basin","02-mid-basin","03-near-crust","04-near-crust-later","05-crust-boundary","06-authored-small-pool","07-rim-horizon","08-rim-sky")
POSE=("source_xz_m","terrain_altitude_m","lava_sdf_m","ground_world","eye_world","target_world","physical_vertical_fov_deg","physical_focal_mm","manual_ev100","phase_s")
ERROR=re.compile(r"SCRIPT ERROR:|SHADER ERROR:|Shader compilation failed|Parse Error:",re.I)
def require(cond,label):
    if not cond: raise ValueError(label)
def finite(value):
    if isinstance(value,list): return bool(value) and all(finite(v) for v in value)
    return type(value) in (float,int) and math.isfinite(value)
def validate(directory,variant,commit):
    d=Path(directory);m=json.loads((d/"kilauea-clear-views.json").read_text())
    require(re.fullmatch(r"[a-f0-9]{40}",commit) is not None and m["source_sha"]==commit,"source SHA")
    require(m["renderer"]=="forward_plus" and m["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",m["device"],re.I),"actual CPU Vulkan Forward+")
    require(all(m[k] is True for k in ("physical_units","software_review","same_ready_tire","taa","authored_heat_not_observed_lava")) and m["msaa"]==1,"actual renderer/career profile")
    require(m["candidate"] is (variant=="candidate") and m["shader"]=="res://shaders/mountain.gdshader" and m["plume_luminance"]==1.0,"actual refinement shader and plume binding")
    lighting=m["lighting"]
    expected_sky="kloofendal_43d_clear_puresky.hdr" if variant=="candidate" else "kloofendal_48d_partly_cloudy_puresky.hdr"
    expected_az,expected_el=(216.165,42.929) if variant=="candidate" else (214.1,48.0)
    az,el=math.radians(expected_az),math.radians(expected_el)
    expected_direction=(math.sin(az)*math.cos(el),math.sin(el),-math.cos(az)*math.cos(el))
    require(lighting["sky_source"]=="res://assets/skies/"+expected_sky and math.dist(lighting["sun_direction"],expected_direction)<.001 and lighting["sun_lux"]==(79000 if variant=="candidate" else 58000),"actual measured sky/sun coherence")
    survey=m["survey"];basin=survey["basin_heat"]
    require(survey["original_float32_sha256"]=="4cd264223751892b03795f6be01f58cdd142bb8d6b626ef7d7fa71e96b6a9749" and survey["posts"]==4008004 and survey["raw_preserved"] is True,"actual historical terrain")
    require(basin["status"]=="verified authored basin field" and basin["sdf_hash"]=="e0c6c4ddab392c942dbaa9e29260bbfecefc7ab12d443ecf16bf93d59ab84220","actual authored basin SDF")
    vk=(d/"vulkaninfo.txt").read_text();log=(d/"render.log").read_text()
    require("PHYSICAL_DEVICE_TYPE_CPU" in vk and re.search("llvmpipe|lavapipe",vk,re.I),"Vulkan CPU evidence")
    require("KILAUEA FORWARD REVIEW DEVICE " in log and "ACTUAL KILAUEA LAVA VIEW " in log and not ERROR.search(log) and not ERROR.search((d/"import.log").read_text()),"render or import compile evidence")
    rows=m["shots"];require(tuple(r["name"] for r in rows)==SITES,"eight required views")
    for i,r in enumerate(rows):
        name=r["name"];png=(d/(name+".png")).read_bytes()
        require(png[:8]==b"\x89PNG\r\n\x1a\n" and png[12:16]==b"IHDR" and struct.unpack(">II",png[16:24])==(480,270),"actual PNG size")
        require((r["width"],r["height"])==(480,270) and hashlib.sha256(png).hexdigest()==r["sha256"],"PNG hash")
        require(r["primitives"]>0 and r["draws"]>0 and all(finite(r[k]) for k in POSE),"actual frame and physical camera")
        frames=14 if i==0 else 4
        require(r["frames"]==frames and len(re.findall(r"KILAUEA FORWARD REVIEW FRAME "+name+r" \d+ draws=[1-9]\d* primitives=[1-9]\d*",log))==frames,"warmup evidence "+name)
    require(rows[2]["source_xz_m"]==rows[3]["source_xz_m"] and rows[2]["eye_world"]==rows[3]["eye_world"] and rows[2]["phase_s"]!=rows[3]["phase_s"],"matched animation pose")
    for i in [0,1,2,3,5,6,7]:require(rows[i]["lava_sdf_m"]<0,"authored heated focus")
    return m
def metrics(path):
    img=Image.open(path).convert("RGB")
    pixels=list(img.getdata())
    v=sorted(.2126*r+.7152*g+.0722*b for r,g,b in pixels)
    return {"median_luma":median(v),"p90_luma":v[len(v)*9//10],"dark_lt32_pct":100*sum(x<32 for x in v)/len(v),"white_gt245_pct":100*sum(x>245 for x in v)/len(v),"red_gt250_pct":100*sum(r>250 for r,g,b in pixels)/len(v),"hot_orange_pixels_pct":100*sum(r>120 and r>1.5*g and g>1.4*b for r,g,b in pixels)/len(v)}
def compare(base,cand,commit,output=None):
    a=validate(base,"baseline",commit);b=validate(cand,"candidate",commit)
    def common(args):return sorted(x for x in args if not x.startswith("--capture-dir=") and x!="--kilauea-clear-day")
    require(common(a["args"])==common(b["args"]) and a["survey"]==b["survey"] and {k:v for k,v in a["lighting"].items() if k not in ("sky_source","sun_direction","sun_lux","sun_temperature","sun_angular_distance")}=={k:v for k,v in b["lighting"].items() if k not in ("sky_source","sun_direction","sun_lux","sun_temperature","sun_angular_distance")},"matched physical source")
    for x,y in zip(a["shots"],b["shots"]):
        require(all(x[k]==y[k] for k in POSE),"matched pose "+x["name"])
        require(y["fog_density"]==x["fog_density"] and y["fog_altitude_m"]==x["fog_altitude_m"],"matched actual fog/datum")
    require(any(x["sha256"]!=y["sha256"] for x,y in zip(a["shots"],b["shots"])),"all paired frames identical")
    require(b["shots"][2]["sha256"]!=b["shots"][3]["sha256"],"fixed pose phase images identical")
    entries=[]
    for row in a["shots"]:
        n=row["name"];p=Path(base)/(n+".png");q=Path(cand)/(n+".png")
        diff=sum(ImageStat.Stat(ImageChops.difference(Image.open(p).convert("RGB"),Image.open(q).convert("RGB"))).mean)/3
        entries.append({"site":n,"ev100":row["manual_ev100"],"source_xz_m":row["source_xz_m"],"lava_sdf_m":row["lava_sdf_m"],"baseline_fog":row["fog_density"],"candidate_fog":b["shots"][a["shots"].index(row)]["fog_density"],"baseline":metrics(p),"candidate":metrics(q),"mean_abs_rgb":diff})
    report={"source_sha":commit,"baseline_lighting":a["lighting"],"candidate_lighting":b["lighting"],"plume_baseline":a["plume_luminance"],"plume_candidate":b["plume_luminance"],"source_survey":a["survey"],"display_metrics":entries}
    if output:Path(output).write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2));print("Validated eight matched actual CPU Vulkan Forward+ images; not GPU speed or quality acceptance.")
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--dir");p.add_argument("--variant",choices=("baseline","candidate"));p.add_argument("--baseline");p.add_argument("--candidate");p.add_argument("--commit",required=True);p.add_argument("--output")
    o=p.parse_args()
    if o.baseline and o.candidate:compare(o.baseline,o.candidate,o.commit,o.output)
    elif o.dir and o.variant:validate(o.dir,o.variant,o.commit);print("Validated six actual Kilauea frames:",o.variant)
    else:p.error("provide variant or matched pair directories")
