#!/usr/bin/env python3
"""Independent actual source/matched native distance-habitat review."""
import json,sys,pathlib
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; failures=[]; summary={}
def check(ok,label):
    if not ok:failures.append(label)
    print(("PASS " if ok else "FAIL ")+label)
def color_metric(im):
    # Fixed matched ground region below the horizon at the two real far
    # inspection positions. It is not semantic segmentation/photoreal proof.
    data=list(im.crop((96,300,1184,550)).getdata())
    diffs=sorted(g-r for r,g,b in data)
    return dict(mean_green_red=sum(diffs)/len(diffs),p10_green_red=diffs[len(diffs)//10],low_green_fraction=sum(x<5 for x in diffs)/len(diffs))
for mode in ("headless","native"):
    rows={}
    for arm in ("stock","positive","negative"):
        p=root/mode/arm/"receipt.json"
        if not p.exists():failures.append(str(p)+" missing");continue
        row=json.loads(p.read_text());rows[arm]=row
        check(row["source"]==rev and row["arm"]==arm and row["failures"]==0 and row["checks"]==(15 if arm=="positive" else 7)+(5 if mode=="native" else 0),f"{mode}/{arm} actual exact runtime pass")
    if len(rows)!=3:continue
    s,p,n=(rows[x] for x in ("stock","positive","negative"))
    check(s["original_weight_blocks"]==p["original_weight_blocks"]==n["original_weight_blocks"],mode+" actual original apron/whole/near RGBA blocks byte exact")
    check(s["geometry"]==p["geometry"]==n["geometry"] and s["targets"]==p["targets"]==n["targets"] and s["collision"]==p["collision"]==n["collision"],mode+" actual physical height/surface/collision SHA and target parity")
    check(s["atlas_size"]==n["atlas_size"]==[183,399] and p["atlas_size"]==[183,665],mode+" actual same-sampler auxiliary layout")
    check([x["count"] for x in p["wet"]]==[117,310,469,4299] and all(x["fully_protected"]==x["count"] and x["minimum"]>=.9999 for x in p["wet"]),mode+" all5,195 actual wet interpolants fully protected")
    pol=p["policy"];check(pol["bad"]==p["shared_bad"]==0 and pol["dry_posts"]>1000 and pol["dry_earth_after"]/pol["dry_earth_before"]<.4,mode+" actual normalized near/wet preservation and far source attenuation")
    summary[mode]={"policy":pol,"wet":p["wet"],"original_blocks":p["original_weight_blocks"]}
    if mode=="native":
        check(all(x["native"] and x["renderer"]=="forward_plus" and "llvmpipe" in x["device"].lower() for x in rows.values()),"actual CPU Vulkan Forward+ renderer")
        check(s["views"]==p["views"]==n["views"] and len(s["views"])==4,"actual matched native camera and resolution")
        comparisons=[]
        for view in s["views"]:
            name=view["file"];ims={a:Image.open(root/mode/a/name).convert("RGB") for a in rows}
            check(all(im.size==(1280,720) for im in ims.values()),"native actual full-res "+name)
            check(ImageChops.difference(ims["stock"],ims["negative"]).getbbox() is None,"exact stock/negative pixels "+name)
            if name=="close.png":
                # Only lower-middle foreground in the fixed down-looking
                # close frame; the upper distant background is not a near gate.
                roi=(240,390,1040,680)
                diff=ImageChops.difference(ims["stock"].crop(roi),ims["positive"].crop(roi))
                mean=sum(ImageStat.Stat(diff).mean)/3.
                different=sum(max(x)>4 for x in diff.getdata())/(diff.width*diff.height)
                check(mean<=1.0 and different<=.02,"actual close source ground raster retained within small sampling rounding")
                comparisons.append({"file":name,"mean_abs_rgb":mean,"pixels_over4":different})
            if name.startswith("far"):
                a,b=color_metric(ims["stock"]),color_metric(ims["positive"])
                comparisons.append({"file":name,"stock":a,"positive":b,"mean_green_delta":b["mean_green_red"]-a["mean_green_red"],"low_green_reduction":a["low_green_fraction"]-b["low_green_fraction"]})
        far=[x for x in comparisons if x["file"].startswith("far")]
        check(len(far)==2 and all(x["mean_green_delta"]>=1. for x in far) and any(x["low_green_reduction"]>=.02 for x in far),"actual far exposed-earth contrast visibly reduced")
        summary[mode]["comparisons"]=comparisons
result={"source":rev,"strict_pass":not failures,"errors":failures,"groups":summary,"native_art_accepted":False,"physical_gpu_or_web_export_qualified":False}
(root/"independent-review.json").write_text(json.dumps(result,indent=2))
print(json.dumps(result,indent=2));sys.exit(1 if failures else 0)
