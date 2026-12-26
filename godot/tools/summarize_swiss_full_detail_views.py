#!/usr/bin/env python3
"""Pair real separately built Swiss pilot/full actual scene PNG evidence."""
import hashlib
import json
from pathlib import Path
import re
import sys
from PIL import Image,ImageChops,ImageDraw,ImageStat
SITES=["01-southwest-cliff","02-west-ridge","03-southern-steep-cut","04-northeast-crag","05-east-valley"]
EXPECTED=[12.8,17.56,16.65,12.88,-1.15]
def main(out):
    poses={}
    pat=r"^SWISS FULL SOURCE VIEW (.+)-(pilot|full) save=0 camera=(.*?) fov=(.*?) target=(.*?) actual_2m=(true|false) measured_source_delta_m=(.*?) detail="
    for state in ("pilot","full"):
        for site,mode,camera,fov,target,active,delta in re.findall(pat,(out/f"logs/native-{state}.log").read_text(),re.M):
            assert mode==state and (site,state) not in poses and active==("true" if state=="full" else "false")
            poses[(site,state)]=(camera,fov,target,float(delta))
    assert len(poses)==10
    width,height=640,360
    board=Image.new("RGB",(2*width,(height+28)*5+60),(24,29,34));draw=ImageDraw.Draw(board)
    draw.text((10,12),"Tire Chaos | Actual pilot versus full 2m native source",fill="white")
    draw.text((10,30),"Software Compatibility, exact camera/FOV/target, separately built stages",fill="#ccd4db")
    rows=[]
    for i,site in enumerate(SITES):
        p0=poses[site,"pilot"];p1=poses[site,"full"]
        assert p0[:3]==p1[:3] and abs(p0[3])<.01 and abs(p1[3]-EXPECTED[i])<.01
        paths=[out/"frames"/f"{site}-{state}.png" for state in ("pilot","full")]
        frames=[Image.open(path).convert("RGB") for path in paths]
        assert frames[0].size==frames[1].size and frames[0].width>=1280 and frames[0].height>=720
        mean=sum(ImageStat.Stat(ImageChops.difference(*frames)).mean)/3
        row={"site":site,"camera":p0[0],"fov_degrees":float(p0[1]),"target":p0[2],"actual_source_delta_m":p1[3],
             "dimensions":list(frames[0].size),"mean_abs_rgb_change":mean,
             "frames":[{"file":p.name,"sha256":hashlib.sha256(p.read_bytes()).hexdigest()} for p in paths]}
        rows.append(row)
        top=60+i*(height+28)
        for column,state in enumerate(("pilot","full")):
            draw.text((column*width+10,top+6),f"{site} {state} | delta {0 if column==0 else p1[3]:.2f}m",fill="white")
            frame=frames[column].copy();frame.thumbnail((width,height),Image.Resampling.LANCZOS)
            board.paste(frame,(column*width+(width-frame.width)//2,top+28))
    assert any(row["mean_abs_rgb_change"]>.05 for row in rows)
    manifest={"context":(out/"logs/source-context.log").read_text(),"renderer":(out/"logs/glxinfo.log").read_text(),
              "pairs":rows,"limitations":"Actual native software Compatibility; not actual browser or Forward+ GPU, no fps or subjective realism acceptance. Camera and target fixed from base DEM; real source-detailed meshes activated in independent stages."}
    (out/"frame-manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    board.save(out/"matched-review-board.jpg",quality=94,subsampling=0)
if __name__=="__main__":main(Path(sys.argv[1]))
