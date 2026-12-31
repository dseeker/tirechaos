#!/usr/bin/env python3
"""Independent actual scene and native source raster comparator; no art approval."""
import json,sys,pathlib,math
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; failures=[]
def gate(ok,label):
    if not ok: failures.append(label)
    print(("PASS " if ok else "FAIL ")+label)
def read(group,arm):
    path=root/group/arm/"receipt.json"
    if not path.exists():
        failures.append(str(path)+" missing");return None
    d=json.loads(path.read_text())
    gate(d["source"]==rev and d["arm"]==arm and d["failures"]==0 and d["checks"]>5,f"{group}/{arm} actual exact source runtime green")
    return d
def geom(a,b):
    # Same exact source stage, fresh READY before any launch or inspection.
    # Wildlife can move during real engine initialization, so compare actual
    # stable target ID set and full static geometry; compare positions too.
    return a["geometry"]==b["geometry"] and a["targets"]==b["targets"] and a["apron_sha256"]==b["apron_sha256"] and a["sun_basis"]==b["sun_basis"]
def roi(im):
    x0,y0,x1,y1=64,370,1216,680
    # Crop excludes most top HUD/sky; READY has bottom HUD at edges;
    # interior frame is an objective color metric, not semantic segmentation.
    pixels=list(im.convert("RGB").crop((x0,y0,x1,y1)).getdata())
    spread=sorted(g-r for r,g,b in pixels)
    return dict(median_green_minus_red=spread[len(spread)//2],green_fraction=sum(g>r+4 and g>b+4 for r,g,b in pixels)/len(pixels))
report={"source":rev,"native_art_accepted":False,"groups":{}}
for group in ("headless","native"):
    d={a:read(group,a) for a in ("stock","positive","negative")}
    if not all(d.values()):continue
    s,p,n=d["stock"],d["positive"],d["negative"]
    gate(geom(s,p) and geom(s,n),group+" actual terrain/physical samples, targets, original apron and source sun direction identical")
    gate(s["atlas_sha256"]==n["atlas_sha256"]=="absent" and p["atlas_sha256"]!="absent",group+" true stock/negative and actual opt-in atlas")
    gate(s["source_resource"]==n["source_resource"] and p["source_resource"]!=s["source_resource"],group+" actual resource identity")
    gate(s["fog_density"]==n["fog_density"] and p["fog_density"]<s["fog_density"],group+" actual independent visual daylight values")
    m=p["fields"]
    gate(len(m)==2 and m[0]["size"]==[181,121] and m[1]["size"]==[111,141] and all(x["invalid"]==0 and x["bad_grass"]==0 and x["dirt_mean_earth"]>.01 for x in m),group+" entire actual coherent field and source ground classification")
    report["groups"][group]={"fields":m,"apron":p["apron_sha256"],"atlas":p["atlas_sha256"],"renderer":p["renderer"],"device":p["device"]}
    if group=="native":
        gate(all(x["native"] and x["renderer"]=="forward_plus" and "llvmpipe" in x["device"].lower() for x in d.values()),"actual CPU Vulkan Forward+ renderer")
        gate(s["views"]==p["views"]==n["views"] and len(s["views"])==4,"actual matched native camera and resolution")
        comparisons=[]
        for view in s["views"]:
            name=view["file"]
            ims={a:Image.open(root/group/a/name).convert("RGB") for a in d}
            gate(all(im.size==(1280,720) for im in ims.values()),"real native 1280×720 "+name)
            dx=ImageChops.difference(ims["stock"],ims["negative"])
            gate(dx.getbbox() is None,"exact stock/negative native pixels "+name)
            ms,mp=roi(ims["stock"]),roi(ims["positive"])
            comparisons.append({"file":name,"stock":ms,"positive":mp,"green_delta":mp["median_green_minus_red"]-ms["median_green_minus_red"],"fraction_delta":mp["green_fraction"]-ms["green_fraction"]})
        report["groups"][group]["comparisons"]=comparisons
        # Art review remains manual; this narrow metric checks the intended
        # source-color improvement is actually visible in real rendered views.
        gate(sum(x["green_delta"]>=3 and x["fraction_delta"]>=.05 for x in comparisons)>=3,"visible intended green grass improvement at 3/4 matched actual poses")
report["strict_pass"]=not failures;report["errors"]=failures
(root/"independent-review.json").write_text(json.dumps(report,indent=2))
print(json.dumps(report,indent=2));sys.exit(1 if failures else 0)
