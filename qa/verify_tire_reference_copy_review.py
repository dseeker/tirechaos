import json,pathlib,sys
arms=("stock","positive","negative")
rows={}
for a in arms:
 p=pathlib.Path(sys.argv[1])/f"{a}.log"
 lines=[x for x in p.read_text().splitlines() if x.startswith("TIRE REFERENCE COPY SOURCE QA ")]
 assert len(lines)==1 and "SCRIPT ERROR:" not in p.read_text()
 rows[a]=json.loads(lines[0].split("TIRE REFERENCE COPY SOURCE QA ",1)[1])
s=rows["stock"];p=rows["positive"];n=rows["negative"]
assert s==n and p["requested"] and not s["requested"]
for k in s:
 if k not in ("requested","source_implied_lookup_record_deep_copies"):assert p[k]==s[k],k
assert s["actual_source_count"]==15 and s["actual_lookup_calls"]==377 and s["actual_matched_lookup_calls"]==375 and s["actual_unknown_lookup_calls"]==2
assert s["source_implied_lookup_record_deep_copies"]==5655 and p["source_implied_lookup_record_deep_copies"]==375
assert s["mutation_isolation"] and s["public_reference_copy_unchanged"] and not s["hardware_allocation_bytes_or_fps_claim"]
print(json.dumps({"actual_three_arm_api_output_parity":True,"lookup_source_record_copy_count_stock":5655,"lookup_source_record_copy_count_positive":375,"copy_count_reduction":5280,"actual_hardware_fps_claim":False},indent=2))
