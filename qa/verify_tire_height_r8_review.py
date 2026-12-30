import json,pathlib,sys
arms=("stock","positive","negative")
rows={}
for a in arms:
 p=pathlib.Path(sys.argv[1])/f"{a}.log";s=p.read_text()
 lines=[x for x in s.splitlines() if x.startswith("TIRE HEIGHT R8 SOURCE QA ")]
 assert len(lines)==1 and "SCRIPT ERROR:" not in s and "PARSE ERROR:" not in s
 rows[a]=json.loads(lines[0].split("TIRE HEIGHT R8 SOURCE QA ",1)[1])
q=rows["stock"];p=rows["positive"];n=rows["negative"]
assert q==n and p["requested"] and not q["requested"]
for k in q:
 if k not in ("requested","actual_cpu_height_format","actual_cpu_height_payload_bytes"):assert p[k]==q[k],k
assert q["actual_original_format"]==5 and q["actual_cpu_height_format"]==5 and p["actual_cpu_height_format"]==2
assert q["actual_original_dimensions"]==[1536,3840] and q["actual_original_payload_bytes"]==23592960 and p["actual_cpu_height_payload_bytes"]==5898240 and q["actual_cpu_height_payload_bytes"]==23592960
assert q["actual_source_red_sha"]==q["actual_cpu_height_red_sha"]=="834b59b93cad7ff5a33a4353cd47d85e3d5a9cdb2efc7a3b99687e04f907a49a"
assert q["actual_full_mesh_count"]==15 and all(x["rings"]==640 and x["vertices"]>0 and x["indices"]==x["vertices"]*6 for x in q["actual_full_mesh_rows"])
assert q["actual_original_texture_same_instance_material_and_reload"] and q["actual_original_texture_bytes_unchanged"] and q["actual_no_mips"] and not q["hardware_fps_or_gpu_memory_claim"]
print(json.dumps({"actual_three_arm_cpu_red_and_all15_full_mesh_parity":True,"actual_image_payload_stock":23592960,"actual_image_payload_positive":5898240,"actual_cpu_payload_reduction_bytes":17694720,"hardware_fps_or_gpu_memory_claim":False},indent=2))
