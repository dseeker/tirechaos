"""Strict independent software Web circle raster artifact gate, no timing claim."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from validate_web_temporal_review import validate_capture, exact_pose_pairs, require, validate_engine_console, ENGINE_IDENTITY
from measure_web_temporal_raster import measure
from test_web import validate_terminal
from test_web_temporal_review import progress_row, actual_impact
from validate_web_temporal_clock_witness import validate_clock
from validate_web_legal_launch_route import ROUTE as LEGAL_UI_ROUTE,validate_contact,validate_ui_input,controls as validate_controls
from web_export_provenance import (CORE_FILES, CIRCLE_FLAGS, verify_export,
    expected_shell, expected_served_files, verify_transport)

ARMS=("stock","positive","negative")
HASH=re.compile(r"^[0-9a-f]{64}$")
SOURCE=re.compile(r"^[0-9a-f]{40}$")


def sha(path):
    digest=hashlib.sha256()
    with Path(path).open("rb") as stream:
        for chunk in iter(lambda:stream.read(1<<20),b""):digest.update(chunk)
    return digest.hexdigest()


def read(path):
    return json.loads(Path(path).read_text())


def route_progress_witness(progress,status):
    require(type(progress) is list and 1<=len(progress)<=1024,"bounded actual route progress rows")
    prior=-1.0;impact_seen=False
    for row in progress:
        require(type(row) is dict and type(row.get("elapsed_wall_s")) in (float,int)
                and row["elapsed_wall_s"]>=prior and row["run_id"]==1,"actual route progression witness")
        prior=row["elapsed_wall_s"]
        if actual_impact(row):impact_seen=True
    require(impact_seen and "impact" in status and actual_impact(status["impact"]),"actual hit/score/audio progress")
    require(any({k:v for k,v in row.items() if k!="elapsed_wall_s"}==
        {k:v for k,v in progress_row(status["impact"],0).items() if k!="elapsed_wall_s"} for row in progress),
        "actual impact bound to raw route sample")
    require(status.get("route_last_status")==status["result"] and status.get("route_stop_reason")=="actual_natural_countdown",
            "actual final route status")
    require(progress[-1]==progress_row(status["result"],progress[-1]["elapsed_wall_s"]) and progress[-1]["countdown_seen"] is True,
            "actual raw final countdown route sample")


def route_witness(status):
    require(status.get("terminal_verified") is True and status.get("terminal_physical_verified") is True and "capture_failure" not in status,
            "actual terminal verified independently of successful capture")
    ready=status["ready"]
    result=status["result"]
    ready_after=status["auto_ready"]
    events=result["qa_descent_events"]
    complete=events["run_complete"]
    countdown=events["career_auto_countdown"]
    validate_terminal(complete,countdown,ready)
    returned=ready_after["qa_descent_events"]["career_auto_return"]
    require(returned["run_id"]==1 and returned["frame"]>=countdown["frame"] and abs(returned["data"]["delay_real_s"]-3)<.02,"actual auto return")
    require("career_auto_cancel" not in ready_after["qa_descent_events"] and ready_after["run_id"]==1 and ready_after["shots"]==4 and ready_after["state"]=="READY" and ready_after["stage_score"]==countdown["data"]["score"] and ready_after["career_unique_hits"]==countdown["data"]["hits"] and ready_after["tire_speed"]==0,"actual restored READY")
    require(status["moving"]["run_id"]==1 and status["impact"]["run_id"]==1 and status["impact"]["stage_score"]>0 and status["impact"]["career_unique_hits"]>0 and status["impact"]["audio_events"]>0,"actual moving/impact")
    return {"complete":complete["data"],"countdown":countdown["data"],"ready":{k:ready_after[k] for k in ("state","shots","stage_score","career_unique_hits","run_id","tire_speed")}}


def verify_arm(root, arm, source_sha, export_hashes, export_provenance, expected_served, *, mode="images", experiment="circle", legal_ui_route=None):
    require((mode=="images" and experiment=="circle") or (mode=="inspection" and experiment in ("circle","sampling")) or (mode=="inspection-shadow-contribution" and experiment=="circle"),"distinct supported evidence lane")
    manifest=read(root/"arm-manifest.json")
    require(manifest["source_sha"]==source_sha and manifest["experiment"]==experiment and manifest["mode"]==mode and manifest["device_kind"]=="software" and manifest["arm"]==arm,"exact isolated arm manifest")
    require(manifest["export_hashes"]==export_hashes and manifest["pck_sha256"]==export_hashes["index.pck"],"exact shared export")
    require(manifest["export_provenance"]==export_provenance,"exact full exported build manifest")
    verify_transport(manifest["transport"],expected_served)
    require(manifest["temporal_quality_accepted"] is False and manifest["hardware_performance_accepted"] is False,"no prior acceptance")
    require(type(manifest["device"]) is dict and any(token in str(manifest["device"].get("renderer","")).lower() for token in ("swiftshader","llvmpipe","software")),"actual software renderer")
    require(type(manifest["device"].get("browser_version")) is str and bool(manifest["device"]["browser_version"].strip()),"actual Playwright browser.version")
    folder=root/arm
    expected={f"ready-{i:03d}.png" for i in range(60)}|{f"running-{i:03d}.png" for i in range(60,120)}|{"capture.json","validated.json","raster-diagnostics.json","status.json","console.json","route-progress.jsonl"}
    if legal_ui_route is not None:expected.add("actual-callback-clock.json")
    if mode=="inspection-shadow-contribution":
        for phase,offset in (("ready",0),("running",60)):
            for i in (0,19,39,59):
                expected.add(f"dust-control-{phase}-{i+offset:03d}.png")
                expected.add(f"{phase}-{i+offset:03d}-without-shadow.png")
    require(set(manifest["files"])==expected and {x.name for x in folder.iterdir() if x.is_file()}==expected,"exact raw artifact files")
    for name in expected:
        require(HASH.fullmatch(manifest["files"][name]) is not None and sha(folder/name)==manifest["files"][name],"raw file digest "+name)
    capture=read(folder/"capture.json")
    require(manifest["aligned_launch"] is True,"actual aligned matrix arm required")
    witness=validate_capture(capture,mode,1.0 if experiment=="sampling" and arm=="positive" else .8,expected_circle=experiment=="circle" and arm=="positive",require_aligned=True,expected_ui_route=legal_ui_route)
    if legal_ui_route is not None:
        require(legal_ui_route==LEGAL_UI_ROUTE and manifest.get("legal_ui_route")==witness["legal_ui_route"],"actual explicit arm UI route manifest binding")
    else:
        require("legal_ui_route" not in manifest,"unexpected actual arm UI route manifest")
    require(manifest["alignment"]==witness["alignment"],"actual aligned launch manifest binding")
    require(manifest["engine_identity"]==ENGINE_IDENTITY and all(r["engine_identity"]==manifest["engine_identity"] for r in witness["rows"]),
            "exact actual structured engine manifest binding")
    require(witness==read(folder/"validated.json"),"independent actual manifest check")
    del capture
    require(len(manifest["engine_versions"])==1 and {r["engine_version"] for r in witness["rows"]}==set(manifest["engine_versions"]),"actual engine version")
    for i,row in enumerate(witness["rows"]):
        name=f"{row['phase'].lower()}-{i:03d}.png"
        require(row["png_sha256"]==manifest["files"][name],"actual raw PNG/hash binding")
        if mode=="inspection-shadow-contribution" and i%60 in (0,19,39,59):
            require(row["dust_control_png_sha256"]==manifest["files"][f"dust-control-{row['phase'].lower()}-{i:03d}.png"],"actual extra dust-free raw PNG/hash binding")
            require(row["without_shadow_png_sha256"]==manifest["files"][f"{row['phase'].lower()}-{i:03d}-without-shadow.png"],"actual extra no-shadow raw PNG/hash binding")
    diag=measure(witness["rows"],folder)
    require(diag==read(folder/"raster-diagnostics.json"),"independent actual raster diagnostics")
    status=read(folder/"status.json")
    require(status["device"]==manifest["device"] and status["ready"]["renderer"]=="gl_compatibility" and status["ready"]["physics_engine"]=="Jolt Physics","actual renderer/solver")
    require(status["transport"]==manifest["transport"],"actual raw HTTP/navigation provenance")
    verify_transport(status["transport"],expected_served)
    progress=[json.loads(line) for line in (folder/"route-progress.jsonl").read_text().splitlines()]
    route_progress_witness(progress,status)
    route=route_witness(status)
    if legal_ui_route is not None:
        input_witness=witness["legal_ui_route"]
        actual_input=status["actual_legal_ui_input"]
        actual_alignment=status["actual_legal_ui_alignment"]
        require(actual_input==input_witness and all(actual_alignment[k]==witness["alignment"][k] for k in ("launch","request_press","request_release")),"actual raw source UI alignment binding")
        validate_ui_input(actual_input,witness["alignment"],witness["rows"][0])
        dom=status["actual_legal_ui_dom_pointer"]
        require(dom["single_click"] is True and dom["control"]==status["ready"]["qa_legal_launch_route"]["controls"],"actual measured source UI control used by real DOM pointer")
        validate_controls(dom["control"])
        contact=validate_contact(status["result"],witness["alignment"],input_witness)
        require(contact==status["actual_legal_ui_contact"]==validate_contact(status["auto_ready"],witness["alignment"],input_witness),"actual first direct source witness retained through natural autoREADY")
        # Preserve actual absolute frame IDs in all raw records, compare
        # same launch-relative physical/event witness across source arms.
        launch=witness["alignment"]["launch"]
        require(validate_clock(read(folder/"actual-callback-clock.json"),launch,contact)==status["actual_clock_summary"],"independent actual callback clock witness")
        route["legal_contact"]={name:{**event,"process_frame":event["process_frame"]-launch["process_frame"],"physics_frame":event["physics_frame"]-launch["physics_frame"]} for name,event in contact.items()}
    console=read(folder/"console.json")
    validate_engine_console(console["events"],manifest["device"])
    invalid=[s for s in console["events"] if any(x in s.lower() for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost"))]
    require(not invalid and not console["failures"],"actual console/request errors")
    return {"manifest":manifest,"rows":witness["rows"],"route":route,"raster":diag["summary"]}


def compare_arms(arms):
    require(set(arms)==set(ARMS),"all three independent arms mandatory")
    stock=arms["stock"]
    out={}
    for name in ("positive","negative"):
        arm=arms[name]
        require(arm["manifest"]["device"]==stock["manifest"]["device"] and arm["manifest"]["engine_versions"]==stock["manifest"]["engine_versions"] and arm["manifest"]["engine_identity"]==stock["manifest"]["engine_identity"],"exact software renderer/browser/version differs")
        require(arm["route"]==stock["route"],"actual physical terminal/score/hits differ")
        pairs=exact_pose_pairs(stock["rows"],arm["rows"])
        phases={phase:sum(a["phase"]==phase for a,b in pairs) for phase in ("READY","RUNNING")}
        # An unmatched motion/frame is not paired temporal evidence; no fallback.
        require(len(pairs)==120 and phases=={"READY":60,"RUNNING":60},"unmatched actual camera/body/tick/scene-time rows")
        require(all(b is actual for (_,b),actual in zip(pairs,arm["rows"])),"matched physical sequence reordered")
        require(all(a["phase"]==b["phase"] and a["render_method"]==b["render_method"] and a["engine_version"]==b["engine_version"] for a,b in pairs),"actual render/phase identity")
        if name=="negative":
            require(all(a["shadow"]==b["shadow"] or _physical_shadow(a["shadow"])==_physical_shadow(b["shadow"]) for a,b in pairs),"negative projected geometry differs")
            require(all(a["png_sha256"]==b["png_sha256"] for a,b in pairs),"negative raw PNG differs at matched actual poses")
        else:
            require(all(not a["shadow"].get("hero_mesh_visible") or b["shadow"].get("hero_mesh_visible") for a,b in pairs),"positive hid visible stock shadow")
            require(any(_physical_shadow(a["shadow"])!=_physical_shadow(b["shadow"]) for a,b in pairs),"positive projected geometry unexercised")
            require(any(a["png_sha256"]!=b["png_sha256"] for a,b in pairs),"positive raster unexercised")
        out[name]={"matched_actual_frames":len(pairs),"matched_phases":phases,"raster":arm["raster"]}
    return {"matched":out,"stock_raster":stock["raster"],"all_evidence_gate":True,
            "temporal_quality_accepted":False,"hardware_performance_accepted":False,
            "note":"Exact software evidence gate only. No timing comparison across separate runner machines; no automatic appearance or promotion approval."}


def _physical_shadow(s):
    # Dynamic slot indices, elapsed update counters and aggregate query counts
    # are not appearance or footprint. World geometry/visibility/strength are.
    return {k:s.get(k) for k in ("backend","shadow_map_enabled","hero_mesh_visible","hero_mesh_anchor","hero_mesh_bounds","hero_mesh_world_points","hero_mesh_viewport_points","hero_strength")}


def main():
    parser=argparse.ArgumentParser()
    for arm in ARMS:parser.add_argument("--"+arm,type=Path,required=True)
    parser.add_argument("--source-sha",required=True)
    parser.add_argument("--export",type=Path,required=True,help="downloaded immutable actual export files")
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--legal-ui-route",choices=(LEGAL_UI_ROUTE,))
    args=parser.parse_args()
    require(SOURCE.fullmatch(args.source_sha) is not None,"source SHA")
    provenance=verify_export(args.export)
    export={name:provenance["files"][name]["sha256"] for name in CORE_FILES}
    arms={arm:verify_arm(getattr(args,arm),arm,args.source_sha,export,provenance,
        expected_served_files(provenance,expected_shell(args.export,CIRCLE_FLAGS[arm])),legal_ui_route=args.legal_ui_route) for arm in ARMS}
    result=compare_arms(arms)
    result["source_sha"]=args.source_sha
    result["export_hashes"]=export
    result["export_provenance"]=provenance
    result["actual_transports"]={arm:arms[arm]["manifest"]["transport"] for arm in ARMS}
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2))


if __name__=="__main__":
    main()
