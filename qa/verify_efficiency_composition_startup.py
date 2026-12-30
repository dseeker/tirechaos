#!/usr/bin/env python3
"""Independent actual compound native startup flags and source cache witness."""
import json,pathlib,sys
D=pathlib.Path(sys.argv[1])
# R8, lake, pure dedicated Web shadow request, R8 lock, lake lock, stored OFF
E={"stock":(False,False,False,False,False,False),"all-positive":(True,True,True,True,True,False),"all-negative":(False,False,False,True,True,False),"mixed":(True,False,True,True,True,False),"stored-off":(False,False,False,False,False,True)}
for arm,expected in E.items():
 lines=(D/(arm+".log")).read_text().splitlines()
 assert not any("SCRIPT ERROR:" in line or "PARSE ERROR:" in line for line in lines),arm
 rows=[json.loads(line.split("EFFICIENCY COMPOSITION STARTUP QA ",1)[1]) for line in lines if line.startswith("EFFICIENCY COMPOSITION STARTUP QA ")]
 assert len(rows)==1,arm
 r=rows[0]
 assert tuple(r[k] for k in ("actual_r8","actual_lake","pure_dedicated_shadow_policy","actual_r8_locked","actual_lake_locked","actual_saved_off_both"))==expected
 assert r["actual_saved_r8"] is False and r["actual_saved_lake"] is False and r["actual_native_shadow"] is False
 assert r["actual_cpu_bytes"]==(5898240 if expected[0] else 23592960)
 assert r["actual_source_rgba"]=="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba"
 assert r["actual_quality"]==2 and r["actual_physics_hz"]==120 and not r["hardware_claim"] and not r["actual_web_claim"]
 assert r["settings_hash_before"]==r["settings_hash_after"] and (r["settings_hash_before"]!="absent")==expected[-1]
print("ACTUAL NATIVE EFFICIENCY COMPOSITION STARTUP 5/5, independent flags and stored OFF, no native shadow activation")
