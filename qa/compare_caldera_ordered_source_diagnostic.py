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
    errors=[]
    q={};sd=[];fr=[];complete=False
    if p.exists():
        try:
            q=json.loads(p.read_text());sd=q["sdf_rows"];fr=q["rows"];complete=True
        except (ValueError, KeyError) as e:
            errors.append(f"complete source JSON invalid: {e}")
    if not complete:
        partial=p.with_name(p.name+".partial.jsonl")
        q={};sd=[];fr=[]
        errors.append("complete source JSON absent/invalid; only flushed partial rows available")
        if partial.exists():
            for n,line in enumerate(partial.read_text(errors="replace").splitlines(),1):
                try:
                    row=json.loads(line)
                    if row["kind"]=="sdf": sd.append(row["row"])
                    elif row["kind"]=="field": fr.append(row["row"])
                except (ValueError, KeyError) as e:
                    errors.append(f"partial line {n}: {e}")
        else:errors.append("no partial rows")
    sk=[(r["z"],r["x"]) for r in sd];fk=[(r["z"],r["x"],r["pair"]) for r in fr]
    if len(sk)!=len(set(sk)) or len(fk)!=len(set(fk)):
        errors.append("duplicate source coordinates or moments")
    if complete and (sk!=sorted(sk) or fk!=sorted(fk)):
        errors.append("complete rows not explicitly sorted")
    sd=sorted(sd,key=lambda r:(r["z"],r["x"]))
    fr=sorted(fr,key=lambda r:(r["z"],r["x"],r["pair"]))
    assert all(type(r[k]) is int for r in sd for k in ("x","z"))
    assert all(type(r[k]) is int for r in fr for k in ("x","z","pair"))
    assert all(math.isfinite(r["sdf"]) for r in sd)
    inside={(r["x"],r["z"]) for r in sd if r["sdf"]<0}
    actual_field_keys={(r["x"],r["z"],r["pair"]) for r in fr}
    expected_field_keys={(x,z,i) for x,z in inside for i in range(3)}
    if actual_field_keys!=expected_field_keys:
        errors.append("actual field coordinates and actual SDF inside membership disagree")
    pairs=[(0.,.035),(3.5,.15),(16.,.9)]
    assert all(0<=r["pair"]<3 and (r["clock"],r["footprint"])==pairs[r["pair"]] for r in fr)
    sb=b"".join(SDF.pack(r["x"],r["z"],r["sdf"]) for r in sd)
    fields=[]
    for r in fr:
        raw=bytes.fromhex(r["f32_le_hex"]);assert len(raw)==16
        values=struct.unpack("<4f",raw)
        assert all(math.isfinite(v) for v in values)
        assert struct.pack("<4f",*r["values"])==raw
        fields.append(struct.pack("<iiB",r["x"],r["z"],r["pair"])+raw)
    fb=b"".join(fields)
    counts={"points":len(sd),"inside":len(inside),"outside":len(sd)-len(inside),"emissive":sum(struct.unpack_from("<f",x,9)[0]>0 for x in fields)}
    if counts!=COUNTS or len(fr)!=6708:
        errors.append(f"actual source count mismatch: {counts}, field rows={len(fr)}")
    if complete and not all(q[k]==v for k,v in counts.items()):
        errors.append("fixture summary differs from decoded actual counts")
    if complete and (not q.get("expected_counts_ok") or len(q.get("legacy_variant_insertion_sha256",""))!=64):
        errors.append("complete source expected-count guard or Variant digest failed")
    report=q.get("actual_thermal_source_report")
    if thermal and complete:
        if not report or not q.get("prior_guard_ok"):
            errors.append("source assertions or thermal report absent/failed")
        elif report["existing_ropy_field_samples_sha256"]!=q.get("legacy_variant_insertion_sha256") or report["authored_sdf_sample_points"]!=counts["points"] or report["inside_points"]!=counts["inside"] or report["outside_exact_zero"]!=counts["outside"] or report["positive_emission_samples"]!=counts["emissive"] or report["all_five_pool_samples"]!=[184,506,435,528,366] or not (report["native_only_uniform"] and report["old_field_and_sdf_read_only"] and report["source_only_no_render"]):
            errors.append("actual thermal source report not qualified")
    q["decoded_counts"]=counts;q["diagnostic_complete"]=complete;q["diagnostic_errors"]=errors
    return q,sb,fb

def deltas(prior_sdf,prior_field,actual_sdf,actual_field):
    sd_changes=[];field_changes=[];categories={"sdf_membership":0,"sdf_opaque_skin_minus_point5":0,"sdf_heat_route_minus4point9":0,"sdf_neighbor_dry2":0,"sdf_dry2point5":0,"field_emissive":0,"field_neighbor_positive_point12":0,"field_skin_positive_point22":0}
    old_s={r[:2]:r for r in SDF.iter_unpack(prior_sdf)};new_s={r[:2]:r for r in SDF.iter_unpack(actual_sdf)}
    old_f={r[:3]:r for r in FIELD.iter_unpack(prior_field)};new_f={r[:3]:r for r in FIELD.iter_unpack(actual_field)}
    only_prior_sdf=[old_s[k] for k in sorted(old_s.keys()-new_s.keys())]
    only_actual_sdf=[new_s[k] for k in sorted(new_s.keys()-old_s.keys())]
    only_prior_field=[old_f[k] for k in sorted(old_f.keys()-new_f.keys())]
    only_actual_field=[new_f[k] for k in sorted(new_f.keys()-old_f.keys())]
    for key in sorted(old_s.keys()&new_s.keys()):
        old,new=old_s[key],new_s[key]
        dif=float(new[2])-float(old[2])
        flags={k:(old[2]<limit)!=(new[2]<limit) for k,limit in (("sdf_membership",0.),("sdf_opaque_skin_minus_point5",-.5),("sdf_heat_route_minus4point9",-4.9))}
        flags.update({k:(old[2]>limit)!=(new[2]>limit) for k,limit in (("sdf_neighbor_dry2",2.),("sdf_dry2point5",2.5))})
        for k,v in flags.items():categories[k]+=int(v)
        if SDF.pack(*old)!=SDF.pack(*new):
            sd_changes.append({"x":old[0],"z":old[1],"old":old[2],"actual":new[2],"delta":dif,"threshold_crossings":[k for k,v in flags.items() if v]})
    for key in sorted(old_f.keys()&new_f.keys()):
        old,new=old_f[key],new_f[key]
        ds=[b-a for a,b in zip(old[3:],new[3:])]
        flags={k:(old[3]>limit)!=(new[3]>limit) for k,limit in (("field_emissive",0.),("field_neighbor_positive_point12",.12),("field_skin_positive_point22",.22))}
        for k,v in flags.items():categories[k]+=int(v)
        if FIELD.pack(*old)!=FIELD.pack(*new):
            field_changes.append({"x":old[0],"z":old[1],"pair":old[2],"old":old[3:],"actual":new[3:],"deltas":ds,"threshold_crossings":[k for k,v in flags.items() if v]})
    return {"exact":prior_sdf==actual_sdf and prior_field==actual_field,"sdf_missing_rows":len(only_prior_sdf),"sdf_added_rows":len(only_actual_sdf),"field_missing_rows":len(only_prior_field),"field_added_rows":len(only_actual_field),"all_missing_sdf":only_prior_sdf,"all_added_sdf":only_actual_sdf,"all_missing_field":only_prior_field,"all_added_field":only_actual_field,"sdf_changed_rows":len(sd_changes),"field_changed_rows":len(field_changes),"max_abs_sdf_delta":max((abs(x["delta"]) for x in sd_changes),default=0),"max_abs_field_component_deltas":[max((abs(x["deltas"][i]) for x in field_changes),default=0) for i in range(4)],"threshold_crossing_counts":categories,"all_sdf_deltas":sd_changes,"all_field_deltas":field_changes}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--prior",type=pathlib.Path,required=True)
    p.add_argument("--raw",type=pathlib.Path,required=True)
    p.add_argument("--out",type=pathlib.Path,required=True)
    a=p.parse_args()
    prior,ps,pf=decode_prior(a.prior)
    oq,os,of=actual(a.raw/"original.json")
    report={"scope":"actual CPU source-only comparison; no render approval","prior_legacy_variant_sha256":prior["actual_legacy_variant_insertion_sha256"],"same_host_original_legacy_variant_sha256":oq.get("legacy_variant_insertion_sha256"),"same_host_original_raw_sha256":{"sdf":sha(os),"field":sha(of)},"cross_host_exact_and_thresholds":deltas(ps,pf,os,of),"modes":{},"errors":["original: "+e for e in oq["diagnostic_errors"]],"render_authorized":False}
    def actual_exit(mode):
        f=a.raw/(mode+".exit")
        return f.exists() and f.read_text().strip()=="0"
    if not actual_exit("original"):report["errors"].append("original actual process not successful")
    shared=None
    for mode in MODES:
        q,s,f=actual(a.raw/(mode+".json"),thermal=True)
        cand=q.get("actual_thermal_source_report")
        exact=(s==os and f==of and q.get("legacy_variant_insertion_sha256")==oq.get("legacy_variant_insertion_sha256") and q["diagnostic_complete"] and oq["diagnostic_complete"] and not q["diagnostic_errors"] and not oq["diagnostic_errors"])
        if not exact:
            report["errors"].append(f"{mode}: not byte-exact same host original")
        report["errors"] += [f"{mode}: {e}" for e in q["diagnostic_errors"]]
        if not actual_exit(mode):report["errors"].append(f"{mode}: actual process not successful")
        if not cand or cand["enabled"]!=(mode=="on"):
            report["errors"].append(f"{mode}: wrong optional switch state or missing report")
        if cand:
            rest=dict(cand);rest.pop("enabled")
            if shared is None: shared=rest
            elif rest!=shared:report["errors"].append(f"{mode}: thermal source model summaries differ")
        report["modes"][mode]={"exact_same_host_original":exact,"field_sha256":sha(f),"sdf_sha256":sha(s),"legacy_variant_sha256":q.get("legacy_variant_insertion_sha256"),"actual_counts":q["decoded_counts"],"actual_source_report":cand,"all_same_host_deltas":None if exact else deltas(os,of,s,f),"cross_host_deltas_are_original":s==os and f==of,"all_cross_host_deltas":None if s==os and f==of else deltas(ps,pf,s,f)}
    report["exact_same_host_original_across_all_six"]=not report["errors"]
    report["cross_host_exact"]=report["cross_host_exact_and_thresholds"]["exact"]
    a.out.write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
    print(json.dumps({k:report[k] for k in ("exact_same_host_original_across_all_six","cross_host_exact","render_authorized","errors")}))
    # Fail closed on any raw cross-host mismatch. Even a byte-identical result
    # requires separate explicit review; this tool does not launch a renderer.
    raise SystemExit(0 if report["exact_same_host_original_across_all_six"] and report["cross_host_exact"] else 2)

if __name__=="__main__":main()
