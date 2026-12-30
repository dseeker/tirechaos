#!/usr/bin/env python3
"""Independent same-host startup/settings/cache parity (actual raw six arms)."""
import json,pathlib,sys
expected={
 "fresh-write-on":(False,False,False,True,True,True),
 "saved-on-cli-negative":(True,False,True,True,False,False),
 "saved-on-write-off":(True,True,False,False,True,True),
 "saved-off":(False,False,False,False,False,False),
 "saved-off-cli-positive":(False,True,True,False,False,False),
 "saved-off-cli-both":(False,False,True,False,False,False),
}
base=pathlib.Path(sys.argv[1]); rows=[]
for name,values in expected.items():
 lines=(base/(name+".log")).read_text().splitlines()
 assert not any("SCRIPT ERROR:" in line or "PARSE ERROR:" in line for line in lines),name
 actual=[json.loads(line.split("TIRE HEIGHT R8 SETTINGS QA ",1)[1]) for line in lines if line.startswith("TIRE HEIGHT R8 SETTINGS QA ")]
 assert len(actual)==1,name
 r=actual[0];assert r["phase"]==name
 assert tuple(r[k] for k in ("saved_before","active","locked","saved_after","pending","settings_bytes_changed"))==values,name
 assert r["cpu_bytes"]==(5898240 if values[1] else 23592960)
 assert r["source_rgba"]=="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba"
 assert r["red"]=="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
 assert r["cache_same"] is True and r["ordinary_career_unchanged"] is True and r["hardware_claim"] is False
 assert r["actual_checkbox_signal"]==values[5]
 assert ("RESTART REQUIRED" in r["label_after"])==values[4]
 assert ("Locked" in r["label_before"])==values[2]
 assert len(r["mesh_sha"])==64
 rows.append(r)
 assert len({x["mesh_sha"] for x in rows})==1
print(json.dumps({"actual_startups":len(rows),"actual_saved_checkbox_signals":2,"actual_same_host_full640_mesh_sha":rows[0]["mesh_sha"],"actual_cpu_payload_reduction_bytes":17694720,"hardware_claim":False},sort_keys=True))
