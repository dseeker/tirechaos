"""Additive actual paired-raster source diagnostic; never accepts game flicker.
All original 120 ordered actual frames and full strict witness validation
remain mandatory, additional pairs at existing predeclared 8 sample indices.
"""
import argparse,base64,hashlib,json,math,struct
from io import BytesIO
from pathlib import Path
from PIL import Image,ImageChops,ImageDraw,ImageFilter
from validate_web_legal_launch_route import ROUTE as LEGAL_UI_ROUTE
from validate_web_temporal_review import DUST_CONTROL_SAMPLE_INDICES,FRAME_COUNT,exact_inspection_pose_pairs,validate_capture,require

# Predeclared spatial support only: 3 output px includes the .8-render-scale
# bilinear footprint (1.25 output px/source pixel) plus triangle edge
# raster rounding. No retrospective color threshold or background exclusion.
GUARD_PIXELS=3

def image(row,field):
    with Image.open(BytesIO(base64.b64decode(row[field],validate=True))) as im:
        im.load()
        require(list(im.size)==row["image_size"],"actual shadow diagnostic raster dimensions")
        return im.convert("RGB")

def support_mask(row,size):
    mask=Image.new("L",size,0)
    draw=ImageDraw.Draw(mask)
    for slot in row["shadow_contribution"]["slots"]:
        points=slot["viewport_vertices"]
        if not slot["visible"]:continue
        # A visible triangle behind camera is not a valid projected support
        # polygon. Do not silently clip/inflate/ignore it for acceptance.
        require(not any(p["behind"] for p in points),"actual visible projected triangle behind diagnostic camera")
        for i in range(0,len(points),3):
            triangle=[tuple(p["pixel"]) for p in points[i:i+3]]
            draw.polygon(triangle,fill=255)
    return mask.filter(ImageFilter.MaxFilter(2*GUARD_PIXELS+1))

def contribution(with_shadow,without,mask):
    require(with_shadow.size==without.size==mask.size,"same actual raster dimensions")
    a,b,m=with_shadow.tobytes(),without.tobytes(),mask.tobytes()
    digest=hashlib.sha256()
    changed=outside=darkened=brightened=abs_sum=0
    # Signed delta, not thresholded absolute mask: retain all real RGB bytes
    # and no invented interpolation or normalized false equality.
    packed=bytearray()
    for i,inside in enumerate(m):
        delta=[a[3*i+k]-b[3*i+k] for k in range(3)]
        packed.extend(struct.pack("<hhh",*delta))
        if not any(delta):continue
        changed+=1;outside+=int(not inside)
        darkened+=int(sum(delta)<0);brightened+=int(sum(delta)>0)
        abs_sum+=sum(abs(x) for x in delta)
    digest.update(packed)
    return {"signed_rgb_delta_sha256":digest.hexdigest(),"changed_pixels":changed,"changed_outside_projected_source_guard":outside,"darkened_pixels":darkened,"brightened_pixels":brightened,"absolute_rgb_delta_sum":abs_sum}

def run(raw,output,legal_ui_route=None):
    arms={}
    output.mkdir(parents=True,exist_ok=True)
    require(set(raw)=={"stock","positive","negative"},"all independent real arms")
    for name,payload in raw.items():
        dest=output/name;dest.mkdir(exist_ok=True)
        arms[name]=validate_capture(payload,"inspection-shadow-contribution",.8,output=dest,expected_circle=name=="positive",require_aligned=True,expected_ui_route=legal_ui_route)["rows"]
    stock=arms["stock"]
    out={"diagnostic_only":True,"strict_gameplay_camera_gate_not_substituted":True,"temporal_quality_accepted":False,"hardware_performance_accepted":False,"actual_full_negative_raw_png_equal":None,"actual_ordered_body_inspection_pairs":{},"actual_same_frame_contribution":{},"actual_negative_repeat":{}}
    for name in ("positive","negative"):
        pairs=exact_inspection_pose_pairs(stock,arms[name])
        out["actual_ordered_body_inspection_pairs"][name]=len(pairs)
        require(len(pairs)==120 and all(b is actual for (a,b),actual in zip(pairs,arms[name])),"actual ordered exact source body/inspection pairs, no nearest")
    out["actual_full_negative_raw_png_equal"]=sum(a["png_sha256"]==b["png_sha256"] for a,b in zip(stock,arms["negative"]))
    for name,rows in arms.items():
        samples=[]
        for i,row in enumerate(raw[name]["rows"]):
            if i%FRAME_COUNT not in DUST_CONTROL_SAMPLE_INDICES:continue
            with_shadow=image(row,"dust_control_png")
            without=image(row,"without_shadow_png")
            try:
                mask=support_mask(row,with_shadow.size)
                result=contribution(with_shadow,without,mask)
                result["actual_source_guard_complete"]=True
            except ValueError as exc:
                result={"actual_source_guard_complete":False,"failure":str(exc)}
            samples.append({"index":i,"phase":row["phase"],"tick":row["tick"],"actual_with_shadow_sha256":rows[i]["dust_control_png_sha256"],"actual_without_shadow_sha256":rows[i]["without_shadow_png_sha256"],"actual_pair":result})
        require(len(samples)==8,"actual predeclared 8 shadow readback pairs")
        out["actual_same_frame_contribution"][name]=samples
    negative=out["actual_same_frame_contribution"]["negative"]
    stock_samples=out["actual_same_frame_contribution"]["stock"]
    rows=[]
    for a,b in zip(stock_samples,negative):
        require((a["index"],a["phase"],a["tick"])==(b["index"],b["phase"],b["tick"]),"exact ordered extra diagnostic pairs")
        ax,bx=a["actual_pair"],b["actual_pair"]
        rows.append({"index":a["index"],"phase":a["phase"],"tick":a["tick"],"with_shadow_raw_equal":a["actual_with_shadow_sha256"]==b["actual_with_shadow_sha256"],"without_shadow_raw_equal":a["actual_without_shadow_sha256"]==b["actual_without_shadow_sha256"],"signed_delta_equal":ax.get("actual_source_guard_complete") is True and bx.get("actual_source_guard_complete") is True and ax["signed_rgb_delta_sha256"]==bx["signed_rgb_delta_sha256"]})
    out["actual_negative_repeat"]["pairs"]=rows
    out["actual_negative_repeat"]["exact_all_8"]=all(r["with_shadow_raw_equal"] and r["without_shadow_raw_equal"] and r["signed_delta_equal"] for r in rows)
    # Strictly diagnostic only even if GREEN: requires real nonblank shadow
    # in both phases and no changes outside predeclared source support.
    valid=True
    for name,samples in out["actual_same_frame_contribution"].items():
        valid=valid and all(s["actual_pair"].get("actual_source_guard_complete") is True and s["actual_pair"]["changed_outside_projected_source_guard"]==0 for s in samples)
        for phase in ("READY","RUNNING"):
            valid=valid and any(s["phase"]==phase and s["actual_pair"].get("changed_pixels",0)>0 for s in samples)
    out["actual_paired_projected_shadow_contribution_qualified"]=bool(valid and out["actual_negative_repeat"]["exact_all_8"])
    return out

def main():
    parser=argparse.ArgumentParser()
    for name in ("stock","positive","negative"):parser.add_argument("--"+name,type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--legal-ui-route",choices=(LEGAL_UI_ROUTE,))
    args=parser.parse_args()
    raw={n:json.loads(getattr(args,n).read_text()) for n in ("stock","positive","negative")}
    result=run(raw,args.out.parent/"real-shadow-pairs",args.legal_ui_route)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2)+"\n")
    raise SystemExit(0 if result["actual_paired_projected_shadow_contribution_qualified"] else 1)
if __name__=="__main__":main()
