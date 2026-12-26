"""Independent actual Irish source sward comparison; no screenshot fabrication."""
import json,pathlib,sys,hashlib
from PIL import Image,ImageDraw,ImageStat,ImageChops
root=pathlib.Path(sys.argv[1])
a,b=[json.loads((root/m/"manifest.json").read_text()) for m in ("baseline","candidate")]
assert a["mode"]=="baseline" and b["mode"]=="candidate"
for k in ("source_sha","renderer","adapter","display","terrain_sha256","targets_sha256","target_count","hazard_count","geo_count","geo_sha256","environment","suns","plant_shaders"):
    assert a[k]==b[k],(k,a[k],b[k])
assert a["renderer"]=="forward_plus" and a["display"]!="headless"
assert any(t in a["adapter"].lower() for t in ("llvmpipe","lavapipe","software")),a["adapter"]
assert a["source_sha"] and a["target_count"]==105 and a["hazard_count"]==3 and a["geo_count"]>0
assert a["environment"][-1] is True and a["ground_shader"].endswith("_source_relief.gdshader") and b["ground_shader"].endswith("_source_sward_unified.gdshader")
assert a["source_sward_active"] is True and b["source_sward_active"] is True
assert a["card_active"] is True and b["card_active"] is True
assert a["unified_active"] is False and b["unified_active"] is True
assert len(a["views"])==len(b["views"])==4
board=Image.new("RGB",(1280,4*386+74),(20,25,32));draw=ImageDraw.Draw(board)
draw.text((18,10),"IRISH UNIFIED PASTURE | real matched regional stage | native Forward+ software (not hardware GPU)",fill="white")
draw.text((18,28),f"source {a['source_sha'][:12]} | {a['target_count']} identical targets | {a['adapter']}",fill="white")
draw.text((18,50),"DENSE PHOTO CARD SWARD BASELINE",fill="white");draw.text((658,50),"SOURCE-CALIBRATED LEAF + GROUND",fill="white")
ev=[]
for i,(av,bv) in enumerate(zip(a["views"],b["views"])):
    identical={k:v for k,v in av.items() if k not in ("sward","draw_calls","primitives")}
    assert identical=={k:v for k,v in bv.items() if k not in ("sward","draw_calls","primitives")},(i,av,bv)
    assert av["plant_count"]>0 and av["pixels"]==[1280,720]
    old=av["sward"];d=bv["sward"]
    assert old["card_active"] is True and d["card_active"] is True
    assert old["unified_active"] is False and d["unified_active"] is True
    assert old["root_sha256"]==d["root_sha256"] and old["instances"]==d["instances"] and old["core_instances"]==d["core_instances"] and old["supplement_instances"]==d["supplement_instances"],(i,old,d)
    assert old["readback_count"]==old["instances"] and old["shadow_stable"] is True and old["root_error"]<.004
    assert d["instances"]==d["readback_count"] and 7000<d["instances"]<=62000
    assert d["core_instances"]>5000 and d["supplement_instances"]>2000
    assert d["batches"]<=300 and d["triangles"]<=1500000 and d["triangles"]==d["core_instances"]*6+d["supplement_instances"]*16
    assert d["triangles"]==old["triangles"] and d["pose_sha256"]==old["pose_sha256"]
    assert .89<=d["gain_min"]<=d["gain_mean"]<=d["gain_max"]<=2.51 and d["gain_max"]>d["gain_min"]+.01
    assert d["root_samples"]>100 and d["root_error"]<.004 and d["shadow_stable"] is True
    assert av["draw_calls"]>0 and bv["draw_calls"]>0 and av["primitives"]>0 and bv["primitives"]>0
    label=av["label"];y=74+i*386
    draw.text((12,y),f"{label} | {d['instances']:,} identical roots | {d['triangles']:,} source tris | gain {d['gain_mean']:.2f}",fill="white")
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
    ev.append({"label":label,"old_plant_poses":av["plant_count"],"original_sward":old,"unified_sward":d,"baseline_draws":av["draw_calls"],"candidate_draws":bv["draw_calls"],"baseline_primitives":av["primitives"],"candidate_primitives":bv["primitives"],"raw_png_sha256":hashes,"mean_rgb_diff_0_255":mean})
board.save(root/"matched-review-board.jpg",quality=92)
(root/"match-validation.json").write_text(json.dumps({"passed":True,"terrain_sha256":a["terrain_sha256"],"targets_sha256":a["targets_sha256"],"geo_sha256":a["geo_sha256"],"views":ev,"renderer":a["renderer"],"adapter":a["adapter"],"source_sha":a["source_sha"]},indent=2))
print("IRISH SOURCE UNIFIED MATCHED REAL STAGE 4/4",json.dumps(ev))
