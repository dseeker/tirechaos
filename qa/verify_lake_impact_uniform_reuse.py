#!/usr/bin/env python3
"""Independent exact shader readback and actual source setter-count proof."""
import json,pathlib,sys
D=pathlib.Path(sys.argv[1])
expected={"SwissTarns":(187,748,1496,5,56),"MountainWorld":(194,194,1552,13,112)}
rows=[]
for arm,active in (("stock",False),("positive",True),("negative",False),("saved-off",False)):
 lines=(D/(arm+".log")).read_text().splitlines()
 assert not any("SCRIPT ERROR:" in line or "PARSE ERROR:" in line for line in lines),arm
 actual=[json.loads(line.split("LAKE IMPACT UNIFORM REUSE QA ",1)[1]) for line in lines if line.startswith("LAKE IMPACT UNIFORM REUSE QA ")]
 assert len(actual)==1,arm
 r=actual[0];assert r["requested"]==active and not r["hardware_claim"] and not r["actual_gameplay_claim"]
 assert r["actual_stored_off_key_present"]==(arm=="saved-off") and r["actual_saved"] is False
 assert r["actual_cli_locked"]==(arm in ("positive","negative"))
 assert r["actual_settings_hash_before"]==r["actual_settings_hash_after"]
 assert (r["actual_settings_hash_before"]!="absent")==(arm=="saved-off")
 assert len(r["actual_shader_readback_rows"])==762
 assert len(r["summaries"])==4
 for s in r["summaries"]:
  n,sp,ss,pp,ps=expected[s["owner"]]
  assert s["updates"]==n and s["baseline_packs"]==sp and s["baseline_impact_setters"]==ss
  assert s["audit"]=={"packed_arrays":pp if active else sp,"impact_setters":ps if active else ss,"clock_setters":n*4},(arm,s)
 assert len({(s["owner"],s["shader"]) for s in r["summaries"]})==4
 rows.append(r)
assert all(r["actual_shader_readback_rows"]==rows[0]["actual_shader_readback_rows"] and r["actual_rows_sha"]==rows[0]["actual_rows_sha"] for r in rows)
print(json.dumps({"actual_rows_each":762,"actual_rows_sha":rows[0]["actual_rows_sha"],"stock_packed_arrays":1884,"positive_packed_arrays":36,"stock_impact_setters":6096,"positive_impact_setters":336,"clock_setters_unchanged":3048,"hardware_claim":False,"gameplay_claim":False},sort_keys=True))
