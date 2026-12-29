"""Separate exact inspection-camera diagnostic; never closes gameplay camera gate."""
import argparse
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageFilter
from aggregate_web_circle_raster import ARMS, SOURCE, verify_arm, _physical_shadow
from validate_web_legal_launch_route import ROUTE as LEGAL_UI_ROUTE
from validate_web_temporal_review import require, exact_inspection_pose_pairs, exact_pose_pairs
from diagnose_web_circle_ready import HERO_GUARD_PIXELS, hero_polygon, source_grass_control, metrics
from web_export_provenance import CORE_FILES,CIRCLE_FLAGS,verify_export,expected_served_files,expected_shell

def image(folder,row):
    path=folder/f'{row["phase"].lower()}-{row["capture_index"]:03d}.png'
    with Image.open(path) as im:
        im.load()
        require(list(im.size)==row["image_size"],"actual inspection image dimensions")
        return im.convert("RGB")

def compare(arms,folders,experiment):
    require(set(arms)==set(ARMS),"all three independent arms mandatory")
    stock=arms["stock"]
    out={}
    for name in ("positive","negative"):
        arm=arms[name]
        require(arm["manifest"]["device"]==stock["manifest"]["device"] and arm["manifest"]["engine_identity"]==stock["manifest"]["engine_identity"],"actual same device and engine")
        require(arm["route"]==stock["route"],"actual same terminal")
        pairs=exact_inspection_pose_pairs(stock["rows"],arm["rows"])
        phases={phase:sum(a["phase"]==phase for a,b in pairs) for phase in ("READY","RUNNING")}
        require(len(pairs)==120 and phases=={"READY":60,"RUNNING":60},"unmatched exact inspection frame/body/clocks")
        require(all(b is actual for (_,b),actual in zip(pairs,arm["rows"])),"reordered inspection sequence")
        report=[]
        for i,(a,b) in enumerate(pairs):
            im_a=image(folders["stock"],dict(a,capture_index=i))
            im_b=image(folders[name],dict(b,capture_index=i))
            union=ImageChops.lighter(hero_polygon(a,im_a.size),hero_polygon(b,im_b.size))
            guard=union.filter(ImageFilter.MaxFilter(2*HERO_GUARD_PIXELS+1))
            grass,count=source_grass_control(a,b,guard,im_a.size)
            diff=ImageChops.difference(im_a,im_b)
            report.append({"phase":a["phase"],"tick":a["tick"],"png_equal":a["png_sha256"]==b["png_sha256"],
                "actual_hero_guard_roi":metrics(diff,guard),"outside_hero_guard":metrics(diff,ImageChops.invert(guard)),
                "source_grass_roi":metrics(diff,grass),"source_grass_probes":count})
        if name=="negative":
            require(all(_physical_shadow(a["shadow"])==_physical_shadow(b["shadow"]) for a,b in pairs),"negative projected geometry differs")
            require(all(r["png_equal"] for r in report),"negative raw PNG differs at exact inspection poses")
        elif experiment=="circle":
            require(all(not a["shadow"].get("hero_mesh_visible") or b["shadow"].get("hero_mesh_visible") for a,b in pairs),"positive hid actual shadow")
            require(any(_physical_shadow(a["shadow"])!=_physical_shadow(b["shadow"]) for a,b in pairs),"positive geometry unexercised")
            require(any(r["phase"]=="RUNNING" and (r["actual_hero_guard_roi"]["changed_pixels"] or 0)>0 for r in report),"positive visible moving shadow ROI unexercised")
        else:
            require(all(_physical_shadow(a["shadow"])==_physical_shadow(b["shadow"]) for a,b in pairs),"sampling changed physical shadow geometry")
            require(any(not r["png_equal"] for r in report if r["phase"]=="RUNNING"),"positive sampling visible moving raster unexercised")
        out[name]={"exact_inspection_frames":len(pairs),"exact_inspection_phases":phases,
            "actual_gameplay_camera_pairs":len(exact_pose_pairs(stock["rows"],arm["rows"])),"raster":arm["raster"],"diagnostics":report}
    return {"inspection_evidence_gate":True,"strict_gameplay_camera_gate_not_substituted":True,
            "temporal_quality_accepted":False,"hardware_performance_accepted":False,"experiment":experiment,"matched":out,
            "note":"Actual shared-world inspection-camera comparison only; never gameplay camera, timing, hardware or appearance approval."}

def main():
    parser=argparse.ArgumentParser()
    for arm in ARMS:parser.add_argument("--"+arm,type=Path,required=True)
    parser.add_argument("--source-sha",required=True)
    parser.add_argument("--export",type=Path,required=True)
    parser.add_argument("--experiment",choices=("circle","sampling"),required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--legal-ui-route",choices=(LEGAL_UI_ROUTE,))
    args=parser.parse_args()
    require(SOURCE.fullmatch(args.source_sha) is not None,"source SHA")
    provenance=verify_export(args.export)
    hashes={name:provenance["files"][name]["sha256"] for name in CORE_FILES}
    folders={arm:getattr(args,arm)/arm for arm in ARMS}
    arms={arm:verify_arm(getattr(args,arm),arm,args.source_sha,hashes,provenance,
        expected_served_files(provenance,expected_shell(args.export,CIRCLE_FLAGS[arm] if args.experiment=="circle" else [])),
        mode="inspection",experiment=args.experiment,legal_ui_route=args.legal_ui_route) for arm in ARMS}
    result=compare(arms,folders,args.experiment)
    result["source_sha"]=args.source_sha
    result["export_provenance"]=provenance
    result["actual_transports"]={arm:arms[arm]["manifest"]["transport"] for arm in ARMS}
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2))
if __name__=="__main__":main()
