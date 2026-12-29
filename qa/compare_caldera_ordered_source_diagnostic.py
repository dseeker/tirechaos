#!/usr/bin/env python3
"""Independent same-host old/candidate source parity, explicit cross-host deltas.
No tolerance is applied; any nonzero cross-host delta leaves portable exact
qualification false. This is diagnostic only and never authorizes rendering."""
import argparse, base64, hashlib, json, math, pathlib, struct, zlib
MODES=("default","on","negative","geometry","reservoir","missing-base")
SDF=struct.Struct("<iid")
FIELD=struct.Struct("<iiB4f")
COUNTS={"points":53854,"inside":2236,"outside":51618,"emissive":2979}

def sha(x):return hashlib.sha256(x).hexdigest()
def decode_prior(p):
    q=json.loads(p.read_text())
    sb=zlib.decompress(base64.b64decode(q["sdf_zlib_b64"],validate=True))
    fb=zlib.decompress(base64.b64decode(q["field_zlib_b64"],validate=True))
    assert len(sb)==q["sdf_bytes"]==SDF.size*COUNTS["points"] and len(fb)==q["field_bytes"]==FIELD.size*6708
    assert sha(sb)==q["actual_ordered_sdf_f64_sha256"] and sha(fb)==q["actual_ordered_field_f32_sha256"] and q["actual_counts"]==COUNTS
    return q,sb,fb

def actual(p, thermal=False):
    q=json.loads(p.read_text())
    assert all(q[k]==v for k,v in COUNTS.items())
    sd=q["sdf_rows"];fr=q["rows"]
    assert len(sd)==COUNTS["points"] and len(fr)==6708
    sk=[(r["z"],r["x"]) for r in sd];fk=[(r["z"],r["x"],r["pair"]) for r in fr]
    assert sk==sorted(set(sk)) and fk==sorted(set(fk))
    assert all(type(r[k]) is int for r in sd for k in ("x","z"))
    assert all(type(r[k]) is int for r in fr for k in ("x","z","pair"))
    assert all(math.isfinite(r["sdf"]) for r in sd)
    inside={(r["x"],r["z"]) for r in sd if r["sdf"]<0}
    assert len(inside)==COUNTS["inside"]
    assert {(r["x"],r["z"],r["pair"]) for r in fr}=={(x,z,i) for x,z in inside for i in range(3)}
    pairs=[(0.,.035),(3.5,.15),(16.,.9)]
    assert all((r["clock"],r["footprint"])==pairs[r["pair"]] for r in fr)
    sb=b"".join(SDF.pack(r["x"],r["z"],r["sdf"]) for r in sd)
    fields=[]
    for r in fr:
        raw=bytes.fromhex(r["f32_le_hex"]);assert len(raw)==16
        values=struct.unpack("<4f",raw)
        assert all(math.isfinite(v) for v in values)
        # Actual JSON display values must represent the exact same float32 bits.
        assert struct.pack("<4f",*r["values"])==raw
        fields.append(struct.pack("<iiB",r["x"],r["z"],r["pair"])+raw)
    fb=b"".join(fields);assert len(fb)==FIELD.size*6708
    assert sum(struct.unpack_from("<f",x,9)[0]>0 for x in fields)==COUNTS["emissive"]
    assert len(q["legacy_variant_insertion_sha256"])==64
    report=q.get("actual_thermal_source_report")
    if thermal:
        assert report and report["existing_ropy_field_samples_sha256"]==q["legacy_variant_insertion_sha256"]
        assert report["authored_sdf_sample_points"]==COUNTS["points"] and report["inside_points"]==COUNTS["inside"] and report["outside_exact_zero"]==COUNTS["outside"] and report["positive_emission_samples"]==COUNTS["emissive"]
        assert report["all_five_pool_samples"]==[184,506,435,528,366]
        assert report["native_only_uniform"] and report["old_field_and_sdf_read_only"] and report["source_only_no_render"]
    return q,sb,fb

def deltas(prior_sdf,prior_field,actual_sdf,actual_field):
    sd_changes=[];field_changes=[];categories={"sdf_membership":0,"sdf_opaque_skin_minus_point5":0,"sdf_heat_route_minus4point9":0,"sdf_neighbor_dry2":0,"sdf_dry2point5":0,"field_emissive":0,"field_neighbor_positive_point12":0,"field_skin_positive_point22":0}
    old_s=list(SDF.iter_unpack(prior_sdf));new_s=list(SDF.iter_unpack(actual_sdf))
    old_f=list(FIELD.iter_unpack(prior_field));new_f=list(FIELD.iter_unpack(actual_field))
    assert [r[:2] for r in old_s]==[r[:2] for r in new_s],"SDF coordinate registration differs"
    assert [r[:3] for r in old_f]==[r[:3] for r in new_f],"field coordinate/moment registration differs"
    for old,new in zip(old_s,new_s):
        dif=float(new[2])-float(old[2])
        flags={k:(old[2]<limit)!=(new[2]<limit) for k,limit in (("sdf_membership",0.),("sdf_opaque_skin_minus_point5",-.5),("sdf_heat_route_minus4point9",-4.9))}
        flags.update({k:(old[2]>limit)!=(new[2]>limit) for k,limit in (("sdf_neighbor_dry2",2.),("sdf_dry2point5",2.5))})
        for k,v in flags.items():categories[k]+=int(v)
        if SDF.pack(*old)!=SDF.pack(*new):
            sd_changes.append({"x":old[0],"z":old[1],"old":old[2],"actual":new[2],"delta":dif,"threshold_crossings":[k for k,v in flags.items() if v]})
    for old,new in zip(old_f,new_f):
        ds=[b-a for a,b in zip(old[3:],new[3:])]
        flags={k:(old[3]>limit)!=(new[3]>limit) for k,limit in (("field_emissive",0.),("field_neighbor_positive_point12",.12),("field_skin_positive_point22",.22))}
        for k,v in flags.items():categories[k]+=int(v)
        if FIELD.pack(*old)!=FIELD.pack(*new):
            field_changes.append({"x":old[0],"z":old[1],"pair":old[2],"old":old[3:],"actual":new[3:],"deltas":ds,"threshold_crossings":[k for k,v in flags.items() if v]})
    return {"exact":not sd_changes and not field_changes,"sdf_changed_rows":len(sd_changes),"field_changed_rows":len(field_changes),"max_abs_sdf_delta":max((abs(x["delta"]) for x in sd_changes),default=0),"max_abs_field_component_deltas":[max((abs(x["deltas"][i]) for x in field_changes),default=0) for i in range(4)],"threshold_crossing_counts":categories,"all_sdf_deltas":sd_changes,"all_field_deltas":field_changes}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--prior",type=pathlib.Path,required=True)
    p.add_argument("--raw",type=pathlib.Path,required=True)
    p.add_argument("--out",type=pathlib.Path,required=True)
    a=p.parse_args()
    prior,ps,pf=decode_prior(a.prior)
    oq,os,of=actual(a.raw/"original.json")
    report={"scope":"actual CPU source-only comparison; no render approval","prior_legacy_variant_sha256":prior["actual_legacy_variant_insertion_sha256"],"same_host_original_legacy_variant_sha256":oq["legacy_variant_insertion_sha256"],"same_host_original_raw_sha256":{"sdf":sha(os),"field":sha(of)},"cross_host_exact_and_thresholds":deltas(ps,pf,os,of),"modes":{},"errors":[],"render_authorized":False}
    shared=None
    for mode in MODES:
        q,s,f=actual(a.raw/(mode+".json"),thermal=True)
        cand=q["actual_thermal_source_report"]
        exact=(s==os and f==of and q["legacy_variant_insertion_sha256"]==oq["legacy_variant_insertion_sha256"])
        if not exact:
            report["errors"].append(f"{mode}: not byte-exact same host original")
        if cand["enabled"]!=(mode=="on"):
            report["errors"].append(f"{mode}: wrong optional switch state")
        rest=dict(cand);rest.pop("enabled")
        if shared is None: shared=rest
        elif rest!=shared:report["errors"].append(f"{mode}: thermal source model summaries differ")
        report["modes"][mode]={"exact_same_host_original":exact,"field_sha256":sha(f),"sdf_sha256":sha(s),"legacy_variant_sha256":q["legacy_variant_insertion_sha256"],"actual_source_report":cand,"all_same_host_deltas":None if exact else deltas(os,of,s,f)}
    report["exact_same_host_original_across_all_six"]=not report["errors"]
    report["cross_host_exact"]=report["cross_host_exact_and_thresholds"]["exact"]
    a.out.write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
    print(json.dumps({k:report[k] for k in ("exact_same_host_original_across_all_six","cross_host_exact","render_authorized","errors")}))
    # Fail closed on any raw cross-host mismatch. Even a byte-identical result
    # requires separate explicit review; this tool does not launch a renderer.
    raise SystemExit(0 if report["exact_same_host_original_across_all_six"] and report["cross_host_exact"] else 2)

if __name__=="__main__":main()
