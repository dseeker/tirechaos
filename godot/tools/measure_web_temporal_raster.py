"""Diagnostics on actual post-draw frame PNGs, not an appearance acceptance oracle."""
from pathlib import Path
import math
import statistics
from PIL import Image, ImageDraw, ImageStat


def _luma(rgb):
    return .2126*rgb[0]+.7152*rgb[1]+.0722*rgb[2]


def _mean(values):
    return statistics.fmean(values) if values else None


def _point_rgb(im, uv):
    # Raw nearest sample rather than artificially smoothing temporal differences.
    x=min(im.width-1,max(0,round(uv[0]*(im.width-1))))
    y=min(im.height-1,max(0,round(uv[1]*(im.height-1))))
    return im.getpixel((x,y))


def _projected_mesh(row,im):
    shadow=row["shadow"]
    if not shadow.get("hero_mesh_visible"):
        return {"visible":False}
    world=shadow["hero_mesh_world_points"]
    screen=shadow["hero_mesh_viewport_points"]
    if len(world)%3 or len(world)!=len(screen):
        raise ValueError("actual projected mesh triangle topology")
    vx,vy=row.get("raster_viewport",row["viewport"])
    area=0.0; weighted_x=0.0; weighted_z=0.0
    mask=Image.new("L",im.size)
    draw=ImageDraw.Draw(mask)
    for i in range(0,len(world),3):
        a,b,c=world[i:i+3]
        tri_area=abs((b[0]-a[0])*(c[2]-a[2])-(c[0]-a[0])*(b[2]-a[2]))*.5
        area+=tri_area
        weighted_x+=tri_area*(a[0]+b[0]+c[0])/3
        weighted_z+=tri_area*(a[2]+b[2]+c[2])/3
        draw.polygon([(p[0]/vx*im.width,p[1]/vy*im.height) for p in screen[i:i+3]],fill=255)
    count=mask.histogram()[255]
    if area<=0:raise ValueError("actual visible shadow has zero world footprint")
    return {"visible":True,"world_xz_area":area,"world_xz_centroid":[weighted_x/area,weighted_z/area],
            "raster_polygon_coverage_pixels":count,
            "raster_polygon_mean_luma":ImageStat.Stat(im.convert("L"),mask).mean[0] if count else None,
            "note":"Projected polygon may be occluded; raster mean is a diagnostic only."}


def measure(rows, folder):
    """Report within-arm framewise observations; do not compare unmatched runs."""
    observations=[]; previous={}
    for i,row in enumerate(rows):
        if "png_sha256" not in row:
            raise ValueError("raster analysis requires independent actual image arm")
        phase=row["phase"]
        with Image.open(Path(folder)/f"{phase.lower()}-{i:03d}.png") as source:
            im=source.convert("RGB")
            mesh=_projected_mesh(row,im)
            points={}
            for probe in row.get("terrain_probe_points",[]):
                # Exact source point; within-phase world anchor is fixed.
                key=(probe["id"],tuple(probe["world"]))
                points[key]=_point_rgb(im,probe["uv"])
        change=[];green=[]; exact_camera=False
        if phase in previous:
            prev,prev_points=previous[phase]
            exact_camera=row["camera"]==prev["camera"] and row["fov"]==prev["fov"]
            for key in points.keys()&prev_points.keys():
                now=points[key];old=prev_points[key]
                change.append(abs(_luma(now)-_luma(old)))
                green.append(abs((now[1]-max(now[0],now[2]))-(old[1]-max(old[0],old[2]))))
        previous[phase]=(row,points)
        observations.append({"phase":phase,"frame":row["process_frame"],"time_usec":row["time_usec"],
            "actual_pose":row["camera"],"body_pose":row["tire"],"shadow":mesh,
            "terrain_source_grass_probe_count":len(points),"same_world_probe_pairs":len(change),
            "mean_luma_change":_mean(change),"mean_green_excess_change":_mean(green),
            "same_camera_as_previous":exact_camera})
    summary={}
    for phase in ("READY","RUNNING"):
        selected=[x for x in observations if x["phase"]==phase]
        visible=[x["shadow"]["world_xz_area"] for x in selected if x["shadow"]["visible"]]
        summary[phase]={"visible_mesh_frames":len(visible),"world_area_min_max":[min(visible),max(visible)] if visible else None,
            "world_aligned_probe_pairs":sum(x["same_world_probe_pairs"] for x in selected),
            "same_camera_transitions":sum(x["same_camera_as_previous"] for x in selected),
            "mean_luma_change":_mean([x["mean_luma_change"] for x in selected if x["mean_luma_change"] is not None]),
            "mean_green_excess_change":_mean([x["mean_green_excess_change"] for x in selected if x["mean_green_excess_change"] is not None])}
    return {"frames":observations,"summary":summary,
            "temporal_quality_accepted":False,
            "note":"Actual terrain class and world-aligned sample locations, not occlusion or vegetation segmentation. Physical/camera/wind/time parity and independent device repeats required; no acceptance from unmatched frame statistics."}
