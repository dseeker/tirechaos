#!/usr/bin/env python3
"""Independent full composite first-run + long-route and safe-ramp QA. No native raster claim."""
from __future__ import annotations
import argparse,hashlib,json,pathlib,re,subprocess,sys
HEADINGS=(-45,-25,-10,0,10,25,45)
ARMS=("stock","positive","negative")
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

COMMON=("irish_starter_terrain_review","irish_starter_playfield","irish_yielding_props_review","first_career_impact_feedback","irish_starter_hard_clearance","skate_handheld_review","irish_living_meadow","irish_opening_habitat_review","irish_meadow_daylight_review")
OPTIONAL=("irish_rolling_meadows","irish_meadow_natural_banks","irish_meadow_render_lod_review","irish_meadow_water_art","irish_lush_pasture","irish_habitat_mosaic","irish_meadow_distance_habitat_review","irish_starter_source_props","irish_starter_flat_cartons","irish_starter_ramp_shoulders","irish_far_geomorphology","irish_broad_field_habitat","irish_pasture_render_detail","irish_meadow_afternoon_review")
def check_policy(d,arm):
    q=d["actual_composite_policy"];expected=arm=="positive"
    need(q["arm"]==arm and q["valid"] is True and set(q["all_flags"])==set(COMMON+OPTIONAL),"actual full composite flag witness")
    for id in COMMON+OPTIONAL:
        row=q["all_flags"][id];common=id in COMMON
        want=common or expected;cli=True if common else (None if arm=="stock" else expected)
        need(row["runtime"] is want and row["cli"] is cli and (not want or not row["unavailable"]),"actual policy "+id)
    need(set(q["actual_world"])=={"rolling","natural_banks","far_geomorphology","afternoon","safe_ramp_geometry","actual_first_carton_flat"} and all(v is expected for v in q["actual_world"].values()),"actual composite world state")
def read_receipt(path,prefix):
    found=[decode(line.split(prefix,1)[1]) for line in path.read_text(errors="replace").splitlines() if line.startswith(prefix)]
    need(len(found)==1,"one actual "+prefix.strip()+" receipt")
    return found[0]
def check_saved(path,d):
    need(d["save_before"]=="absent" and (path/"profile-before-files.txt").read_text().strip()=="","actual fresh profile")
    need(not (path/"save-files"/"tirechaos-settings.cfg").exists(),"no unrelated settings save")
    save=path/"save-files"/"descent_career_v2.cfg"
    need((sha(save) if save.exists() else "absent")==d["save_after"],"actual final career save digest")
def geometry_read(path,arm):
    need((path/"exit").read_text().strip()=="0","actual READY physical geometry exit")
    g=read_receipt(path/"run.log","IRISH_RAMP_SHOULDER_READY ")
    expected=arm=="positive"
    need(g["arm"]==arm and g["expected"] is expected and g["failures"]==0 and len(g["rings"])==8,"actual READY geometry and eight original ring gates")
    check_policy(g,arm)
    c=g["original_carton"]
    need(c["id"]=="B0-SITE-05" and c["kind"]==0 and c["body"]=="MovableCarton" and len(c["shape_points"])==1,"actual original authored carton identity")
    need(c["recipe"]==("starter_flat_pack" if expected else "standard_carton") and abs(c["mass"]-(.08 if expected else .18))<.001,"actual intended independent carton mass")
    if expected:
        r=g["receipt"];need(r["actual_triangles"]>0 and r["physical_face_sha256"]==r["visual_face_sha256"] and r["actual_min_top_normal_y"]>=.78 and r["actual_lip_gap_m"]<=.02 and r["actual_ray_attempts"]>=6 and r["actual_ray_attempts"]==r["actual_ray_matches"] and r["body_shape_count"]==2,"actual safe physical seated ramp, no unrendered walls")
        fp=r["actual_footprint"];need(fp["actual_target_shapes_examined"]>0 and fp["actual_animal_shapes_examined"]>0 and not fp["missing_actual_shape_geometry"] and not fp["possible_vertical_target_overlap"] and not fp["actual_ring_plane_disc_overlap"],"actual safe footprint for physical targets, animals, rings")
        if c["reseat"]:need(c["reseat"]["moved"] and c["reseat"]["id"]==c["id"] and c["reseat"]["new"]==c["position"] and abs(c["seat_offset_m"]-c["reseat"]["seat_offset_m"])<.001,"actual clearance-only retained carton reseat")
    else:need(not g["receipt"] and not c["reseat"],"stock negative original central-only ramp and original carton")
    return g
def read_raw(base,heading,arm):
    path=base/f"h{heading}"
    need((path/"exit").read_text().strip()=="0","actual driver rc")
    log=(path/"run.log").read_text(errors="replace")
    found=[decode(line.split("IRISH_FIRST_RUN_ROUTE ",1)[1]) for line in log.splitlines() if line.startswith("IRISH_FIRST_RUN_ROUTE ")]
    need(len(found)==1,"one actual driver summary")
    d=found[0];need(d["flat_matrix_arm"]==arm and d["heading"]==heading and d["failures"]==0,"actual arm and policy readback")
    expect=arm=="positive"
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
    return d,trace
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
def main():
    p=argparse.ArgumentParser()
    p.add_argument("artifact_root",type=pathlib.Path);p.add_argument("--runtime",required=True);p.add_argument("--runtime-tree",required=True)
    p.add_argument("--qa",required=True);p.add_argument("--qa-tree",required=True);p.add_argument("--workflow",required=True);p.add_argument("--run-id",required=True);p.add_argument("--output",type=pathlib.Path,required=True)
    a=p.parse_args();errors=[];reports={};raw={};man=None;manifest_hash=None;geometries={};long_results={};long_raw={};sidecars={};extra_gates={};long_parity={}
    for arm in ARMS:
        try:
            b=a.artifact_root/("irish-first-run-arm-"+arm)
            ident=load(b/"identity.json")
            need(ident["arm"]==arm and ident["run"]==a.run_id and ident["runtime"]==a.runtime and ident["runtime_tree"]==a.runtime_tree and ident["qa"]==a.qa and ident["qa_tree"]==a.qa_tree and ident["workflow"]==a.workflow and ident["attempt"]=="1","actual exact workflow source identity")
            pre=b/"source-pre.json";final=b/"source-final.json";actual=load(pre)
            need(pre.read_bytes()==(b/"source-post-import.json").read_bytes()==final.read_bytes(),"tracked source changed during import or arm")
            need(len(actual)>3000 and len({r["path"] for r in actual})==len(actual) and all(r["expected_git_blob"]==r["actual_git_blob"] for r in actual),"actual full source manifest exact")
            if man is None:man=pre.read_bytes();manifest_hash=sha(pre)
            else:need(man==pre.read_bytes(),"cross-arm source manifest changed")
            need((b/"engine-version.txt").read_text().strip()==ENGINE,"actual pinned editor version")
            need("OK" in (b/"editor-archive-sha256.log").read_text() and "OK" in (b/"engine-executable-sha256.log").read_text(),"actual pinned binary/archive receipt")
            # Independently rerun the exact parent root verifier on every
            # raw matrix arm; diagnostic stock/negative must have all seven
            # clean mechanics even though positive-only gates are RED.
            cmd=[sys.executable,str(pathlib.Path(__file__).with_name("verify_irish_first_run.py")),str(b/"routes")]
            if arm!="positive":cmd.append("--diagnostic")
            completed=subprocess.run(cmd,capture_output=True,text=True,check=False)
            result=decode(completed.stdout)
            same=load(b/"route-report.json")
            check_same(result,same,"independent root verifier replay")
            need(completed.returncode==int((b/"verify-exit.txt").read_text().strip()),"actual verifier returncode mismatch")
            need(not result["errors"] and len(result["routes"])==7,"actual clean seven mechanics routes")
            for h in HEADINGS:raw[(arm,h)]=read_raw(b/"routes",h,arm)
            reports[arm]={"root_verifier":result,"actual_source_manifest_sha256":sha(pre),"actual_route_count":7,"actual_profile_isolated":True}
            geometries[arm]=geometry_read(b/"geometry",arm)
            # All three extended legal route receipts; preserve actual ground
            # rays, signed grade, score/physical contact and observed water.
            longcmd=[sys.executable,str(pathlib.Path(__file__).with_name("verify_irish_extended_natural_run.py")),str(b/"long"),"--arms",arm,"--powers","default"]
            longdone=subprocess.run(longcmd,capture_output=True,text=True,check=False)
            lng=decode(longdone.stdout);check_same(lng,load(b/"long-report.json"),"independent long report replay")
            need(longdone.returncode==int((b/"long-verify-exit.txt").read_text().strip())==0 and lng["actual_mechanics_valid"] and len(lng["routes"])==3 and not lng["errors"],"actual 75s-cap three-route mechanics")
            for h in (-25,0,25):
                dpath=b/"long"/arm/"default"/f"h{h}"
                receipt=read_receipt(dpath/"run.log","IRISH_EXTENDED_ROUTE ")
                check_policy(receipt,arm);check_saved(dpath,receipt)
                need(receipt["ramp_arm"]==arm and receipt["actual_shoulder"] is (arm=="positive") and receipt["chosen_power_mps"]==12,"actual legal long route and real ramp policy")
                long_raw[(arm,h)]=receipt
            long_results[arm]=lng
            scmd=[sys.executable,str(pathlib.Path(__file__).with_name("verify_fragment_contact_sidecar.py")),str(b)]
            sd=subprocess.run(scmd,capture_output=True,text=True,check=False)
            sc=decode(sd.stdout);check_same(sc,load(b/"sidecar-report.json"),"independent raw callback receipt replay")
            need(sd.returncode==0 and sc["actual_sidecar_preservation_valid"] and len(sc["actual_routes"])==11 and not sc["errors"],"all seven short, three long and one READY complete raw callback sidecars")
            sidecars[arm]=sc
            if arm=="positive":
                extra_gates["five_of_seven_first_contact_by_4s"]=sum(bool(r["physical_hit_times_s"]) and r["physical_hit_times_s"][0]<=4 for r in result["routes"])>=5
                extra_gates["three_long_routes_beyond_x34"]=all(r["max_x_m"]>=34 for r in lng["routes"])
                extra_gates["natural_long_roller_coaster"]=lng["actual_roller_coaster_with_clean_speed_response_observed"]
                need(completed.returncode==0 and result["strict_pass"] and not result["diagnostic_only"],"strict independent positive experience gate RED; additional gates "+str(extra_gates))
                need(all(extra_gates.values()),"composite stronger opening action/long rolling gate RED "+str(extra_gates))
            else:need(completed.returncode==0 and result["diagnostic_only"],"actual stock/negative diagnostic mechanics")
        except Exception as e:errors.append(arm+": "+str(e))
    parity={}
    for h in HEADINGS:
        try:
            s,st=raw[("stock",h)];n,nt=raw[("negative",h)]
            keys=("profile","default_power_mps","physics_hz","start_position","ledger","score","state","save_before","save_after")
            check_same({k:s[k] for k in keys},{k:n[k] for k in keys},"stock/negative exact actual source launch, ledger, score and save")
            sp=[{k:v for k,v in x.items() if k!="director"} for x in s["observations"]]
            np=[{k:v for k,v in x.items() if k!="director"} for x in n["observations"]]
            check_same(sp,np,"stock/negative exact actual sampled physical rows")
            check_same([x["director"] for x in s["observations"]],[x["director"] for x in n["observations"]],"stock/negative exact original director camera")
            stc,sa,sm=normalized_trace(st);ntc,na,nm=normalized_trace(nt)
            check_same(stc,ntc,"stock/negative exact normalized entire gameplay event sequence")
            check_same(sa,na,"stock/negative anonymous collision role bijections")
            parity[str(h)]={"actual_sample_count":len(sp),"actual_trace_event_count":len(stc),"actual_physics_exact":True,"actual_director_exact":True,"actual_event_sequence_exact":True,"actual_save_exact":True,"anonymous_collision_bijection":{"stock":sm,"negative":nm}}
        except Exception as e:errors.append(f"negative parity {h}: "+str(e))
    try:
        # Positive whole-world geometry is intentionally different; only
        # exact stock and explicit-negative fallback must match the old seat.
        for key in ("central","rings","original_carton"):
            check_same(geometries["stock"][key],geometries["negative"][key],"stock/negative actual original "+key)
        for h in (-25,0,25):
            x,y=long_raw[("stock",h)],long_raw[("negative",h)]
            keys=("observations","ledger","score","state","start_position","save_before","save_after","radius_m","mass_kg")
            check_same({k:x[k] for k in keys},{k:y[k] for k in keys},"stock/negative actual longer route motion, grade, water, score and save")
            long_parity[str(h)]={"actual_sample_count":len(x["observations"]),"actual_physics_exact":True,"actual_save_exact":True}
    except Exception as e:errors.append("long/geometry parity: "+str(e))
    result={"acceptance":not errors and len(reports)==3 and len(parity)==7 and len(long_results)==3 and len(long_parity)==3 and len(sidecars)==3 and len(geometries)==3 and bool(extra_gates) and all(extra_gates.values()),"actual_reports":reports,"stock_negative_parity":parity,"actual_long_stock_negative_parity":long_parity,"actual_long_reports":long_results,"actual_geometry":geometries,"actual_raw_callback_sidecars":sidecars,"additional_composite_gates":extra_gates,"actual_full_source_manifest_sha256":manifest_hash,"normalized_wall_fields":["trace.monotonic_usec","regional_upland_layout.setup_ms","regional_upland_layout.activation_max_ms","regional_upland_stream.setup_ms","regional_upland_stream.activation_max_ms"],"native_raster_proven":False,"public_media_eligible":False,"errors":errors}
    text=json.dumps(result,indent=2,allow_nan=False);a.output.write_text(text+"\n");print(text)
    return 0 if result["acceptance"] else 1
if __name__=="__main__":sys.exit(main())
