"""Actual independent mapped habitat comparison; source data map is not a game screenshot."""
import hashlib
import json
import pathlib
import sys
import zlib
from PIL import Image,ImageDraw,ImageStat,ImageChops
root=pathlib.Path(sys.argv[1])
a,b=[json.loads((root/m/"manifest.json").read_text()) for m in ("baseline","candidate")]
assert a["mode"]=="baseline" and b["mode"]=="candidate"
for k in ("source_sha","renderer","adapter","display","terrain_sha256","targets_sha256","target_count","hazard_count","geo_count","geo_sha256","environment","suns","woodline_plan_count","woodline_plan_sha256","source_class_sha256"):
    assert a[k]==b[k],(k,a[k],b[k])
assert a["renderer"]=="forward_plus" and a["display"]!="headless"
assert any(t in a["adapter"].lower() for t in ("llvmpipe","lavapipe","software")),a["adapter"]
assert a["source_sha"] and a["target_count"]>=51 and a["geo_count"]>0
assert a["environment"][-1] is True and a["woodline_active"] is False and b["woodline_active"] is True
assert len(a["views"])==len(b["views"])==4
pa,pb=[json.loads((root/m/"woodline-plan.json").read_text()) for m in ("baseline","candidate")]
assert pa==pb and pa["plan_sha256"]==a["woodline_plan_sha256"]
assert len(pa["representative_visual_roots"])==a["woodline_plan_count"]
board=Image.new("RGB",(1280,4*386+74),(20,25,32));draw=ImageDraw.Draw(board)
draw.text((18,10),"IRISH MAPPED WOODLINES | real Wicklow stage | native Forward+ software (not hardware GPU)",fill="white")
draw.text((18,28),f"source {a['source_sha'][:12]} | {a['target_count']} identical gameplay targets | {a['adapter']}",fill="white")
draw.text((18,50),"EXISTING MAPPED HABITAT",fill="white");draw.text((658,50),"ACTUAL CLASS-ANCHORED VISUAL WOODLINES",fill="white")
ev=[]
for i,(av,bv) in enumerate(zip(a["views"],b["views"])):
    identical={k:v for k,v in av.items() if k not in ("woodline","draw_calls","primitives")}
    assert identical=={k:v for k,v in bv.items() if k not in ("woodline","draw_calls","primitives")},(i,av,bv)
    assert av["pixels"]==[1280,720]
    assert av["woodline"]["count"]==0
    d=bv["woodline"]
    assert d["count"]==d["readback_count"]==a["woodline_plan_count"]
    assert d["count"]>=80 and d["count"]<=400 and d["live_triangles"]==d["readback_triangles"]<=1800000 and d["near_count"]<=24
    assert d["root_error"]<.006 and d["shadow_stable"] is True and d["collision_shapes"]==0
    assert d["plan_sha256"]==a["woodline_plan_sha256"]
    assert av["draw_calls"]>0 and bv["draw_calls"]>0 and av["primitives"]>0 and bv["primitives"]>0
    label=av["label"];y=74+i*386
    draw.text((12,y),f"{label} | {av['site_id']} | {d['count']} actual mapped-class visual roots",fill="white")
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
    ev.append({"label":label,"source_site":av["site_id"],"added_woodline":d,"existing_plant_poses":av["plant_count"],"baseline_draws":av["draw_calls"],"candidate_draws":bv["draw_calls"],"baseline_primitives":av["primitives"],"candidate_primitives":bv["primitives"],"raw_png_sha256":hashes,"mean_rgb_diff_0_255":mean})
assert any(x["added_woodline"]["near_count"]>0 for x in ev)
board.save(root/"matched-review-board.jpg",quality=92)
(root/"match-validation.json").write_text(json.dumps({"passed":True,"terrain_sha256":a["terrain_sha256"],"targets_sha256":a["targets_sha256"],"geo_sha256":a["geo_sha256"],"woodline_plan_sha256":a["woodline_plan_sha256"],"views":ev,"renderer":a["renderer"],"adapter":a["adapter"],"source_sha":a["source_sha"]},indent=2))
# Exact map raster, not aerial imagery or a game render, shown for plan provenance.
raw=zlib.decompress(pathlib.Path("godot/assets/elevation/irish_mapped/classes.bin").read_bytes())
assert hashlib.sha256(raw).hexdigest()==a["source_class_sha256"] and len(raw)==1500*1500
raster=Image.frombytes("P",(1500,1500),raw)
pal=[(120,120,110)]*256
colors={1:(137,157,92),2:(155,168,105),3:(94,145,116),4:(167,173,114),5:(53,93,42),6:(74,108,49),7:(34,75,38),8:(43,101,48),9:(21,65,41),10:(54,84,38),11:(80,117,64),12:(171,153,140),13:(174,158,133),14:(170,164,151),15:(75,128,168),16:(61,114,169),17:(91,117,80),18:(122,118,72),19:(80,121,68),20:(169,151,87),21:(146,129,111),22:(127,130,130),23:(106,109,66)}
for k,c in colors.items():pal[k]=c
raster.putpalette([x for rgb in pal for x in rgb])
sheet=Image.new("RGB",(1100,1000),(23,29,34));d=ImageDraw.Draw(sheet)
d.text((20,15),"WICKLOW | actual 2018 National Land Cover raster (2m) + representative visual tree roots",fill="white")
d.text((20,35),"Source 3km x 3km ITM envelope, no legal property boundaries or survey of individual trees.",fill="white")
sheet.paste(raster.convert("RGB").resize((900,900),Image.Resampling.NEAREST),(20,70))
def pixel(p):
    return 20+(p[0]+2702)*.3,70+(p[1]+330)*.3
for t in pa["existing_physical_tree_roots"]:
    x,y=pixel(t["world"]);d.ellipse((x-1.6,y-1.6,x+1.6,y+1.6),fill=(160,210,255))
for q in pa["representative_visual_roots"]:
    x,y=pixel(q["world"]);clr=(255,217,58) if q["class_id"]==7 else (255,139,71);d.ellipse((x-2,y-2,x+2,y+2),fill=clr)
d.text((935,75),"LEGEND",fill="white")
for j,(color,label) in enumerate([((160,210,255),"Existing physical tree roots"),((255,217,58),"Visual class 7 treelines"),((255,139,71),"Visual class 8/10 edge roots"),((137,157,92),"Source grassland"),((53,93,42),"Source hedgerows"),((43,101,48),"Source woodland")]):
    y=103+j*28;d.rectangle((935,y,946,y+11),fill=color);d.text((950,y),label,fill="white")
d.text((935,310),f"Visual roots: {len(pa['representative_visual_roots'])}",fill="white")
d.text((935,328),f"Physical trees: {len(pa['existing_physical_tree_roots'])}",fill="white")
d.text((20,980),"Data: Tailte Eireann and EPA National Land Cover 2018, CC BY 4.0; representative visual roots are not measured individual trees.",fill="white")
sheet.save(root/"verified-source-landcover-plan.png")
print("IRISH WOODLINE MATCHED REAL STAGE 4/4",json.dumps(ev))
