"""Non-acceptance diagnostic of actual simultaneous full and dust-isolated PNGs.
No masking of the original strict negative gate, no synthetic replay.
"""
import argparse,base64,json
from io import BytesIO
from pathlib import Path
from PIL import Image,ImageChops,ImageFilter
from validate_web_temporal_review import DUST_CONTROL_SAMPLE_INDICES,FRAME_COUNT,exact_inspection_pose_pairs,validate_capture
from diagnose_web_circle_ready import HERO_GUARD_PIXELS,hero_polygon,metrics
from validate_web_temporal_review import require

def image(row,field):
    with Image.open(BytesIO(base64.b64decode(row[field],validate=True))) as im:
        im.load()
        require(list(im.size)==row["image_size"],"actual diagnostic raster dimensions")
        return im.convert("RGB")
def report(a,b,mask):
    d=ImageChops.difference(a,b)
    return {"whole":metrics(d,Image.new("L",a.size,255)),"source_hero_guard":metrics(d,mask)}
def run(raw):
    arms={}
    for name,payload in raw.items():
        w=validate_capture(payload,"inspection-dust-control",.8,expected_circle=name=="positive",require_aligned=True)
        arms[name]=w["rows"]
    stock=arms["stock"]
    out={"diagnostic_only":True,"strict_gameplay_camera_gate_not_substituted":True,
         "temporal_quality_accepted":False,"hardware_performance_accepted":False,"actual_full_negative_raw_png_equal":None,
         "within_arm_actual_simultaneous":{},"matched_negative_actual_diagnostic":{}}
    for name,rows in arms.items():
        data=[]
        for i,row in enumerate(raw[name]["rows"]):
            if i%FRAME_COUNT not in DUST_CONTROL_SAMPLE_INDICES:continue
            full=image(row,"png");isolated=image(row,"dust_control_png")
            mask=hero_polygon(row,full.size).filter(ImageFilter.MaxFilter(2*HERO_GUARD_PIXELS+1))
            data.append({"phase":row["phase"],"tick":row["tick"],"actual_dust_witness":row["dust_control"],
                "full_sha256":rows[i]["png_sha256"],"isolated_sha256":rows[i]["dust_control_png_sha256"],
                "actual_only_extra_layer_difference":report(full,isolated,mask)})
        require(len(data)==8,"8 actual predeclared additive diagnostic readbacks")
        out["within_arm_actual_simultaneous"][name]=data
    neg=arms["negative"]
    pairs=exact_inspection_pose_pairs(stock,neg)
    out["matched_negative_actual_diagnostic"]["exact_pairs"]=len(pairs)
    # No nearest-neighbor registration or acceptance from unmatched motion.
    if len(pairs)==120 and all(b is actual for (a,b),actual in zip(pairs,neg)):
        out["actual_full_negative_raw_png_equal"]=sum(a["png_sha256"]==b["png_sha256"] for a,b in pairs)
        data=[]
        for i in range(120):
            if i%FRAME_COUNT not in DUST_CONTROL_SAMPLE_INDICES:continue
            a,b=raw["stock"]["rows"][i],raw["negative"]["rows"][i]
            af,bf=image(a,"png"),image(b,"png")
            ai,bi=image(a,"dust_control_png"),image(b,"dust_control_png")
            mask=ImageChops.lighter(hero_polygon(a,af.size),hero_polygon(b,bf.size)).filter(ImageFilter.MaxFilter(2*HERO_GUARD_PIXELS+1))
            data.append({"phase":a["phase"],"tick":a["tick"],"actual_full_pair":report(af,bf,mask),
                         "actual_dust_isolated_pair":report(ai,bi,mask),
                         "isolated_raw_png_equal":stock[i]["dust_control_png_sha256"]==neg[i]["dust_control_png_sha256"]})
        out["matched_negative_actual_diagnostic"]["actual_pairs"]=data
    return out
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--stock",type=Path,required=True);parser.add_argument("--negative",type=Path,required=True)
    parser.add_argument("--positive",type=Path)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    raw={n:json.loads(getattr(args,n).read_text()) for n in ("stock","negative","positive") if getattr(args,n) is not None}
    result=run(raw)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2)+"\n")
if __name__=="__main__":main()
