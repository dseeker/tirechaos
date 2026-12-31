#!/usr/bin/env python3
"""Independent actual add-only yard mix geometry, strict opening and high-power variation."""
from __future__ import annotations
import argparse,json,pathlib,re,subprocess,sys
from verify_irish_extended_natural_run import arm_read
from verify_fragment_contact_sidecar import verify_rows,decode as decode_rows
HEADINGS=(-45,-25,-10,0,10,25,45)
ARMS=("stock","positive","negative")
PREFIX="B0-STARTER-YARD-"
def need(ok,msg):
    if not ok:raise ValueError(msg)
def read_one(p,prefix):
    found=[json.loads(l.split(prefix,1)[1]) for l in p.read_text(errors="replace").splitlines() if l.startswith(prefix)]
    need(len(found)==1,"one actual "+prefix.strip()+" receipt")
    return found[0]
def source_materials(trace,tick,window):
    hits=[]
    for r in trace:
        h=r["data"]
        if r["event"]!="career_hit" or h.get("evidence_type")!="solver_manifold" or not 0<=r["physics_tick"]-tick<=window:continue
        id=h["target"]
        ws=[x for x in trace if x["event"] in ("career_light_carton_impact","irish_yielding_prop_impact","career_moving_prop_impact","career_finite_prop_impact","wildlife_momentum","scenery_contact","terrain_deflection") and x["data"].get("target")==id and abs(x["physics_tick"]-r["physics_tick"])<=1 and x["data"].get("evidence_type",x["data"].get("contact_evidence"))=="solver_manifold"  ]
        need(ws,"actual source solver corroboration "+id)
        direct=[x for x in ws if x["data"].get("direct") is True]
        if not direct:continue
        w=direct[0];q=w["data"];recipe=q.get("kind",q.get("carton_physical_recipe",w["event"]))
        material=q.get("material_role","paper" if w["event"]=="career_light_carton_impact" else w["event"])
        if id.startswith(PREFIX):need(w["event"]=="irish_yielding_prop_impact" and recipe in ("empty_pail","enamel_cup","watering_can") and material in ("metal","plastic"),"actual approved added source physical witness "+id)
        hits.append({"id":id,"time_s":(r["physics_tick"]-tick)/120,"recipe":recipe,"material":material,"actual_source":w["event"]})
    return hits
def read_route(p,arm,prefix,high=False):
    need((p/"exit").read_text().strip()=="0","actual mechanics driver rc")
    d=read_one(p/"run.log",prefix)
    need(d["yard_arm"]==arm and d["failures"]==0 and d["actual_composite_policy"]["valid"],"actual common composite and independent yard policy")
    tr=decode_rows(p/"trace.jsonl");raw=decode_rows(p/"trace.fragment-callback-order.jsonl")
    sc=verify_rows(tr,raw)
    l=[r["data"] for r in tr if r["event"]=="irish_starter_playfield"]
    need(len(l)==1 and l[0]["group_counts"]==[7,6,6,9] and l[0]["total_accepted_count"]==87 and l[0]["fan_group_counts"]==[8,8,8,8,5,5,7,5,5],"actual original 87 independent authored targets untouched")
    source=[r["data"] for r in tr if r["event"]=="irish_starter_yard_mix"]
    ids=d["actual_yard_ids"]
    if arm=="positive":need(len(source)==1 and len(ids)>=8 and len(ids)<=20 and set(ids)=={x["id"] for x in source[0]["accepted"]},"actual source added target identities")
    else:need(not source and not ids,"stock/explicit negative original-only fallback")
    tick=next(r["physics_tick"] for r in tr if r["event"]=="launch")
    hits=source_materials(tr,tick,9000 if high else 1200)
    return d,hits,l[0],sc,tr
def normalized_trace(trace):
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
    return n,bytype
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path);p.add_argument("--require-variety",action="store_true");a=p.parse_args()
    errors=[];reports={};raw={};geo={};longs={};layouts={};short_hits={};high_hits={};parity={};traces={}
    for arm in ARMS:
        b=a.root/arm
        try:
            g=read_one(b/"geometry"/"run.log","IRISH_STARTER_YARD_MIX_READY ")
            need((b/"geometry"/"exit").read_text().strip()=="0" and g["arm"]==arm and g["failures"]==0,"actual independent READY geometry")
            if arm=="positive":need(8<=len(g["actual_added"])<=20 and set(g["actual_recipes"])=={"empty_pail","enamel_cup","watering_can"} and len(g["actual_bands"])>=3 and all(not x["actual_overlaps"] for x in g["actual_added"]),"actual broad real approved sources and shape clearance")
            else:need(not g["actual_added"],"stock/negative geometry original only")
            geo[arm]=g
            verifier=pathlib.Path(__file__).with_name("verify_irish_first_run.py")
            args=[sys.executable,str(verifier),str(b/"short")]
            if arm!="positive":args.append("--diagnostic")
            v=subprocess.run(args,capture_output=True,text=True);q=json.loads(v.stdout)
            need(not q["errors"] and len(q["routes"])==7,"all actual seven short mechanics")
            reports[arm]=q
            for h in HEADINGS:
                d,hits,layout,sc,tr=read_route(b/"short"/f"h{h}",arm,"IRISH_FIRST_RUN_ROUTE ")
                raw[(arm,"short",h)]=d;short_hits[(arm,h)]=hits;layouts[(arm,"short",h)]=layout;traces[(arm,"short",h)]=tr
            for h in (-25,0,25):
                ppath=b/"long"/"positive"/"high"/f"h{h}"
                d,hits,layout,sc,tr=read_route(ppath,arm,"IRISH_EXTENDED_ROUTE ",True)
                raw[(arm,"high",h)]=d;high_hits[(arm,h)]=hits;layouts[(arm,"high",h)]=layout;traces[(arm,"high",h)]=tr
                longs[(arm,h)]=arm_read(ppath,"positive","high",h)
            if arm=="positive":need(v.returncode==0 and q["strict_pass"] and sum(bool(r["physical_hit_times_s"]) and r["physical_hit_times_s"][0]<=4 for r in q["routes"])>=5,"actual unchanged strict opening and stronger5/7 early hit gate RED")
            else:need(v.returncode==0 and q["diagnostic_only"],"actual fallback diagnostic")
        except Exception as e:errors.append(arm+": "+str(e))
    try:
        need(geo["stock"]["actual_original_targets"]==geo["positive"]["actual_original_targets"]==geo["negative"]["actual_original_targets"],"actual original target geometry/IDs changed")
        for power,headings in (("short",HEADINGS),("high",(-25,0,25))):
            for h in headings:
                x,y=raw[("stock",power,h)],raw[("negative",power,h)]
                keys=("observations","ledger","score","state","start_position","save_before","save_after")
                need(all(x[k]==y[k] for k in keys),"actual stock/negative physical and score/save parity")
                if power=="short":need(normalized_trace(traces[("stock",power,h)])==normalized_trace(traces[("negative",power,h)]),"actual stock/negative complete normalized raw short trace parity")
                need(layouts[("stock",power,h)]==layouts[("positive",power,h)]==layouts[("negative",power,h)],"original authored layout changed")
                parity[f"{power}/{h}"]=True
    except Exception as e:errors.append("original and explicit negative parity: "+str(e))
    default=short_hits.get(("positive",0),[])
    varied_default=len({x["material"] for x in default})>=2
    new_hits=[h for (arm,_),rows in list(short_hits.items())+list(high_hits.items()) if arm=="positive" for h in rows if h["id"].startswith(PREFIX)]
    # Separate editorial/actual material diversity from strict mechanics;
    # never relabel an unobserved contact or a repeated carton as variety.
    varied_actual=len({x["recipe"] for x in new_hits})>=2
    result={"actual_strict_mechanics_valid":not errors and len(reports)==3 and len(longs)==9 and len(parity)==10,"actual_default_distinct_materials":varied_default,"actual_added_source_recipe_variety_observed":varied_actual,"actual_default_solver_hits":default,"actual_new_source_solver_hits":new_hits,
        "actual_short_reports":reports,"actual_high_variation":[{"arm":arm,"heading":h,**r} for (arm,h),r in longs.items()],"stock_negative_parity":parity,"errors":errors,"public_release_eligible":False}
    s=json.dumps(result,indent=2,allow_nan=False);print(s)
    if a.output:a.output.write_text(s+"\n")
    return 0 if result["actual_strict_mechanics_valid"] and (not a.require_variety or varied_default and varied_actual) else 1
if __name__=="__main__":sys.exit(main())
