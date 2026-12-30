#!/usr/bin/env python3
"""Actual public mini-game responsive HUD matrix; headless bounds/input only."""
from __future__ import annotations
import argparse,hashlib,json,os,pathlib,re,subprocess
SIZES=("720x400","800x450","960x540","1280x720","1600x900","1920x810")
MODES=("bowling","curling","derby","ring","golf","artist","speed")
ARMS=("stock","positive","negative")
ROOT=pathlib.Path(__file__).resolve().parents[1]
def main()->int:
 p=argparse.ArgumentParser()
 p.add_argument("--godot",required=True,type=pathlib.Path)
 p.add_argument("--out",required=True,type=pathlib.Path)
 p.add_argument("--size",choices=SIZES,action="append")
 p.add_argument("--mode",choices=MODES)
 p.add_argument("--timeout",type=int,default=240)
 a=p.parse_args()
 if not 30<=a.timeout<=300:raise ValueError("bounded per-arm seconds")
 a.out.mkdir(parents=True,exist_ok=False)
 source=subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip()
 report={"source_commit":source,"native_raster_proven":False,"sizes":{},"errors":[]}
 engine=subprocess.check_output([str(a.godot),"--version"],text=True).strip()
 report["engine"]=engine;report["engine_sha256"]=hashlib.sha256(a.godot.read_bytes()).hexdigest()
 for size in a.size or SIZES:
  w,h=size.split("x");group={};report["sizes"][size]=group
  for arm in ARMS:
   out=a.out/size/arm;out.mkdir(parents=True);env=os.environ.copy()
   for key,folder in (("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),("XDG_CACHE_HOME","cache")):
    d=out/folder;d.mkdir();env[key]=str(d.resolve())
   args=[str(a.godot),"--headless","--path",str(ROOT),"--fixed-fps","120","--script","res://tests/trial_run_hud_review_qa.gd","--","--execute-trial-live-hud-qa","--capture-mode",f"--trial-live-hud-width={w}",f"--trial-live-hud-height={h}",f"--trial-live-hud-expect={'on' if arm=='positive' else 'off'}",f"--trace={out.resolve()/'actual.jsonl'}"]
   if a.mode:args.append(f"--trial-live-hud-mode={a.mode}")
   if arm in ("positive","negative"):args.append("--trial-run-hud-review")
   if arm=="negative":args.append("--no-trial-run-hud-review")
   (out/"command.json").write_text(json.dumps(args,indent=2))
   row={"returncode":None};group[arm]=row
   with (out/"console.log").open("wb") as stream:
    try:row["returncode"]=subprocess.run(args,env=env,stdout=stream,stderr=subprocess.STDOUT,timeout=a.timeout).returncode
    except subprocess.TimeoutExpired:row["returncode"]=124
   log=(out/"console.log").read_text(errors="replace")
   matches=[x.removeprefix("TRIAL HUD ACTUAL ") for x in log.splitlines() if x.startswith("TRIAL HUD ACTUAL ")]
   if len(matches)==1:
    row["actual"]=json.loads(matches[0])
   if row["returncode"]!=0 or len(matches)!=1 or re.search(r"SCRIPT ERROR:|Parse Error:|Failed to load script",log) or row.get("actual",{}).get("failures",1)!=0:report["errors"].append(f"{size}/{arm} actual bounds/input route RED")
  # Compare only real recorded synchronous physical state witnesses; actual
  # below-minimum stock bounds failures remain visible, never waived.
  if all("actual" in group[k] for k in ARMS):
   phys=lambda k:[(m["mode"],[r["physical"] for r in m["rows"]]) for m in group[k]["actual"]["modes"]]
   if not (phys("stock")==phys("positive")==phys("negative")):report["errors"].append(f"{size} sampled actual physical parity differs")
 (a.out/"matrix-report.json").write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
 for e in report["errors"]:print("FAIL",e)
 print("TRIAL LIVE HUD BOUNDS/INPUT MATRIX",not report["errors"],"native raster pending")
 return int(bool(report["errors"]))
if __name__=="__main__":raise SystemExit(main())
