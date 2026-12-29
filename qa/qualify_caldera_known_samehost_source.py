#!/usr/bin/env python3
"""Qualify exact observed platform/raw source identity, not a tolerance.
Both historical strict cross-host REDs stay RED. This separate gate uses only
the already observed exact hosted fingerprint and zero semantic crossings.
Any unobserved platform/fingerprint/delta remains RED, no renderer handoff."""
import argparse,hashlib,importlib.util,json,pathlib,re,struct,sys
import os as platform_os

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def load_module(p):
    spec=importlib.util.spec_from_file_location("caldera_ordered_source",p)
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--prior",type=pathlib.Path,required=True)
    p.add_argument("--known",type=pathlib.Path,required=True)
    p.add_argument("--raw",type=pathlib.Path,required=True)
    p.add_argument("--platform",type=pathlib.Path,required=True)
    p.add_argument("--comparator",type=pathlib.Path,required=True)
    p.add_argument("--out",type=pathlib.Path,required=True)
    a=p.parse_args();m=load_module(a.comparator)
    report={"scope":"separate exact same-host source qualification on previously measured known platform/fingerprint; no portable exactness or aesthetic claim","qualified_known_source":False,"cross_host_exact":False,"runtime_mutation":False,"errors":[]}
    def require(v,s):
        if not v:report["errors"].append(s)
    known=json.loads(a.known.read_text());platform=json.loads(a.platform.read_text())
    require(sha(a.known)=="7b36cc162d858210d652c6f5f9b4ee02cfea177fce7391a48493c52681ac0b0c","known actual RED comparison source SHA differs")
    require(platform.get("architecture")=="x86_64" and platform.get("vendor")=="AuthenticAMD" and platform.get("model")=="AMD EPYC 9V45 96-Core Processor","platform not exact previously recorded hosted CPU identity")
    require(platform.get("github_run_id")==platform_os.environ.get("GITHUB_RUN_ID") and platform.get("github_run_attempt")==1 and platform.get("github_sha")==platform_os.environ.get("GITHUB_SHA") and platform.get("github_ref")==platform_os.environ.get("GITHUB_REF") and platform.get("runner_name")==platform_os.environ.get("RUNNER_NAME") and all(platform.get(v) is not None for v in ("family","stepping","cpu_count","cpu_flags","kernel","os_release")),"actual same-run platform provenance absent")
    require(platform.get("godot_version")=="4.8.stable.official.6b1d9928d" and platform.get("godot_executable_sha256")=="282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a","exact verified Godot identity absent")
    require(known["exact_same_host_original_across_all_six"] and not known["cross_host_exact"] and known["errors"]==[] and not known["render_authorized"],"historical known RED facts changed")
    prior,s,f=m.decode_prior(a.prior)
    comparison=json.loads((a.raw/"comparison.json").read_text())
    require((a.raw/"comparator.exit").read_text().strip()=="2" and comparison["exact_same_host_original_across_all_six"] and not comparison["cross_host_exact"] and comparison["errors"]==[] and not comparison["render_authorized"],"current strict original probe must reproduce expected prior RED, not overwrite it")
    original,os,of=m.actual(a.raw/"original.json")
    require(not original["diagnostic_errors"] and original["diagnostic_complete"] and (a.raw/"original.exit").read_text().strip()=="0","actual independent current source incomplete")
    current=json.loads(json.dumps(m.deltas(s,f,os,of),allow_nan=False))
    require(current==known["cross_host_exact_and_thresholds"],"actual cross-host per-point delta list differs from prior measured known exact platform")
    require(os==s and current["sdf_changed_rows"]==0 and current["sdf_missing_rows"]==0 and current["sdf_added_rows"]==0 and current["field_missing_rows"]==0 and current["field_added_rows"]==0 and current["field_changed_rows"]==110,"prior source membership/coordinate equality or exact changed-row count differs")
    require(all(v==0 for v in current["threshold_crossing_counts"].values()),"prior source membership/emission/ROI threshold crossed")
    require(m.sha(os)=="9dcf168e8a03293ebbb645838ac0c249c9c038771fde2ad4fb9dc14ab81cbea3" and m.sha(of)=="322703c535c7945a6169a93ece39b7a73a600a6d17a52bcc0644b248824c2c66" and original.get("legacy_variant_insertion_sha256")=="8c2b91ab8c85f322669d14d47be311e27cb91b8b0210f5e9e564c09e1c4eb33b","unobserved current original raw source fingerprint")
    require(comparison["cross_host_exact_and_thresholds"]==current,"comparison witness and independent recomputation differ")
    raw_hashes={"original":sha(a.raw/"original.json")}
    samehost_modes={}
    for mode in m.MODES:
        q,rs,rf=m.actual(a.raw/(mode+".json"),thermal=True)
        cand=q.get("actual_thermal_source_report")
        exact=rs==os and rf==of and q.get("legacy_variant_insertion_sha256")==original.get("legacy_variant_insertion_sha256") and q["diagnostic_complete"] and not q["diagnostic_errors"]
        require(exact and (a.raw/(mode+".exit")).read_text().strip()=="0",mode+": actual same-host source bytes/exit differ")
        require(cand==known["modes"][mode]["actual_source_report"] and cand["enabled"]==(mode=="on"),mode+": exact previously observed source model/flag differs")
        raw_hashes[mode]=sha(a.raw/(mode+".json"));samehost_modes[mode]=exact
    report.update({"known_prior_comparison_sha256":sha(a.known),"current_strict_comparison_sha256":sha(a.raw/"comparison.json"),"current_strict_comparator_exit":2,"platform":platform,"platform_file_sha256":sha(a.platform),"actual_samehost_original_sdf_sha256":m.sha(os),"actual_samehost_original_field_f32_sha256":m.sha(of),"actual_samehost_original_variant_insertion_sha256":original.get("legacy_variant_insertion_sha256"),"all_source_raw_sha256":raw_hashes,"samehost_exact_modes":samehost_modes,"prior_crosshost_delta_exact":current==known["cross_host_exact_and_thresholds"],"prior_threshold_crossings":current["threshold_crossing_counts"],"qualified_known_source":not report["errors"]})
    a.out.write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
    print(json.dumps({k:report[k] for k in ("qualified_known_source","cross_host_exact","errors")}))
    return 0 if report["qualified_known_source"] else 1
if __name__=="__main__":sys.exit(main())
