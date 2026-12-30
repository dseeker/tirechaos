#!/usr/bin/env python3
"""Aggregate immutable per-case actual fresh processes into original comparator layout.
No image editing or metric threshold change. Every original report stays archived.
"""
import hashlib,json,pathlib,shutil,sys
root=pathlib.Path(sys.argv[1])
names=("01-bright-known-source","02-dark-known-unclassified","03-transparent-unknown")
pixels=((655,875),(656,880),(1010,1010))
for arm in ("stock","positive","negative"):
  reports=[];rows=[];dest=root/"preflight"/arm;dest.mkdir(parents=True,exist_ok=False)
  for i,name in enumerate(names):
    src=root/"preflight-fresh"/arm/str(i)
    p=src/"report.json";q=json.loads(p.read_text());assert q["arm"]==arm and q["actual_fresh_single_case"]==i and q["failures"]==0 and len(q["rows"])==1
    assert (src/"exit-status.txt").read_text().strip()=="0"
    device=json.loads((src/"actual-selected-device-proof.json").read_text())
    assert device["actual_index"]==q["requested_cpu_index"] and device["actual_report_name"]==q["actual_adapter"]
    r=q["rows"][0];assert r["name"]==name and tuple(r["source_pixel"])==pixels[i] and len(r["actual_plane_corners"])==4
    assert all(tuple(x[2:])==pixels[i] for x in r["actual_plane_corners"])
    f=src/(name+".png");assert hashlib.sha256(f.read_bytes()).hexdigest()==r["sha256"]
    shutil.copyfile(f,dest/f.name);assert hashlib.sha256((dest/f.name).read_bytes()).hexdigest()==r["sha256"]
    reports.append({k:v for k,v in q.items() if k not in ("rows","actual_fresh_single_case")});rows.append(r)
  assert reports[0]==reports[1]==reports[2]
  result={**reports[0],"rows":rows}
  (dest/"report.json").write_text(json.dumps(result,indent=2)+"\n")
print("ACTUAL_FRESH_9_SCRATCH_PROCESSES preserved; original exact comparator inputs aggregated")
