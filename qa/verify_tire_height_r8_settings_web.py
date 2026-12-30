#!/usr/bin/env python3
"""Independent raw actual Web Settings/cache/persistence verification."""
import json,math,pathlib,sys
D=pathlib.Path(sys.argv[1])
E=[("fresh-write-on",False,False,False,True),("saved-on-cli-negative",True,False,True,None),("saved-on-write-off",True,True,False,False),("saved-off",False,False,False,None),("saved-off-cli-positive",False,True,True,None),("saved-off-cli-both",False,False,True,None)]
rows=[]
for phase,saved,active,locked,write in E:
 r=json.loads((D/(phase+".json")).read_text());assert r["phase"]==phase and not r["errors"]
 b,a=r["before"],r["after"];assert b and a and r["last_state"]["q"]
 for q in (b,a):
  assert q["actual_web"] is True and q["renderer"]=="gl_compatibility" and q["driver"] and q["full_quality"] is True and q["quality_index"]==2 and q["quality_scale"]==1 and q["hardware_claim"] is False
  assert q["cache"]["cache_same"] and q["cache"]["other_settings_career_unchanged"] and q["cache"]["cpu_bytes"]==(5898240 if active else 23592960)
  assert q["cache"]["source_rgba"]=="0d20abefcc2cda615234db5ce2bb0a3f4e1992d2f94a26f3f2933e9c8f5de6ba" and q["cache"]["red"]=="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
  assert q["startup"]["saved"]==saved and q["startup"]["runtime_effective"]==active and q["startup"]["cli_locked"]==locked and q["status"]["runtime_effective"]==active
 assert not b["status"]["pending_restart"] and b["status"]==b["startup"]
 want=saved if write is None else write
 assert a["status"]["saved"]==want and a["status"]["pending_restart"]==(write is not None)
 assert a["cache"]==b["cache"] and a["ordinary_values"]==b["ordinary_values"] and a["career_hash"]==b["career_hash"]
 assert (a["config_hash"]==b["config_hash"])==(write is None)
 if phase=="fresh-write-on":assert not b["config_key_present"] and b["journal_key"] is None
 else:assert b["config_key_present"] and b["config_key"]==saved and b["journal_key"]==saved and b["persistence"]["config_matches_preferences"] and b["persistence"]["browser_journal_saved"]
 assert a["config_key_present"] and a["config_key"]==want and a["journal_key"]==want and a["persistence"]["config_matches_preferences"] and a["persistence"]["browser_journal_saved"]
 assert a["journal_revision"]==a["persistence"]["revision"]
 assert a["targets"]["r8"]["disabled"]==locked
 if locked:assert "Locked" in a["toggle_label"]
 if write is not None:assert "RESTART REQUIRED" in a["toggle_label"]
 clicks=[i for i in r["actions"] if "mapping" in i]
 assert [i["target"] for i in clicks[:2]]==["settings","experimental"]
 assert sum(i["target"]=="r8" for i in clicks)==int(locked or write is not None)
 for i in clicks:
  m=i["mapping"];dom=[x for x in i["trusted_dom"] if x["trusted"] and x["pointerType"]=="mouse" and math.dist(x["xy"],m["css"])<=2.0]
  engine=[x for x in i["actual_engine"] if x["button"]==1 and math.dist(x["xy"],m["logical"])<=3.0]
  assert [x["type"] for x in dom]==["pointerdown","pointerup"] and len(engine)>=2 and engine[0]["pressed"] and not engine[-1]["pressed"]
 rows.append(r)
assert len({r["before"]["cache"]["mesh_sha"] for r in rows})==1
for prev,next_ in zip(rows,rows[1:]):
 a,b=prev["after"],next_["before"]
 # Existing settings load may legitimately replay newer write-ahead journal
 # then save a new ConfigFile revision; prove exact same preference and +1.
 if b["persistence"]["browser_journal_recovered"]:
  assert b["journal_revision"]==a["journal_revision"]+1 and b["config_key"]==a["config_key"]
 else:
  assert a["config_hash"]==b["config_hash"] and a["journal_revision"]==b["journal_revision"]
print(json.dumps({"actual_web_startups":6,"trusted_actual_checkbox_writes":2,"actual_same_full640_mesh":rows[0]["before"]["cache"]["mesh_sha"],"cpu_payload_reduction_bytes":17694720,"hardware_claim":False,"touch_claim":False},sort_keys=True))
