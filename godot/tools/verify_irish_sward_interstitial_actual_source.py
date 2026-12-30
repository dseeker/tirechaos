#!/usr/bin/env python3
"""Actual native supplemental grass source resources and exact original solver."""
import json
import sys
from pathlib import Path

root=Path(sys.argv[1]); rev=sys.argv[2]
arms=("complementary","interstitial","interstitial-negative")
original_mask={
    40:"32507bf2a05659fc95b18e270b392de2b7a244ae5174cb57a7f61dcfdcd9961a",
    80:"0002a50786f5aa31035ceb67279cc7b99381b0dba9ad4a0ceef4de5e671cc3f8",
    120:"3e115cebe3ccf9998a58aece64482e2b700a5c6d9edb8fb25146724913085741",
}
out={};fail=[]


def check(ok,label):
    if not ok:fail.append(label)


for arm in arms:
    route=root/arm/"route.json"
    if not route.is_file():
        fail.append(f"{arm} missing actual report")
        continue
    q=json.loads(route.read_text());out[arm]=q
    check(q["revision"]==rev and q["arm"]==arm and q["failures"]==0 and q["checks"]>0,f"{arm} all actual source checks")
    check(q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and q["display"]!="headless" and q["render_loop_disabled"] and not q["native_raster_claim"],f"{arm} actual native resource/no raster context")
    check(len(q["rows"])==120 and [r["tick"] for r in q["rows"]]==list(range(1,121)),f"{arm} full physical source rows")
    check(q["stable_stream"] and q["common_changed"]==0 and q["dense_common_changed"]==0,f"{arm} actual stable parent and supplemental root hashes")
    check([s["tick"] for s in q["samples"]]==[40,80,120],f"{arm} original sample times")
    for s in q["samples"]:
        tick=s["tick"];tag=f"{arm}/{tick}"
        check(s["mask_native_exact"] and s["mask_sha256"]==original_mask.get(tick),f"{tag} exact previous native complementary R8 bytes")
        d=s["dense"]
        if arm=="interstitial":
            check(d["valid"] and d["root_errors"]==d["parent_errors"]==d["resource_errors"]==0 and d["shared_source_and_pressure"],f"{tag} actual native buffer/parent and same physical atlas source")
            snap=d["snapshot"];check(snap["actual_shared_source"] and snap["source_errors"]==snap["refused"]==0 and d["actual_roots"]==snap["roots"]>0 and snap["roots"]<=89856 and snap["resident_cells"]<=52 and snap["triangles"]==snap["roots"]*21<=1886976,f"{tag} actual bounded source geometry")
            check(snap["leaves"]==snap["roots"]*3 and len(snap["root_hashes"])==snap["resident_cells"]==len(snap["parent_root_hashes"]),f"{tag} actual source root identity")
            check(all(s["original_sward"]["root_hashes"].get(k)==v for k,v in snap["parent_root_hashes"].items()),f"{tag} actual parent hashes remain unchanged")
            check(len(d["actual_buffer_hash"])==64,f"{tag} actual buffer byte proof")
            for w in d["witnesses"]:
                check(w["distance"]<4.8 and w["actual_uploaded_pressure"]>.05,f"{tag} true supplemental root pressure sample")
        else:check(not d and q["max_actual_uploaded_dense_pressure"]==0,f"{tag} no supplemental allocation or claim")
    if arm=="interstitial":
        check(q["max_actual_uploaded_dense_pressure"]>.05 and q["max_actual_visible_dense_pressure"]>.05 and any(s["dense"]["visible_pressure_roots"]>0 for s in q["samples"]),f"{arm} actual visible-range projected uploaded tire contact on supplemental root")
        for s in q["samples"]:
            witness=s["dense"]["strongest_visible_witness"]
            if witness:check(witness["visible_projection"] and witness["distance"]<4.8 and witness["actual_uploaded_pressure"]>.05 and all(.05<=x<=.95 for x in witness["uv"]),f"{arm}/{s['tick']} actual strongest visible pressure root")
if len(out)==3:
    a,b,c=[out[x] for x in arms]
    check(a["rows"]==b["rows"]==c["rows"],"full original exact physical rows")
    for q in (b,c):
        for aa,bb in zip(a["samples"],q["samples"],strict=True):
            check(aa["original_sward"]==bb["original_sward"],"exact original pressure atlas, base root and complementary mask/residency")
            check(aa["mask_sha256"]==bb["mask_sha256"],"exact original complementary source image")
else:fail.append("all three actual native source arms required")
result={"source":rev,"actual_native_source_pass":not fail,"native_raster_claim":False,"editorial_accepted":False,"arms":{arm:{"checks":q["checks"],"failures":q["failures"],"rows":len(q["rows"]),"max_actual_uploaded_dense_pressure":q["max_actual_uploaded_dense_pressure"],"samples":[{"tick":s["tick"],"original_mask":s["mask_sha256"],"dense":s["dense"]} for s in q["samples"]]} for arm,q in out.items()},"failures":fail}
(root/"independent-source-review.json").write_text(json.dumps(result,indent=2)+"\n")
print(json.dumps(result))
assert not fail,fail
