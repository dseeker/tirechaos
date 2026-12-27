#!/usr/bin/env python3
"""Actual mode optics pairs, no generated or simulated gameplay art."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageChops, ImageStat, ImageDraw

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--review",type=Path,required=True)
    p.add_argument("--commit",required=True)
    p.add_argument("--scenes",nargs="+",required=True)
    a=p.parse_args()
    pairs=[]
    for scene in a.scenes:
        d=a.review/scene
        j=json.loads((d/"mode-review.json").read_text())
        assert j["mode"]==scene and j["source_sha"]==a.commit and j["failures"]==0 and j["actual_player_launch"] and j["actual_motion_m"]>.7,j
        before=d/"optics-off.png";after=d/"optics-on.png"
        assert sha(before)==j["before_sha256"] and sha(after)==j["after_sha256"]
        im=Image.open(before).convert("RGB");candidate=Image.open(after).convert("RGB")
        assert im.size==candidate.size==(j["width"],j["height"])
        mean=sum(ImageStat.Stat(ImageChops.difference(im,candidate)).mean)/3
        assert .01<mean<60,(scene,mean)
        assert j["optics"]["visible"] and abs(j["optics"]["distortion"])<.026 and 0<j["optics"]["fringe"]<.004
        if scene in ("tire_bowling","tire_curling"):assert j["optics"]["flare"]==j["optics"]["dirt"]==0
        pairs.append((scene,im,candidate,j,mean))
    w=max(x[1].width for x in pairs); h=max(x[1].height for x in pairs)
    gap=42
    board=Image.new("RGB",(w*2,38+len(pairs)*(h+gap)),(18,24,30));draw=ImageDraw.Draw(board)
    draw.text((8,10),"Actual native game / L off",fill="white")
    draw.text((w+8,10),"Same frozen live pose / optics on",fill="white")
    metrics=[]
    for i,(scene,im,candidate,j,mean) in enumerate(pairs):
        y=38+i*(h+gap)
        draw.text((8,y+5),f'{scene} | actual motion {j["actual_motion_m"]:.2f}m | before/after real camera, same body and score',fill="white")
        draw.text((8,y+22),f'Native software renderer / warp {j["optics"]["distortion"]:+.5f} / edge dispersion {j["optics"]["fringe"]:.5f} / pixel difference {mean:.2f}',fill=(170,190,204))
        board.paste(im,(0,y+gap));board.paste(candidate,(w,y+gap))
        metrics.append({"mode":scene,"mean_rgb_diff":mean,"witness":j})
    board.save(a.review/"actual-mode-optics-pairs.jpg",quality=94)
    (a.review/"matched-modes.json").write_text(json.dumps(metrics,indent=2)+"\n")
    print("Actual mode optics pairs verified:",len(pairs))
if __name__=="__main__":main()
