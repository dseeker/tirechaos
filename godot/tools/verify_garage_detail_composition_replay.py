#!/usr/bin/env python3
"""Independent raw replay gate: historical observations are not new proof."""
import hashlib
import json
import pathlib
import re
import sys

ARMS = [
  [
    "composition-active",
    "garage_detail_controller_composition_qa",
    32,
    "--controller-menu-review"
  ],
  [
    "composition-default",
    "garage_detail_controller_composition_qa",
    30
  ],
  [
    "composition-negative-central",
    "garage_detail_controller_composition_qa",
    30,
    "--controller-menu-review",
    "--no-controller-menu-review"
  ],
  [
    "composition-negative-detail-active",
    "garage_detail_controller_composition_qa",
    5,
    "--controller-menu-review",
    "--no-garage-detail-view-review"
  ],
  [
    "composition-negative-detail-default",
    "garage_detail_controller_composition_qa",
    5,
    "--no-garage-detail-view-review"
  ],
  [
    "composition-active-1600",
    "garage_detail_controller_composition_qa",
    32,
    "--controller-menu-review",
    "--dimensions=1600x900"
  ],
  [
    "composition-default-1600",
    "garage_detail_controller_composition_qa",
    30,
    "--dimensions=1600x900"
  ],
  [
    "detail-independent-original-ui",
    "garage_detail_view_ui_qa",
    23
  ],
  [
    "detail-independent-original-ui-negative",
    "garage_detail_view_ui_qa",
    4,
    "--no-garage-detail-view-review"
  ],
  [
    "geometry-active",
    "garage_detail_studio_geometry_qa",
    675,
    "--controller-menu-review"
  ],
  [
    "fitting-support-active",
    "garage_fitting_actual_support_qa",
    106,
    "--controller-menu-review"
  ],
  [
    "fitting-metadata-active",
    "garage_fitting_preview_metadata_qa",
    60,
    "--controller-menu-review"
  ],
  [
    "composition-route-active",
    "garage_route_context_qa",
    48,
    "--controller-menu-review"
  ],
  [
    "composition-route-default",
    "garage_route_context_qa",
    48
  ],
  [
    "composition-route-negative",
    "garage_route_context_qa",
    48,
    "--controller-menu-review",
    "--no-controller-menu-review"
  ],
  [
    "composition-hud-active",
    "navigation_input_interruption_probe",
    51,
    "--controller-menu-review"
  ],
  [
    "composition-hud-default",
    "navigation_input_interruption_probe",
    51
  ],
  [
    "composition-hud-negative",
    "navigation_input_interruption_probe",
    51,
    "--controller-menu-review",
    "--no-controller-menu-review"
  ]
]
PREFIX = {
  "garage_detail_controller_composition_qa": "GARAGE DETAIL CONTROLLER COMPOSITION QA",
  "garage_detail_view_ui_qa": "GARAGE DETAIL UI QA",
  "garage_detail_studio_geometry_qa": "GARAGE DETAIL STUDIO QA",
  "garage_fitting_actual_support_qa": "GARAGE FITTING ACTUAL SUPPORT QA",
  "garage_fitting_preview_metadata_qa": "GARAGE FITTING PREVIEW METADATA QA",
  "garage_route_context_qa": "GARAGE ROUTE CONTEXT QA",
  "navigation_input_interruption_probe": "NAV INPUT INTERRUPTION"
}
ROOT, EVIDENCE = map(pathlib.Path, sys.argv[1:3])
def read(p):
    return p.read_text(encoding="utf-8", errors="strict")
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def gitblob(p):
    b = p.read_bytes()
    return hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()
def require(value, message):
    if not value:
        raise AssertionError(message)
def rows(name, prefix):
    return [json.loads(x[len(prefix):]) for x in read(ROOT/name/"godot.log").splitlines() if x.startswith(prefix)]
def exit_zero(p):
    require(read(p).strip()=="0", f"nonzero exit: {p}")
def no_delta(prefix):
    for suffix in ("tracked.patch","staged.patch"):
        p=ROOT/f"{prefix}-{suffix}"
        require(p.is_file() and p.stat().st_size==0, f"source changed: {p}")
require(len(ARMS)==18 and sum(a[2] for a in ARMS)==1329,"replay matrix identity")
require("4.8.stable.official.6b1d9928d" in read(ROOT/"godot-version.txt"),"exact engine version")
for phase in ("import","parser"):
    exit_zero(ROOT/f"{phase}-exit-status.txt")
    require(not re.search(r"SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error",read(ROOT/f"{phase}.log"),re.I),f"invalid {phase}")
for phase in ("pre-setup","pre-import","post-import","pre-parser","post-parser"):
    no_delta(phase)
logs={}
for name, script, expected, *args in ARMS:
    arm=ROOT/name
    exit_zero(arm/"exit-status.txt")
    require(read(arm/"arguments.txt").splitlines()==[script,str(expected),*args],f"{name}: exact arguments")
    message=read(arm/"godot.log")
    match=re.findall("^"+re.escape(PREFIX[script])+r" (\d+) assertions, (\d+) failures$",message,re.M)
    require(match==[(str(expected),"0")],f"{name}: invalid actual summary {match}")
    require(len(re.findall(r"^PASS ",message,re.M))==expected,f"{name}: assertion lines")
    require(not re.search(r"^FAIL |SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error",message,re.M|re.I),f"{name}: failure markers")
    no_delta(name+"-pre");no_delta(name+"-post")
    logs[name]={"actual_assertions":expected,"raw_sha256":sha(arm/"godot.log")}
    print(name,expected,logs[name]["raw_sha256"])
for name, dim in (("composition-active",[1280,720]),("composition-default",[1280,720]),("composition-negative-central",[1280,720]),("composition-active-1600",[1600,900]),("composition-default-1600",[1600,900])):
    observed=rows(name,"DETAIL_UI_GEOMETRY ")
    require(len(observed)==1 and observed[0]["canvas"]==dim and observed[0]["true_visible"]==1.0 and observed[0]["detail_visible"]==1.0,f"{name} real displayed controls")
for name in ("composition-negative-detail-active","composition-negative-detail-default"):
    require(not rows(name,"DETAIL_UI_GEOMETRY "),f"{name}: hidden control unexpectedly displayed")
prior_comp=EVIDENCE/"garage-detail-release-v045-composition-verification.json"
prior_detail=EVIDENCE/"garage-detail-release-verification.json"
require(gitblob(prior_comp)=="104b37ae4de8dd61e7ed3866662670cdb1293a8f","old composition evidence identity")
require(gitblob(prior_detail)=="2ea350a20fde21c5c99dc7e8958f728bbbefe828","old Detail evidence identity")
old=json.loads(read(prior_comp));detail=json.loads(read(prior_detail))
route=[rows("composition-route-"+name,"GARAGE_ROUTE_CONTEXT ") for name in ("active","default","negative")]
require(len(route[0])==6 and route[0]==route[1]==route[2],"live route mismatch among new arms")
require(route[0]==old["route_exact_json_default_negative"],"current live routes/save differ from actual old positive recorded rows")
hud=[rows("composition-hud-"+name,"NAV_INPUT_PROBE ") for name in ("active","default","negative")]
require(all(len(a)==18 for a in hud) and old["hud_exact_state_shot_camera_and_modal_rows"]==18,"live HUD rows count")
require(all(len({r["tag"] for r in a})==18 for a in hud),"duplicate HUD tags")
for trio in zip(*hud):
    fixed=[{k:v for k,v in row.items() if k not in ("charge_elapsed","power")} for row in trio]
    require(fixed[0]==fixed[1]==fixed[2],f"HUD state mismatch {trio[0]['tag']}")
    if trio[0]["shot"]:
        require(trio[0]["power"]==trio[1]["power"]==trio[2]["power"],f"committed shot power changed {trio[0]['tag']}")
    elif len({row["power"] for row in trio})>1:
        require(max(row["power"] for row in trio)-min(row["power"] for row in trio)<=0.5,f"uncommitted HUD power drift {trio[0]['tag']}")
for a in hud:
    legal=[r for r in a if r["tag"]=="keyboard-deliberate-release"]
    require(len(legal)==1 and legal[0]["shot"]==1 and legal[0]["state"]==1 and legal[0]["camera"]==0 and not legal[0]["charging"],"real legal release not proved")
mapping={"geometry-active":("garage_detail_studio_geometry_qa",old),"detail-independent-original-ui":("garage_detail_view_ui_qa-default",old),"detail-independent-original-ui-negative":("garage_detail_view_ui_qa-negative",old)}
comparison={}
for name,(prior,record) in mapping.items():
    expected=record["suites"][prior]
    require(logs[name]["actual_assertions"]==expected["checks"],f"older positive result count changed {name}")
    comparison[name]={"old_recorded_sha256":expected["sha256"],"new_raw_sha256":logs[name]["raw_sha256"],"byte_equal":expected["sha256"]==logs[name]["raw_sha256"],"count_equal":True}
require(logs["fitting-metadata-active"]["actual_assertions"]==detail["suites"]["meta-final.log"]["checks"],"old actual metadata count differs")
comparison["fitting-metadata-active"]={"old_recorded_sha256":detail["suites"]["meta-final.log"]["sha256"],"new_raw_sha256":logs["fitting-metadata-active"]["raw_sha256"],"byte_equal":detail["suites"]["meta-final.log"]["sha256"]==logs["fitting-metadata-active"]["raw_sha256"],"count_equal":True}
# Earlier 601-check support run exercised explicit Detail at four viewport
# sizes; this separate replay arm exercises 106 stock/fixed-eye checks.
support=rows("fitting-support-active","ACTUAL_FITTING_SUPPORT ")
require(len(support)==30 and all(not r["detail"] and r["fixed_eye"] and abs(r["actual_floor_penetration_m"])<0.00001 for r in support),"stock fitting support live rows")
projection=rows("geometry-active","GARAGE_DETAIL_PROJECTION ")
require(len(projection)==180 and detail["projection_rows"]==180,"current geometry vs old actual projection count")
report={"actual_assertions":1329,"actual_arm_count":18,"logs":logs,"route_rows_exact_across_current_and_old":route[0],"hud_rows_actual":hud,"old_recorded_comparison":comparison,"actual_stock_support_rows":len(support),"actual_projection_rows":len(projection),"historical_raw_recovered":False,"old_branch_rerun":False}
(ROOT/"independent-replay-report.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
print("ACTUAL HEADLESS REPLAY 1329 ASSERTIONS / 18 ARMS / ZERO FAILURES")
