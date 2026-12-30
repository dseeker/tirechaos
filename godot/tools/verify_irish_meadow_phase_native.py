#!/usr/bin/env python3
"""Verify genuine full native material arms and produce untouched raw contact board."""
import hashlib,json,pathlib,sys
from PIL import Image,ImageChops,ImageStat,ImageDraw
R=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; scene=sys.argv[3]
arms=("stock","tevy","phase","negative"); result={"source":rev,"scene":scene,"editorial_accepted":False,"technical_pass":False,"fields":[]}
all_rows={}
for arm in arms:
    q=json.loads((R/arm/"native-summary.json").read_text())
    assert q["revision"]==rev and q["scene"]==scene and q["arm"]==arm and q["failures"]==0 and q["checks"]>=20 and not q["editorial_accepted"],q
    assert len(q["rows"])==4
    for i,r in enumerate(q["rows"]):
        assert r["field"]==i and r["file"]==f"field-{i}.png"
        assert r["pixel_size"]==[1280,720] and r["renderer"]=="forward_plus" and r["driver"]=="vulkan"
        assert any(t in r["adapter"].lower() for t in ("llvmpipe","lavapipe"))
        assert r["native_scale"]==1 and r["draw_calls"]>0 and r["primitives"]>0 and r["unchanged_ready"]
        assert r["actual_orm"]==(arm!="stock") and r["actual_phase"]==(arm=="phase")
        assert r["class_weights"][0]>=.6 and r["physical"]["frozen"] and r["physical"]["state"]=="READY" and r["physical"]["score"]==0
        p=R/arm/r["file"]; assert hashlib.sha256(p.read_bytes()).hexdigest()==r["png_sha256"]
        with Image.open(p) as im: assert im.format=="PNG" and im.size==(1280,720); im.verify()
        with Image.open(p) as im: 
            im.load()
            assert max(ImageStat.Stat(im.convert("RGB")).stddev)>10
    all_rows[arm]=q["rows"]
board=Image.new("RGB",(4*640,4*386),(22,22,22));draw=ImageDraw.Draw(board)
for i in range(4):
    a=all_rows["stock"][i]
    keys=("source_xz","source_height","class_weights","source_weights_sha256","actual_shader","camera_pose","camera_eye","fov","clearance_m","tile","native_scale","msaa","taa","renderer","driver","adapter","physical")
    for arm in arms[1:]:
        b=all_rows[arm][i]
        assert all(a[k]==b[k] for k in keys),[(k,a[k],b[k]) for k in keys if a[k]!=b[k]]
        assert all(a["texture_paths"][k]==b["texture_paths"][k] for k in a["texture_paths"] if not k.endswith("0"))
    for arm in arms[2:]: assert all_rows[arm][i]["texture_paths"]==all_rows["tevy"][i]["texture_paths"]
    images=[]
    for j,arm in enumerate(arms):
        im=Image.open(R/arm/f"field-{i}.png").convert("RGB");images.append(im)
        thumb=im.resize((640,360),Image.Resampling.LANCZOS)
        board.paste(thumb,(j*640,i*386+26))
        draw.text((j*640+8,i*386+6),f"{scene} field {i+1} {arm}",fill="white")
    def rms(x,y): return max(ImageStat.Stat(ImageChops.difference(x,y)).rms)
    stock,tevy,phase,negative=images
    changed_source=rms(stock,tevy);changed_phase=rms(tevy,phase);negative_delta=rms(tevy,negative)
    result["fields"].append({"field":i,"site":a["source_xz"],"source_rms":changed_source,"phase_rms":changed_phase,"negative_rms":negative_delta})
    assert changed_source>.2 and changed_phase>.1 and negative_delta<=2.0 and changed_phase>negative_delta, result["fields"][-1]
board.save(R/"native-contact-board.png")
result["technical_pass"]=True
(R/"independent-verification.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
