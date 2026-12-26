"""Actual paired full-stage views. Fail closed on identity or renderer mismatch."""
import pathlib,json,sys,hashlib
from PIL import Image,ImageDraw,ImageStat,ImageChops
root=pathlib.Path(sys.argv[1])
a,b=[json.loads((root/m/"manifest.json").read_text()) for m in ("baseline","candidate")]
assert a["mode"]=="baseline" and b["mode"]=="candidate"
for k in ("source_sha","renderer","adapter","display","terrain_sha256","targets_sha256","target_count","hazard_count","geo_count","geo_sha256","environment","suns"):
    assert a[k]==b[k],(k,a[k],b[k])
assert a["renderer"]=="forward_plus" and a["display"]!="headless"
assert any(t in a["adapter"].lower() for t in ("llvmpipe","lavapipe","software")),a["adapter"]
assert a["source_sha"] and a["target_count"]>=51 and a["geo_count"]>0
assert a["environment"][-1] is True,"expected native physical light units"
assert not a["ground_shader"].endswith("_source_relief.gdshader") and b["ground_shader"].endswith("_source_relief.gdshader")
assert a["plant_shaders"] and b["plant_shaders"] and not any(p.endswith("_source_relief.gdshader") for p in a["plant_shaders"]) and all(p.endswith("_source_relief.gdshader") for p in b["plant_shaders"])
assert len(a["views"])==len(b["views"])==4
board=Image.new("RGB",(1280,4*386+74),(20,25,32))
draw=ImageDraw.Draw(board)
draw.text((18,10),"IRISH PASTURE | actual matched regional stage | native Forward+ software (not hardware GPU)",fill="white")
draw.text((18,28),f"source {a['source_sha'][:12]} | {a['target_count']} identical targets | {a['adapter']}",fill="white")
draw.text((18,50),"BASELINE",fill="white");draw.text((658,50),"SOURCE RELIEF + BOTANICAL SHADING",fill="white")
evidence=[]
for i,(av,bv) in enumerate(zip(a["views"],b["views"])):
    assert av==bv,(i,av,bv)
    assert av["plant_count"]>0 and av["pixels"]==[1280,720]
    label=av["label"];y=74+i*386
    draw.text((12,y),f"{label} | {av['plant_count']} identical plant poses",fill="white")
    ims=[]; hashes=[]
    for x,mode in ((0,"baseline"),(640,"candidate")):
        path=root/mode/(label+".png")
        with Image.open(path) as check:check.verify()
        with Image.open(path) as im:
            assert im.size==(1280,720)
            rgb=im.convert("RGB")
            assert max(ImageStat.Stat(rgb).stddev)>4.,f"blank/dark uniform capture: {path}"
            board.paste(rgb.resize((640,360)),(x,y+20));ims.append(rgb)
        hashes.append(hashlib.sha256(path.read_bytes()).hexdigest())
    diff=ImageChops.difference(*ims)
    mean=sum(ImageStat.Stat(diff).mean)/3.
    assert hashes[0]!=hashes[1] and mean>.05,(label,mean)
    evidence.append({"label":label,"actual_poses":av["plant_count"],"raw_png_sha256":hashes,"mean_rgb_diff_0_255":mean})
board.save(root/"matched-review-board.jpg",quality=92)
(root/"match-validation.json").write_text(json.dumps({"passed":True,"terrain_sha256":a["terrain_sha256"],"targets_sha256":a["targets_sha256"],"geo_sha256":a["geo_sha256"],"views":evidence,"renderer":a["renderer"],"adapter":a["adapter"],"source_sha":a["source_sha"]},indent=2))
print("IRISH SOURCE RELIEF MATCHED REAL STAGE 4/4",json.dumps(evidence))
