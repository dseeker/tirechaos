"""Independent actual four-arm legal source/material proof; no shadow approval."""
import argparse,json,subprocess,sys
from pathlib import Path
from validate_web_legal_launch_route import check as require,validate_ui_input,controls as validate_controls
from web_hard_impact_export_provenance import MATERIAL_FLAGS,digest_file,expected_shell,expected_served_files,verify_transport
from verify_hard_impact_review_source import verify_identity
from run_web_hard_impact_legal_route import validate_device,validate_terminal_route,progress_row,actual_impact,read,put
from compare_web_hard_impact_contact_capture import load as validate_material_capture

BASE_FILES={"source-identity.json","legal-initial.json","legal-armed.json","legal-final.json","material-contact-raw.json","route-progress.jsonl","status.json","console.json"}|{f"actual-material-{i:02d}.png" for i in range(7)}
def arm_data(folder,name,dist,expected_source,expected_tree,expected_godot_tree,expected_pck):
    root=folder/name;manifest=read(folder/"arm-manifest.json")
    require(manifest["source_sha"]==expected_source and manifest["source_tree"]==expected_tree and manifest["godot_tree"]==expected_godot_tree and manifest["arm"]==name and manifest["flags"]==MATERIAL_FLAGS[name] and manifest["device_kind"]=="software" and manifest["pck_sha256"]==expected_pck,"exact isolated actual material arm identity")
    require(manifest["actual_material_contact_and_route_verified"] is True and manifest["strict_shadow_temporal_gate_not_substituted"] is True and manifest["visual_acceptance"] is manifest["hardware_performance_accepted"] is manifest["production_promotion"] is False,"no prior temporal/visual/hardware acceptance")
    require(set(manifest["files"])==BASE_FILES and set(p.name for p in root.iterdir())==BASE_FILES,"exact actual raw artifact inventory")
    for n in BASE_FILES:require(digest_file(root/n)==manifest["files"][n],"actual file byte digest "+n)
    identity=verify_identity(read(root/"source-identity.json"),expected_source,expected_tree,expected_godot_tree,dist,expected_pck)
    export=identity["export_provenance"]
    require(export==manifest["export_provenance"],"same exact complete actual export manifest")
    expected=expected_served_files(export,expected_shell(dist,MATERIAL_FLAGS[name]))
    verify_transport(manifest["transport"],expected)
    samples=read(root/"status.json");console=read(root/"console.json")
    require(samples["transport"]==manifest["transport"] and samples["device"]==manifest["device"] and samples["actual_material_and_route_verified"] is True and samples["material_capture_checked"] is True and samples["natural_terminal_verified"] is True and samples["actual_autoREADY_observed"] is True,"actual independently bound raw route/device")
    require(not console["failures"] and not any(x in s.lower() for s in console["events"] for x in ("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost")),"actual source console no error")
    initial=read(root/"legal-initial.json");armed=read(root/"legal-armed.json");final=read(root/"legal-final.json")
    validate_device(samples["device"],console["events"],initial);validate_device(samples["device"],console["events"],final)
    c=validate_controls(initial["actual_controls"]);require(not initial["actual_input"]["press"] and not initial["actual_input"]["armed"] and not initial["actual_space"],"fresh actual UI route")
    require(samples["real_dom_pointer"]["control"]==c and samples["real_dom_pointer"]["single_click"] is True,"actual measured control and single real pointer")
    validate_ui_input(armed["actual_input"])
    material=validate_material_capture(root/"material-contact-raw.json",name)
    require(material["hashes"]==samples["material_png_sha256"],"actual decoded raw capture hash binding")
    for i,sha in enumerate(material["hashes"]):require(digest_file(root/f"actual-material-{i:02d}.png")["sha256"]==sha,"actual extracted real PNG hash")
    route=validate_terminal_route(samples,final,name,material["q"],armed)
    require(route==samples["actual_route_witness"],"independent actual route and source contact equality")
    progress=[json.loads(line)for line in (root/"route-progress.jsonl").read_text().splitlines()]
    require(1<=len(progress)<=1024 and all(r["run_id"]==1 for r in progress),"bounded actual natural progress")
    times=[r["elapsed_wall_s"]for r in progress]
    require(times==sorted(times) and 0<=times[0]<=times[-1]<=2705,"actual wall route bound")
    require(any(actual_impact(r)for r in progress) and any({k:v for k,v in r.items()if k!="elapsed_wall_s"}=={k:v for k,v in progress_row(samples["impact"],0).items()if k!="elapsed_wall_s"}for r in progress),"actual observed positive score/hit/audio raw route sample")
    require(samples["route_last_status"]==samples["result"] and samples["route_stop_reason"]=="actual_natural_countdown" and progress[-1]==progress_row(samples["result"],times[-1]) and progress[-1]["countdown_seen"] is True,"actual observed natural countdown raw source")
    # Keep raw absolute frame IDs. Only compare actual source event timing
    # relative to the genuine ordinary Space launch for independent arms.
    l=route["actual_launch"]
    relative={k:{**e,"process_frame":e["process_frame"]-l["process_frame"],"physics_frame":e["physics_frame"]-l["physics_frame"]}for k,e in route["actual_contact"].items()}
    common_route={k:route[k]for k in ("complete","countdown","auto_ready")}
    return {"identity":identity,"device":samples["device"],"raw_capture":root/"material-contact-raw.json","actual_relative_contact":relative,"physical_terminal":common_route}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in MATERIAL_FLAGS:p.add_argument("--"+n,type=Path,required=True)
    p.add_argument("--dist",type=Path,required=True);p.add_argument("--source-sha",required=True);p.add_argument("--source-tree",required=True);p.add_argument("--godot-tree",required=True);p.add_argument("--pck-sha256",required=True);p.add_argument("--out",type=Path,required=True)
    a=p.parse_args()
    arms={n:arm_data(getattr(a,n),n,a.dist,a.source_sha,a.source_tree,a.godot_tree,a.pck_sha256)for n in MATERIAL_FLAGS}
    base=arms["stock"]
    for row in arms.values():
        for k in ("identity","device","actual_relative_contact","physical_terminal"):require(row[k]==base[k],"actual independent source/device/route parity "+k)
    a.out.mkdir(exist_ok=False,parents=True)
    result=a.out/"actual-material-comparator.json"
    # Preserve the held material comparator exactly, including its
    # source-matched camera/pose checks and predeclared negative-drift control.
    cmd=[sys.executable,str(Path(__file__).with_name("compare_web_hard_impact_contact_capture.py"))]
    for n,row in arms.items():cmd.extend(("--"+n,str(row["raw_capture"])))
    subprocess.run([*cmd,"--output",str(result)],check=True)
    material=read(result)
    require(material["actual_same_physics_event_and_inspection_camera"] is True and material["visual_acceptance"] is material["production_promotion"] is False,"actual held material comparison, not visual acceptance")
    put(a.out/"summary.json",{"actual_all_four_legal_material_routes":True,"exact_actual_source_contact_and_natural_terminal":True,"actual_relative_contact":base["actual_relative_contact"],"material":material,"strict_shadow_temporal_gate_not_substituted":True,"visual_acceptance":False,"hardware_performance_accepted":False,"production_promotion":False})
if __name__=="__main__":main()
