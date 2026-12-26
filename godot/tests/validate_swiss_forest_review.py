"""Fail closed unless both independent native software captures match."""
import hashlib
import json
import pathlib
import sys
from PIL import Image, ImageDraw, ImageStat

root=pathlib.Path(sys.argv[1])
a,b=[json.loads((root/m/"manifest.json").read_text()) for m in ("baseline","candidate")]
assert a["mode"]=="baseline" and b["mode"]=="candidate"
assert a["source_forest_lookdev"] is False and b["source_forest_lookdev"] is True
for k in ("source_sha","engine","renderer","adapter","display","physical_units","site_count","base_count","fill_count","site_sha256"):
    assert a[k]==b[k], (k,a[k],b[k])
assert a["source_sha"] and a["renderer"]=="gl_compatibility"
assert "llvmpipe" in a["adapter"].lower() or "softpipe" in a["adapter"].lower(), a["adapter"]
assert a["display"]!="headless" and a["physical_units"] is False
assert a["site_count"]==a["base_count"]+a["fill_count"] and a["site_count"]>1000
assert len(a["views"])==len(b["views"])==5
expected=["near","mid","far","far","mid"]
files={}
board=Image.new("RGB",(1280,5*386+74),(20,25,32))
draw=ImageDraw.Draw(board)
draw.text((18,10),"SWISS FOREST | fixed real game scenes | native GL software (not browser / Forward+ GPU)",fill="white")
draw.text((18,28),f"source {a['source_sha'][:12]} | {a['site_count']} identical sites | {a['adapter']}",fill="white")
draw.text((18,50),"BASELINE",fill="white")
draw.text((658,50),"SOURCE FOREST LOOKDEV",fill="white")
for i,(av,bv) in enumerate(zip(a["views"],b["views"])):
    assert av==bv,(i,av,bv)
    assert av["tier"]==expected[i]
    if i==0:assert av["active_target_collision"] is True
    assert av["collision_count"]>0
    assert av["pixels"]==[1280,720]
    label=av["label"]
    y=74+i*386
    draw.text((12,y),f"{label} | {av['site']['id']} | {av['tier']}",fill="white")
    for x,mode in ((0,"baseline"),(640,"candidate")):
        path=root/mode/(label+".png")
        with Image.open(path) as check:check.verify()
        with Image.open(path) as im:
            assert im.size==(1280,720)
            rgb=im.convert("RGB")
            assert max(ImageStat.Stat(rgb).stddev)>4.,f"blank/dark uniform capture: {path}"
            board.paste(rgb.resize((640,360)),(x,y+20))
        files[f"{mode}/{label}.png"]=hashlib.sha256(path.read_bytes()).hexdigest()
    assert files[f"baseline/{label}.png"]!=files[f"candidate/{label}.png"],f"identical pixel file: {label}"
board.save(root/"matched-review-board.jpg",quality=92)
(root/"match-validation.json").write_text(json.dumps({"passed":True,"site_sha256":a["site_sha256"],"identical_sites":a["site_count"],"views":5,"files_sha256":files,"renderer":a["renderer"],"adapter":a["adapter"],"source_sha":a["source_sha"]},indent=2))
print("SWISS FOREST MATCHED REAL SCENE 5/5, identical geometry and collision identity",a["site_count"])
