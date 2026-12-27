#!/usr/bin/env python3
"""Actual same-pose sky-source render comparison, not gameplay."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw
import numpy as np

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def positive(a,b):
    d=np.asarray(b).astype(np.int16)-np.asarray(a).astype(np.int16)
    return dict(mean_abs=float(np.abs(d).mean()),mean_positive=float(np.maximum(d,0).mean()),mean_negative=float(np.maximum(-d,0).mean()),positive_pixels=int(np.count_nonzero(d.max(axis=2)>1)))

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--review",type=Path,required=True)
    p.add_argument("--commit",required=True)
    a=p.parse_args();d=a.review
    r=json.loads((d/"source-light-diagnostic.json").read_text())
    assert r["source_sha"]==a.commit and r["unchanged_pose_and_score"] and r["diagnostic_not_gameplay"],r
    files=list(r["files"])
    ims=[]
    for f in files:
        path=d/(f+".png");assert sha(path)==r["files"][f]
        ims.append(Image.open(path).convert("RGB"))
    assert all(im.size==ims[0].size for im in ims)
    # Godot render may have tiny temporal jitter; bracket the identical
    # no-dirt arm. Actual additive signal has many positive pixels.
    ghosts=positive(ims[1],ims[2])
    dirt=positive(ims[2],ims[3])
    noise=positive(ims[2],ims[4])
    result={"actual_ghosts":ghosts,"actual_dirt":dirt,"identical_arm_temporal_noise":noise,"source_luma_patch":r["display_source_patch_max_luma"],"projected_source_px":r["projected_source_px"],"optics":r["optics"]}
    print(json.dumps(result,indent=2))
    (d/"orthogonal-optics-metrics.json").write_text(json.dumps(result,indent=2)+"\n")
    # Ghost contribution must measurably exceed repeat-render noise; dirt
    # is intentionally faint but must affect at least some actual pixels.
    assert ghosts["mean_positive"]>max(.025,noise["mean_positive"]*1.5) and ghosts["positive_pixels"]>100, result
    assert dirt["positive_pixels"]>noise["positive_pixels"]+10 and dirt["mean_positive"]>noise["mean_positive"]+.0001,result
    w,h=ims[0].size;label=35
    board=Image.new("RGB",(2*w,2*(h+label)+40),(19,24,30));draw=ImageDraw.Draw(board)
    draw.text((8,10),"Actual native stage sky / fixed camera and exposure / optical diagnostic, not gameplay",fill="white")
    for i,(name,im) in enumerate(zip(files[:4],ims[:4])):
        x=(i%2)*w;y=40+(i//2)*(h+label)
        draw.text((x+8,y+7),name,fill="white");board.paste(im,(x,y+label))
    board.save(d/"actual-orthogonal-source-lens-review.jpg",quality=95)
if __name__=="__main__":main()
