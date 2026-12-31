#!/usr/bin/env python3
"""Independent actual Irish visual-only stream/collision parity gate."""
import json,pathlib,sys
root=pathlib.Path(sys.argv[1]); rev=sys.argv[2]; failures=[]; summary={}
def check(ok,label):
    if not ok: failures.append(label)
    print(("PASS " if ok else "FAIL ")+label)
for mode in ("headless","native"):
    rows={}
    for arm in ("stock","positive","negative"):
        p=root/mode/arm/"receipt.json"
        if not p.exists():failures.append(str(p)+" missing");continue
        row=json.loads(p.read_text());rows[arm]=row
        check(row["source"]==rev and row["arm"]==arm and row["failures"]==0 and row["checks"]>10,f"{mode}/{arm} real exact runtime pass")
    if len(rows)!=3:continue
    s,p,n=(rows[x] for x in ("stock","positive","negative"))
    check(s["visits"]==p["visits"]==n["visits"],mode+" exact actual 2m collision face SHA, tile residency and transform parity over six stream positions")
    check(s["stream"]["fine_spacing_m"]==p["stream"]["fine_spacing_m"]==n["stream"]["fine_spacing_m"]==2,mode+" unchanged physical spacing")
    check(s["stream"]["coarse_spacing_m"]==p["stream"]["coarse_spacing_m"]==n["stream"]["coarse_spacing_m"]==16,mode+" unchanged base profile/outer apron spacing")
    check("irish_visual_lod" not in s["stream"] and "irish_visual_lod" not in n["stream"] and "irish_visual_lod" in p["stream"],mode+" true stock/explicit-negative backend, independent opt-in")
    m=p["stream"].get("irish_visual_lod",{})
    check(m.get("tile_counts_by_spacing")=={"2":10,"4":44} and m.get("base_triangles")==268800 and m.get("base_vertices")==139574,mode+" all54 real planned tiles and exact workload")
    if mode=="native":
        check(all(x["native"] and x["renderer"]=="forward_plus" and "llvmpipe" in x["device"].lower() for x in rows.values()),"actual CPU Vulkan Forward+ renderer")
        check(p["vertices"]==139574 and p["triangles"]==268800 and s["vertices"]==n["vertices"]==6534 and s["triangles"]==n["triangles"]==10800,"actual complete-map visual mesh workload")
        check(m["actual_uploaded_tiles"]==54 and m["actual_build_ms"]>0 and m["actual_peak_tile_ms"]>0,"actual measured native build and upload")
        check(s["wet"]==n["wet"] and [x["visible"] for x in s["wet"]]==[29,42,276,441],"actual stock/negative wet geometry visibility")
        check([x["visible"] for x in p["wet"]]==[117,310,469,4299] and all(x["exact_2m"]==x["count"]==x["visible"] and x["max_height_error"]<.0001 for x in p["wet"]),"actual all wet cutouts preserved by exact 2m visual terrain")
        check(s["seams"]==n["seams"] and all(z["bad"]==0 for z in p["seams"]) and len(p["seams"])==6,"actual visual-only canonical seam strips exact throughout stream")
    else:
        check(m.get("actual_uploaded_tiles")==0,"headless does not masquerade as native visual uploads")
    summary[mode]={"ready_ms":{k:x["ready_ms"] for k,x in rows.items()},"candidate_workload":m,"wet":p["wet"],"candidate_seams":p["seams"]}
result={"source":rev,"strict_pass":not failures,"errors":failures,"groups":summary,"physical_gpu_or_web_export_qualified":False}
(root/"independent-review.json").write_text(json.dumps(result,indent=2))
print(json.dumps(result,indent=2));sys.exit(1 if failures else 0)
