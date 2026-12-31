#!/usr/bin/env python3
"""Actual v4 seven-heading route matrix with unchanged legacy strict gates, raw callback preservation and separate woodland RED."""
from __future__ import annotations
import argparse,hashlib,json,pathlib,re,subprocess,sys,math
from verify_fragment_contact_sidecar import verify_rows,decode as decode_rows
HEADINGS=(-45,-25,-10,0,10,25,45)
ARMS=("stock","positive","negative","no_wood")
IDS=("irish_starter_terrain_review","irish_yielding_props_review","irish_starter_playfield","first_career_impact_feedback")
EXPECTED_ORIGINAL=[f"B0-STARTER-{i:02}" for i in [*range(7),11,12,13,14,15,17,*range(20,26),*range(30,39)]]
ENGINE="4.8.stable.official.6b1d9928d"
def unique(pairs):
    out={}
    for k,v in pairs:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def decode(s):
    return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def load(p):return decode(p.read_text())
def need(ok,msg):
    if not ok:raise ValueError(msg)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def firstdiff(a,b,path="$"):
    if type(a)!=type(b):return f"{path}: types {type(a).__name__}/{type(b).__name__}"
    if isinstance(a,dict):
        if a.keys()!=b.keys():return f"{path}: keys differ {sorted(a.keys()^b.keys())}"
        for k in a:
            z=firstdiff(a[k],b[k],path+"."+k)
            if z:return z
    elif isinstance(a,list):
        if len(a)!=len(b):return f"{path}: lengths {len(a)}/{len(b)}"
        for i,(x,y) in enumerate(zip(a,b)):
            z=firstdiff(x,y,f"{path}[{i}]")
            if z:return z
    elif a!=b:return f"{path}: {str(a)[:180]} != {str(b)[:180]}"
    return None
def check_same(a,b,label):
    d=firstdiff(a,b)
    need(d is None,label+(": "+d if d else ""))


COMMON=tuple(["irish_starter_terrain_review","irish_starter_playfield","irish_yielding_props_review","first_career_impact_feedback","irish_starter_hard_clearance","skate_handheld_review","irish_living_meadow","irish_opening_habitat_review","irish_meadow_daylight_review"])
OPTIONAL=tuple(["irish_rolling_meadows","irish_meadow_natural_banks","irish_meadow_render_lod_review","irish_meadow_water_art","irish_lush_pasture","irish_habitat_mosaic","irish_meadow_distance_habitat_review","irish_starter_source_props","irish_starter_flat_cartons","irish_starter_ramp_shoulders","irish_far_geomorphology","irish_broad_field_habitat","irish_pasture_render_detail","irish_meadow_pool_riffle","irish_meadow_wetbed_review","irish_wildlife_pockets","irish_opengrass_renderer","skate_standoff_review","irish_opw_field_relief","irish_dense_habitat_corridors","irish_physical_woodland_corridors"])
FORCE_OFF=tuple(["irish_meadow_afternoon_review","impact_physics_clock_review"])
def check_policy(d,arm):
    q=d["actual_composite_policy"];expected=arm in ("positive","no_wood")
    need(q["arm"]==arm and q["valid"] is True and set(q["all_flags"])==set(COMMON+OPTIONAL+FORCE_OFF),"actual exact v4 full flag witness")
    for id in COMMON+OPTIONAL+FORCE_OFF:
        row=q["all_flags"][id];common=id in COMMON;off=id in FORCE_OFF or (id=="irish_physical_woodland_corridors" and arm=="no_wood")
        want=not off and (common or expected);cli=False if off else (True if common else (None if arm=="stock" else expected))
        need(row["runtime"] is want and row["cli"] is cli and (not want or not row["unavailable"]),"actual policy "+id)
    need(set(q["actual_world"])=={"rolling","natural_banks","far_geomorphology","pool_riffle","opw_field_relief","wetbed","wildlife_pockets","physical_wood","afternoon","physics_clock","safe_ramp_geometry","actual_first_carton_flat"},"actual physical v4 world state")
    for k,value in q["actual_world"].items():
        want=False if k in ("afternoon","physics_clock") else (arm=="positive" if k=="physical_wood" else expected)
        need(value is want,"actual measured world policy "+k)
    need(bool(q["actual_wood_ids"]) is (arm=="positive") and (len(q["actual_wildlife_ids"])>=24) is expected,"actual physical wood and wildlife IDs")
    if expected:need(math.isclose(q["actual_skate_standoff_m"],2.35,abs_tol=1e-8),"actual 2.35m handheld operator standoff")
def read_raw(base,heading,arm):
    path=base/f"h{heading}"
    need((path/"exit").read_text().strip()=="0","actual driver rc")
    log=(path/"run.log").read_text(errors="replace")
    found=[decode(line.split("IRISH_FIRST_RUN_ROUTE ",1)[1]) for line in log.splitlines() if line.startswith("IRISH_FIRST_RUN_ROUTE ")]
    need(len(found)==1,"one actual driver summary")
    d=found[0];need(d["flat_matrix_arm"]==arm and d["heading"]==heading and d["failures"]==0,"actual arm and policy readback")
    expect=arm in ("positive","no_wood")
    check_policy(d,arm)
    need(d["actual_flat_matrix_policy"]=={"actual_rolling":expect,"actual_flat":expect,"rolling_cli":None if arm=="stock" else expect,"flat_cli":None if arm=="stock" else expect},"actual independent rolling and flat startup")
    need(d["save_before"]=="absent","actual isolated fresh save")
    need(not (path/"save-files"/"tirechaos-settings.cfg").exists(),"no unrelated settings save")
    final=path/"save-files"/"descent_career_v2.cfg"
    need((sha(final) if final.exists() else "absent")==d["save_after"],"actual final career save digest")
    need((path/"profile-before-files.txt").read_text().strip()=="","fresh isolated profile had no files")
    trace=[decode(line) for line in (path/"trace.jsonl").read_text().splitlines() if line.strip()]
    need(trace and trace[0]["event"]=="session_start" and trace[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(trace)),"strict raw trace exact boundaries/sequence")
    l=[x for x in trace if x["event"]=="irish_starter_playfield"]
    need(len(l)==1,"actual one static layout build")
    field=l[0]["data"]
    # The existing 28 old accepted targets may not be swapped out for
    # new density. Their exact stable IDs and original group caps remain.
    need(field["group_counts"]==[7,6,6,9] and [x["id"] for x in field["accepted"]]==EXPECTED_ORIGINAL,"actual original 28 preserved")
    fan=field["fan_accepted"]
    need(field["fan_max_count"]==59 and field["fan_candidate_count"]==89 and len(fan)<=59 and field["total_accepted_count"]==28+len(fan),"actual bounded additional fixed field")
    need(sum(field["fan_group_counts"])==len(fan) and all(0<=n<=cap for n,cap in zip(field["fan_group_counts"],[8,8,8,8,5,5,7,5,5])) and len(field["fan_group_counts"])==9,"actual fan pocket counts")
    allids=[x["id"] for x in field["accepted"]+fan]
    need(len(allids)==len(set(allids)) and all(x["id"].startswith("B0-STARTER-FAN-") and (x["group"]>=6 or abs(x["site"][1])>=1.6) for x in fan),"actual distinct extra authored IDs and center aperture")
    side=decode_rows(path/"trace.fragment-callback-order.jsonl")
    report=verify_rows(trace,side)
    need(d["actual_unsafe_handheld_samples"]==0 and d["actual_handheld_samples"]>0,"actual safe handheld samples")
    if arm=="positive" and heading==0:need(d["actual_handheld_samples"]==100 and len(d["observations"])==101,"actual 100 positive default handheld samples")
    return d,trace,side,report

def normalized_trace(trace):
    # Preserve the entire event sequence and all gameplay data. Only exact
    # known wall-time telemetry is omitted, never gameplay times. For
    # engine-generated anonymous collision node names normalize ID suffix
    # by type + first use, preserving a bijection and all occurrence counts.
    names={};bytype={};n=[]
    launch=next(x for x in trace if x["event"]=="launch")["physics_tick"]
    for row in trace:
        d=row["data"].copy();event=row["event"]
        if event in ("regional_upland_layout","regional_upland_stream"):
            for k in ("activation_max_ms","setup_ms"):d.pop(k,None)
        for k in ("body","source_actor"):
            value=d.get(k)
            if not isinstance(value,str):continue
            m=re.fullmatch(r"@([^@]+)@([0-9]+)",value)
            if m:
                typ=m.group(1)
                if value not in names:
                    bytype[typ]=bytype.get(typ,0)+1;names[value]=f"@{typ}@anonymous-{bytype[typ]}"
                d[k]=names[value]
        n.append({"event":event,"relative_physics_tick":row["physics_tick"]-launch,"trial":row["trial"],"data":d})
    return n,bytype,names

def raw_arrival(raw,launch):
    # Preserve exact raw callback identity, original engine tick relative to
    # actual launch, batch boundaries and arrival ordinal. Wall-clock stamps
    # remain in artifact and are verified monotonic, never used as physics.
    return [{"event":r["event"],"tick":r["physics_tick"]-launch,"trial":r["trial"],"data":r["data"],"raw_callback_ordinal":r["raw_callback_ordinal"],"batch_id":r["batch_id"],"raw_batch_ordinal":r["raw_batch_ordinal"]} for r in raw[1:-1]]
def physical_rows(rows):
    return [{k:v for k,v in x.items() if k not in ("director","skate_handheld","camera_sphere_clear","ground_envelope_clear")} for x in rows]
def reversals(rows):
    speed_signs=[];grade_signs=[];responses={"supported_uphill_slow":0,"supported_downhill_acceleration":0,"supported_grade_samples":0}
    for a,b in zip(rows,rows[1:]):
        dv=b["speed_mps"]-a["speed_mps"]
        if abs(dv)>=.2:speed_signs.append(1 if dv>0 else -1)
        if b["supported_body"] and b["physical_grade_along_travel"] is not None:
            grade=b["physical_grade_along_travel"];responses["supported_grade_samples"]+=1
            if abs(grade)>=.015:grade_signs.append(1 if grade>0 else -1)
            if grade>.015 and dv<-.2:responses["supported_uphill_slow"]+=1
            elif grade<-.015 and dv>.2:responses["supported_downhill_acceleration"]+=1
    change=lambda x:sum(a!=b for a,b in zip(x,x[1:]))
    return {"actual_speed_acceleration_sign_reversals":change(speed_signs),"actual_supported_grade_sign_reversals":change(grade_signs),**responses,
            "actual_path_m":rows[-1]["path_m"],"actual_end_position":rows[-1]["position"],"actual_xz_end_position":(rows[-1]["position"][0],rows[-1]["position"][2]),"actual_sample_count":len(rows)}
def legacy_wood_rows(rows):
    fields=("step","solver_s","game_s","position","velocity","speed_mps","hit_count","score","state","scale")
    return [{k:r[k] for k in fields} for r in rows]
def legacy_wood_hits(trace,launch,limit=None):
    return [(r["physics_tick"]-launch,r["data"]["target"],r["data"]["evidence_type"],r["data"]["evidence_ns"]) for r in trace if r["event"]=="career_hit" and (limit is None or r["physics_tick"]-launch<limit)]
def wood_contacts(trace,wood_ids):
    ids=set(wood_ids)
    return [{"event":r["event"],"physics_tick":r["physics_tick"],"data":r["data"]} for r in trace if r["event"] in ("contact","terrain_deflection","scenery_contact") and r["data"].get("body") in ids]
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path,required=True);p.add_argument("--require-manifest",action="store_true");p.add_argument("--qa");p.add_argument("--qa-tree");p.add_argument("--source",default="b4e8191bb84c956b51c0b7fb8e20f8d882f215f5");p.add_argument("--tree",default="59e27cc88d4a386f58ba905ce57b1c75cb716f3f");a=p.parse_args()
    errors=[];strict_wood_errors=[];reports={};raw={};parity={};woods={};manifest=None
    for arm in ARMS:
        b=a.root/("irish-first-run-arm-"+arm)
        try:
            if a.require_manifest:
                need(a.qa and a.qa_tree,"exact QA and QA tree required")
                ident=load(b/"identity.json")
                need(ident["arm"]==arm and ident["runtime"]==a.source and ident["runtime_tree"]==a.tree and ident["qa"]==a.qa and ident["qa_tree"]==a.qa_tree,"actual pinned exact source/QA identity")
                pre=b/"source-pre.json";actual=load(pre)
                need(pre.read_bytes()==(b/"source-post-import.json").read_bytes()==(b/"source-final.json").read_bytes(),"tracked source changed during import or arm")
                need(len(actual)>3000 and len({r["path"] for r in actual})==len(actual) and all(r["expected_git_blob"]==r["actual_git_blob"] for r in actual),"actual full source manifest exact")
                if manifest is None:manifest=pre.read_bytes()
                else:need(manifest==pre.read_bytes(),"cross-arm source manifest changed")
                need((b/"engine-version.txt").read_text().strip()==ENGINE,"actual pinned engine version")
                need("OK" in (b/"editor-archive-sha256.log").read_text() and "OK" in (b/"engine-executable-sha256.log").read_text(),"actual pinned binary/archive receipt")
            cmd=[sys.executable,str(pathlib.Path(__file__).with_name("verify_irish_first_run.py")),str(b/"routes")]
            if arm!="positive":cmd.append("--diagnostic")
            completed=subprocess.run(cmd,capture_output=True,text=True,check=False);result=decode(completed.stdout)
            need(not result["errors"] and len(result["routes"])==7,"all actual seven original strict mechanics receipts")
            for h in HEADINGS:raw[(arm,h)]=read_raw(b/"routes",h,arm)
            reports[arm]={"legacy_original_gate":result,"actual_paths":{str(h):reversals(raw[(arm,h)][0]["observations"]) for h in HEADINGS},"actual_sidecars":{str(h):raw[(arm,h)][3] for h in HEADINGS}}
            if arm=="positive":
                five=sum(bool(r["physical_hit_times_s"]) and r["physical_hit_times_s"][0]<=4 for r in result["routes"])>=5
                reports[arm]["five_of_seven_first_contact_by_4s"]=five
                need(completed.returncode==0 and result["strict_pass"] and not result["diagnostic_only"] and five,"actual original 10 strict positive gates and five/7 early contact")
            else:need(completed.returncode==0 and result["diagnostic_only"],"diagnostic arm actual solver mechanics")
        except Exception as e:errors.append(arm+": "+str(e))
    for h in HEADINGS:
        try:
            s,st,sr,_=raw[("stock",h)];n,nt,nr,_=raw[("negative",h)]
            keys=("profile","default_power_mps","physics_hz","start_position","ledger","score","state","save_before","save_after")
            check_same({k:s[k] for k in keys},{k:n[k] for k in keys},"stock/negative exact actual source launch, ledger, score and save")
            check_same(s["observations"],n["observations"],"stock/negative exact actual sampled physical rows and director")
            stc,sa,sm=normalized_trace(st);ntc,na,nm=normalized_trace(nt)
            check_same(stc,ntc,"stock/negative exact original canonical entire gameplay event sequence")
            check_same(sa,na,"stock/negative exact anonymous collision role bijections")
            check_same(raw_arrival(sr,next(r["physics_tick"] for r in st if r["event"]=="launch")),raw_arrival(nr,next(r["physics_tick"] for r in nt if r["event"]=="launch")),"stock/negative exact original raw arrival order and payload")
            parity[str(h)]={"physical_and_director_exact":True,"canonical_full_trace_exact":True,"raw_order_exact":True,"actual_events":len(stc)}
        except Exception as e:errors.append(f"negative parity {h}: "+str(e))
    for h in HEADINGS:
        try:
            x,xt,xr,_=raw[("positive",h)];y,yt,yr,_=raw[("no_wood",h)]
            encounters=wood_contacts(xt,x["actual_composite_policy"]["actual_wood_ids"])
            left={r["step"]:r for r in x["observations"]};right={r["step"]:r for r in y["observations"]};steps=sorted(left.keys()&right.keys())
            need(bool(steps),"existing actual paired physical rows")
            pos=max(math.dist(left[i]["position"],right[i]["position"]) for i in steps);vel=max(math.dist(left[i]["velocity"],right[i]["velocity"]) for i in steps)
            lx=next(r["physics_tick"] for r in xt if r["event"]=="launch");ly=next(r["physics_tick"] for r in yt if r["event"]=="launch")
            raw_x=raw_arrival(xr,lx);raw_y=raw_arrival(yr,ly);raw_same=raw_x==raw_y
            legacy_keys=("ledger","score","state","start_position","save_after")
            old_exact=legacy_wood_rows(x["observations"])==legacy_wood_rows(y["observations"]) and all(x[k]==y[k] for k in legacy_keys) and legacy_wood_hits(xt,lx)==legacy_wood_hits(yt,ly)
            exact_physical=physical_rows(x["observations"])==physical_rows(y["observations"]) and old_exact
            xc,_,_=normalized_trace(xt);yc,_,_=normalized_trace(yt)
            # A real new direct tree contact may alter the path only AFTER
            # that actual contact. Preserve original exact physical rows,
            # source score/impulse tuples and original raw order before it.
            pre_contact_exact=True;first_tree_tick=None
            if encounters:
                first_tree_tick=min(r["physics_tick"]-lx for r in encounters)
                prex=[r for r in x["observations"] if r["step"]<first_tree_tick];prey=[r for r in y["observations"] if r["step"]<first_tree_tick]
                pre_contact_exact=legacy_wood_rows(prex)==legacy_wood_rows(prey) and physical_rows(prex)==physical_rows(prey) and legacy_wood_hits(xt,lx,first_tree_tick)==legacy_wood_hits(yt,ly,first_tree_tick) and [r for r in raw_x if r["tick"]<first_tree_tick]==[r for r in raw_y if r["tick"]<first_tree_tick]
            passed=pre_contact_exact if encounters else (raw_same and exact_physical)
            woods[str(h)]={"actual_new_tree_encounters":encounters,"no_contact_gate_applies":not bool(encounters),"actual_no_contact_gate_pass":passed if not encounters else None,"first_direct_tree_relative_tick":first_tree_tick,"actual_pre_contact_exact":pre_contact_exact,"original_wood_exact_gate":old_exact,"raw_arrival_exact":raw_same,"sampled_physical_exact":exact_physical,"actual_max_position_m":pos,"actual_max_velocity_mps":vel,"actual_common_sample_count":len(steps),"actual_positive_score":x["score"],"actual_no_wood_score":y["score"],"complete_canonical_sequence_exact":xc==yc}
            if not passed:strict_wood_errors.append(f"pre/direct/no-contact RAW/physical RED {h}: position {pos}, velocity {vel}, raw exact {raw_same}, physical exact {exact_physical}")
        except Exception as e:strict_wood_errors.append(f"wood {h}: "+str(e))
    result={"actual_legacy_gameplay_and_five_early_valid":not errors and len(reports)==4 and len(parity)==7,"actual_no_contact_wood_raw_physics_valid":not strict_wood_errors and len(woods)==7,"actual_reports":reports,"stock_negative_strict_parity":parity,"independent_wood_no_contact_gate":woods,"errors":errors,"wood_strict_errors":strict_wood_errors,"actual_source_manifest_guarded":a.require_manifest and manifest is not None,"public_release_eligible":False}
    result["strict_all_valid"]=result["actual_legacy_gameplay_and_five_early_valid"] and result["actual_no_contact_wood_raw_physics_valid"]
    out=json.dumps(result,indent=2,allow_nan=False);a.output.write_text(out+"\n");print(out)
    return 0 if result["strict_all_valid"] else 1
if __name__=="__main__":sys.exit(main())
