"""Matched genuine industrial CPU Vulkan views, not GPU speed or art acceptance."""
import argparse,hashlib,json,math,re,struct
from pathlib import Path
from statistics import median
from PIL import Image,ImageChops,ImageStat
SITES=("01-launch-gantry","02-near-asphalt","03-container-side","04-asphalt-transition","05-lower-dock")
POSE=("source_xz_m","ground_world","eye_world","target_world","physical_vertical_fov_deg","physical_focal_mm","manual_ev100")
ERROR=re.compile(r"SCRIPT ERROR:|SHADER ERROR:|Shader compilation failed|Parse Error:",re.I)
def req(c,label):
    if not c:raise ValueError(label)
def finite(v):
    if isinstance(v,list):return all(finite(x) for x in v)
    return type(v) in (float,int) and math.isfinite(v)
def validate(d,variant,commit):
    d=Path(d);m=json.loads((d/"industrial-yard-views.json").read_text())
    req(m["source_sha"]==commit and re.fullmatch(r"[a-f0-9]{40}",commit),"exact source")
    req(m["renderer"]=="forward_plus" and m["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",m["device"],re.I),"actual CPU Vulkan Forward+")
    req(all(m[k] is True for k in ("physical_units","software_review","same_ready_tire","taa","reference_art_shared")) and m["msaa"]==1,"actual renderer/camera/unchanged ready game")
    candidate=variant=="candidate";req(m["candidate"] is candidate,"candidate binding")
    req(m["shader"]=="res://shaders/industrial_course_ground"+("_detail" if candidate else "")+".gdshader","actual ground shader")
    a=m["asset_bindings"]
    if candidate:
        req(a["scale_m"]==3,"measured metre scale")
        for key,suffix in (("asphalt_color","albedo"),("asphalt_normal","normal"),("asphalt_arm","arm")):
            req(a[key]=={"path":f"res://assets/industrial/pilot_asphalt_02_{suffix}.jpg","width":1024,"height":1024},"actual calibrated PBR map")
    else:req(not a,"baseline maps")
    req(m["lighting"]["sun_lux"]==65000 and m["physics_signature"]["targets"]>=60,"original authored game")
    vk=(d/"vulkaninfo.txt").read_text();log=(d/"render.log").read_text()
    req("PHYSICAL_DEVICE_TYPE_CPU" in vk and re.search("llvmpipe|lavapipe",vk,re.I),"actual Vulkan CPU")
    req("INDUSTRIAL FORWARD REVIEW DEVICE " in log and "ACTUAL INDUSTRIAL YARD VIEW " in log and not ERROR.search(log) and not ERROR.search((d/"import.log").read_text()),"compiled actual renderer")
    req(tuple(r["name"] for r in m["shots"])==SITES,"five required views")
    for i,r in enumerate(m["shots"]):
        name=r["name"];png=(d/(name+".png")).read_bytes()
        req(png[:8]==b"\x89PNG\r\n\x1a\n" and png[12:16]==b"IHDR" and struct.unpack(">II",png[16:24])==(480,270),"actual PNG")
        req((r["width"],r["height"])==(480,270) and hashlib.sha256(png).hexdigest()==r["sha256"],"PNG hash")
        req(r["primitives"]>0 and r["draws"]>0 and all(finite(r[k]) for k in POSE),"actual render/pose")
        req(abs(r["manual_ev100"]-math.log2(8*8*320))<.001,"unchanged EV100")
        frames=14 if i==0 else 4
        req(r["frames"]==frames and len(re.findall(r"INDUSTRIAL FORWARD REVIEW FRAME "+name+r" \d+ draws=[1-9]\d* primitives=[1-9]\d*",log))==frames,"warmup proof")
    return m
def metrics(path):
    img=Image.open(path).convert("RGB");v=sorted(.2126*r+.7152*g+.0722*b for r,g,b in img.getdata())
    return {"median_luma":median(v),"p90_luma":v[len(v)*9//10],"dark_lt32_pct":100*sum(x<32 for x in v)/len(v),"white_gt245_pct":100*sum(x>245 for x in v)/len(v)}
def compare(base,cand,commit,output=None):
    a=validate(base,"baseline",commit);b=validate(cand,"candidate",commit)
    def common(args):return sorted(x for x in args if not x.startswith("--capture-dir=") and x!="--industrial-yard-pbr")
    req(common(a["args"])==common(b["args"]) and a["lighting"]==b["lighting"] and a["physics_signature"]==b["physics_signature"],"same physics, layout, light and common art")
    entries=[]
    for x,y in zip(a["shots"],b["shots"]):
        req(all(x[k]==y[k] for k in POSE),"matched pose "+x["name"])
        n=x["name"];p=Path(base)/(n+".png");q=Path(cand)/(n+".png")
        diff=sum(ImageStat.Stat(ImageChops.difference(Image.open(p).convert("RGB"),Image.open(q).convert("RGB"))).mean)/3
        entries.append({"site":n,"ev100":x["manual_ev100"],"source_xz_m":x["source_xz_m"],"baseline":metrics(p),"candidate":metrics(q),"mean_abs_rgb":diff})
    req(any(e["mean_abs_rgb"]>.1 for e in entries[1:4]),"asphalt view actually changed")
    report={"source_sha":commit,"shared_physics":a["physics_signature"],"shared_lighting":a["lighting"],"asset_bindings":b["asset_bindings"],"display_metrics":entries}
    if output:Path(output).write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2));print("Five actual matched software Forward+ views; not GPU performance or art acceptance.")
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--dir");p.add_argument("--variant",choices=("baseline","candidate"));p.add_argument("--baseline");p.add_argument("--candidate");p.add_argument("--commit",required=True);p.add_argument("--output")
    a=p.parse_args()
    if a.baseline and a.candidate:compare(a.baseline,a.candidate,a.commit,a.output)
    elif a.dir and a.variant:validate(a.dir,a.variant,a.commit);print("Validated five actual industrial frames:",a.variant)
    else:p.error("provide variant or matched pair directories")
