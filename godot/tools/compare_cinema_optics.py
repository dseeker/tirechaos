#!/usr/bin/env python3
"""Verify immutable actual game frame pairs and label a review contact sheet."""
import argparse, hashlib, json
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageStat

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--review",type=Path,required=True)
    parser.add_argument("--commit",required=True)
    args=parser.parse_args()
    folder=args.review
    report=json.loads((folder/"cinema-review.json").read_text())
    assert report["source_sha"]==args.commit and report["failures"]==0 and report["rows"],report
    rows=report["rows"]
    width,height=rows[0]["width"],rows[0]["height"]
    label_h=44
    board=Image.new("RGB",(2*width,len(rows)*(height+label_h)+38),(18,24,30))
    draw=ImageDraw.Draw(board)
    draw.text((8,10),"Actual game framebuffers / optics off",fill="white")
    draw.text((width+8,10),"Same frozen physical pose / optics on",fill="white")
    metrics=[]
    for i,row in enumerate(rows):
        before_path=folder/(row["name"]+"-before.png")
        after_path=folder/(row["name"]+"-after.png")
        assert sha(before_path)==row["before_sha256"] and sha(after_path)==row["after_sha256"],row
        before=Image.open(before_path).convert("RGB")
        after=Image.open(after_path).convert("RGB")
        assert before.size==after.size==(width,height)
        assert before_path.stat().st_size>5000 and after_path.stat().st_size>5000
        diff=ImageChops.difference(before,after)
        mean=sum(ImageStat.Stat(diff).mean)/3
        assert mean>.01 and mean<60,(row["name"],mean)
        lens=row["optics"];physical=row["physical"]
        assert lens["visible"] and abs(lens["distortion"])<.026 and 0<lens["fringe"]<.004
        assert row["draw_calls"]>0
        if row["diagnostic_non_gameplay"]:
            assert lens["flare"]>.05 and lens["sun_clear_fraction"]>0
        header=f'{row["name"]} | {physical["lens"]["focal_mm"]:.1f} mm, f/{physical["lens"]["aperture_f"]:.1f} | actual score {physical["score"]} | {"diagnostic, not gameplay" if row["diagnostic_non_gameplay"] else report["approach"]}'
        y=38+i*(height+label_h)
        draw.text((8,y+5),header,fill="white")
        draw.text((8,y+22),f'Inverse warp {lens["distortion"]:+.5f} | fringe {lens["fringe"]:.5f} | sun {lens["flare"]:.3f} | scene difference {mean:.2f} on 255',fill=(170,190,204))
        board.paste(before,(0,y+label_h));board.paste(after,(width,y+label_h))
        metrics.append({"name":row["name"],"mean_abs_rgb_0_255":mean,"renderer":report["renderer"],"source_sha":args.commit,"physical":physical,"optics":lens})
    if report["approach"]=="natural":
        assert {"01-natural-rolling","02-natural-contact","03-manual-drone"}<=set(r["name"] for r in rows),rows
        hit=next(r for r in rows if r["name"]=="02-natural-contact")
        assert hit["physical"]["score"]>0 and hit["physical"]["hits"],hit
    else:
        hit=next(r for r in rows if r["name"]=="04-staged-real-crate-impact")
        assert len(hit["physical"]["parts"])>=6 and hit["physical"]["score"]>0 and hit["physical"]["orbit_active"],hit
    board.save(folder/"actual-cinema-before-after.jpg",quality=94)
    (folder/"comparison-metrics.json").write_text(json.dumps(metrics,indent=2)+"\n")
    print("Verified actual game-pair images:",len(rows),[(r["name"],round(r["mean_abs_rgb_0_255"],3)) for r in metrics])

if __name__=="__main__":
    main()
