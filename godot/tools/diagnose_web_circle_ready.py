"""Non-acceptance diagnostic: predeclared actual READY source ROIs and clocks."""
import argparse
import base64
import hashlib
from io import BytesIO
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

from validate_web_temporal_review import (FRAME_COUNT, MAX_IMAGE_BYTES, exact_pose_pairs,
    validate_engine_identity, environment_clocks, require)

# Chosen from source geometry, never selected by observed image differences.
HERO_GUARD_PIXELS=8
GRASS_PROBE_RADIUS_PIXELS=2


def decode(row):
    require(row["phase"]=="READY" and row["process_frame"]==row["image_process_frame"]
            and row["physics_frame"]==row["image_physics_frame"],"actual READY image frame identity")
    validate_engine_identity(row)
    require(environment_clocks(row.get("environment_clocks")),"actual animation clock witness required")
    require(type(row.get("png")) is str and len(row["png"])<=MAX_IMAGE_BYTES*4//3+4,"bounded actual READY PNG")
    raw=base64.b64decode(row["png"],validate=True)
    require(24<=len(raw)<=MAX_IMAGE_BYTES and raw.startswith(b"\x89PNG\r\n\x1a\n"),"actual PNG")
    with Image.open(BytesIO(raw)) as im:
        im.load()
        require(list(im.size)==row["image_size"],"actual raster dimensions")
        image=im.convert("RGB")
    return image,hashlib.sha256(raw).hexdigest()


def hero_polygon(row,size):
    mask=Image.new("L",size)
    shadow=row["shadow"]
    if not shadow.get("hero_mesh_visible"):return mask
    points=shadow["hero_mesh_viewport_points"]
    require(len(points)>2 and len(points)%3==0,"actual hero projected triangle geometry")
    vx,vy=row.get("raster_viewport",row["viewport"])
    require(vx>0 and vy>0,"actual logical viewport")
    drawer=ImageDraw.Draw(mask)
    for i in range(0,len(points),3):
        drawer.polygon([(x/vx*size[0],y/vy*size[1]) for x,y in points[i:i+3]],fill=255)
    return mask


def source_grass_control(a,b,guard,size):
    # The source already supplies actual world-located GRASS probes. Use
    # only world-and-projection-identical probes whose entire predeclared
    # small patch is outside the actual hero union plus guard.
    def points(row):
        return {(p["id"],tuple(p["world"])):tuple(p["uv"]) for p in row.get("terrain_probe_points",[])}
    pa,pb=points(a),points(b)
    mask=Image.new("L",size)
    drawer=ImageDraw.Draw(mask)
    count=0;r=GRASS_PROBE_RADIUS_PIXELS
    for key in sorted(pa.keys()&pb.keys()):
        if pa[key]!=pb[key]:continue
        x=round(pa[key][0]*(size[0]-1));y=round(pa[key][1]*(size[1]-1))
        box=(x-r,y-r,x+r+1,y+r+1)
        if box[0]<0 or box[1]<0 or box[2]>size[0] or box[3]>size[1]:continue
        if guard.crop(box).getbbox():continue
        drawer.rectangle([x-r,y-r,x+r,y+r],fill=255)
        count+=1
    return mask,count


def metrics(diff,mask):
    pixels=mask.histogram()[255]
    if not pixels:return {"pixels":0,"changed_pixels":None,"mean_abs_rgb":None}
    changed=ImageChops.lighter(ImageChops.lighter(*diff.split()[:2]),diff.split()[2])
    changed=changed.point(lambda v:255 if v else 0)
    changed=ImageChops.multiply(changed,mask)
    return {"pixels":pixels,"changed_pixels":changed.histogram()[255],
            "mean_abs_rgb":ImageStat.Stat(diff,mask).mean}


def compare_pair(a,b):
    # No interpolation, crop registration, pixel threshold or acceptance.
    im_a,sha_a=decode(a);im_b,sha_b=decode(b)
    require(im_a.size==im_b.size,"actual same raster size")
    union=ImageChops.lighter(hero_polygon(a,im_a.size),hero_polygon(b,im_a.size))
    guard=union.filter(ImageFilter.MaxFilter(HERO_GUARD_PIXELS*2+1))
    grass,count=source_grass_control(a,b,guard,im_a.size)
    diff=ImageChops.difference(im_a,im_b)
    clocks_a=a["environment_clocks"];clocks_b=b["environment_clocks"]
    return {"stock_process_frame":a["process_frame"],"other_process_frame":b["process_frame"],
            "stock_png_sha256":sha_a,"other_png_sha256":sha_b,"raw_png_equal":sha_a==sha_b,
            "stock_clocks":clocks_a,"other_clocks":clocks_b,"actual_animation_clocks_exact":clocks_a==clocks_b,
            "stock_process_delta_seconds":a["process_delta_seconds"],"other_process_delta_seconds":b["process_delta_seconds"],
            "actual_hero_guard_roi":metrics(diff,guard),"outside_hero_guard":metrics(diff,ImageChops.invert(guard)),
            "source_grass_control_roi":metrics(diff,grass),"source_grass_probes":count}


def ready_rows(path):
    payload=json.loads(Path(path).read_text())
    rows=[r for r in payload["rows"] if r["phase"]=="READY"]
    require(len(rows)<=FRAME_COUNT,"bounded READY raw rows")
    return rows


def main():
    parser=argparse.ArgumentParser()
    for arm in ("stock","positive","negative"):parser.add_argument("--"+arm,required=True,type=Path)
    parser.add_argument("--out",required=True,type=Path)
    args=parser.parse_args()
    stock=ready_rows(args.stock)
    out={"diagnostic_only":True,"strict_gate_not_substituted":True,"temporal_quality_accepted":False,
         "hero_guard_pixels":HERO_GUARD_PIXELS,"source_grass_probe_radius_pixels":GRASS_PROBE_RADIUS_PIXELS,
         "note":"Actual world/pose-matched READY diagnostics only. Source GRASS probes may be occluded; animation clock mismatch confounds raster attribution. No retrospective pass threshold, causal proof or quality inference.","arms":{}}
    for arm in ("positive","negative"):
        rows=ready_rows(getattr(args,arm))
        pairs=exact_pose_pairs(stock,rows)
        out["arms"][arm]={"actual_ready_rows":len(rows),"stock_ready_rows":len(stock),
            "exact_ready_pairs":len(pairs),"pairs":[compare_pair(a,b) for a,b in pairs]}
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(out,indent=2))


if __name__=="__main__":
    main()
