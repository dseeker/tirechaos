"""Separate exact active shadow contribution QA; cannot close gameplay camera gate."""
import argparse,json
from pathlib import Path
from aggregate_web_circle_raster import ARMS,SOURCE,verify_arm
from aggregate_web_inspection_raster import compare
from diagnose_web_shadow_contribution import run
from validate_web_legal_launch_route import ROUTE
from validate_web_temporal_review import require
from web_export_provenance import CORE_FILES,CIRCLE_FLAGS,verify_export,expected_served_files,expected_shell

def main():
    parser=argparse.ArgumentParser()
    for arm in ARMS:parser.add_argument("--"+arm,type=Path,required=True)
    parser.add_argument("--source-sha",required=True)
    parser.add_argument("--export",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    args=parser.parse_args()
    require(SOURCE.fullmatch(args.source_sha) is not None,"source SHA")
    args.out.parent.mkdir(parents=True,exist_ok=True)
    result={"actual_qualified":False,"diagnostic_only":True,"strict_gameplay_camera_gate_not_substituted":True,"temporal_quality_accepted":False,"hardware_performance_accepted":False,"source_sha":args.source_sha}
    try:
        prov=verify_export(args.export)
        hashes={name:prov["files"][name]["sha256"] for name in CORE_FILES}
        folders={arm:getattr(args,arm)/arm for arm in ARMS}
        raw={arm:json.loads((folder/"capture.json").read_text()) for arm,folder in folders.items()}
        # Source-only signed contribution can be examined independently of
        # strict route equivalence once exact capture provenance passes.
        arms={arm:verify_arm(getattr(args,arm),arm,args.source_sha,hashes,prov,
             expected_served_files(prov,expected_shell(args.export,CIRCLE_FLAGS[arm])),
             mode="inspection-shadow-contribution",experiment="circle",legal_ui_route=ROUTE) for arm in ARMS}
        result["actual_provenance_and_full_arm_gates"]=True
        result["paired_projection"]=run(raw,args.out.parent/"real-shadow-pairs",ROUTE)
        # Exact full ordered source/route/pixel gates: diagnose but never
        # let separate no-shadow layer rescue a red full inspection arm.
        result["strict_inspection"]=compare(arms,folders,"circle")
        result["actual_qualified"]=bool(result["paired_projection"]["actual_paired_projected_shadow_contribution_qualified"])
    except Exception as e:
        result["failure"]={"type":type(e).__name__,"message":str(e)}
    finally:
        args.out.write_text(json.dumps(result,indent=2)+"\n")
    raise SystemExit(0 if result["actual_qualified"] else 1)

if __name__=="__main__":main()
