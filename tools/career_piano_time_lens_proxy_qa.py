#!/usr/bin/env python3
"""Independent exact common camera optics gate for actual isolated proxy witness."""
import argparse,hashlib,json,math,pathlib
from fractions import Fraction
def film_time(t):
    if t<Fraction(16,100):
        u=t/Fraction(16,100)
        return t-Fraction(7,10)*Fraction(16,100)*(u**3-u**4/2)
    result=t-Fraction(7,10)*(t-Fraction(8,100))
    if t>Fraction(295,100):
        u=(t-Fraction(295,100))/Fraction(105,100)
        result+=Fraction(7,10)*Fraction(105,100)*(u**3-u**4/2)
    return result
def main():
    p=argparse.ArgumentParser()
    p.add_argument("actual_source_record",type=pathlib.Path)
    p.add_argument("actual_proxy_witness",type=pathlib.Path)
    p.add_argument("out",type=pathlib.Path)
    a=p.parse_args()
    source=a.actual_source_record.read_bytes();raw=a.actual_proxy_witness.read_bytes()
    source_sha=hashlib.sha256(source).hexdigest();r=json.loads(source);w=json.loads(raw)
    failures=[]
    def expect(cond,label):
        if not cond:failures.append(label)
    expect(source_sha==w.get("source_record_sha256")=="c2f77345a8ceb2d601ff541a2463847106ad6dfcca180f88a044163680345214","actual exact immutable prior contact source")
    expect(r["failures"]==0 and len(r["window"])==241 and w.get("failures")==0,"actual record and camera fixture gates")
    expect(w.get("diagnostic_only") is True and all(w.get(k) is False for k in ("original_cinematic_gate_qualified","live_gameplay_qualified","full_handoff_qualified","raster_qualified")),"diagnostic limitation explicit")
    expect(w.get("actual_source_before")==w.get("actual_source_after"),"exact live source snapshot unchanged")
    expect(w.get("geometry")==r.get("geometry"),"actual source mesh arrays and shape geometry exact recorded")
    expect(w.get("save_before")==w.get("save_after")=="missing" and w.get("settings_sha256")==r.get("settings_sha256"),"read-only actual save/settings")
    rows={};metrics={}
    for fps in (30,60,120):
        arm=w["results"][str(fps)];rr=arm["rows"];rows[fps]=rr
        expect(arm["fps_schedule"]==fps and arm["actual_internal_steps"]==481 and len(rr)==4*fps+1,"actual fixed director step count")
        expect(arm["mesh_identity"] and arm["source_visual_count"]==30 and arm["separate_world"] and arm["began"] and arm["finite_actual"],"actual mesh/world/live camera identity")
        world=arm.get("world_receipt",{})
        active=world.get("active_world_id")
        expect(world.get("own_world") is True and world.get("distinct_resources") is True and active not in ("null",None,"0") and world.get("source_world_id") not in ("null",None,"0",active) and all(world.get(k)==active for k in ("camera_world_id","tire_world_id","piano_world_id")),"actual effective isolated world all nodes")
        for kind in ("space","scenario"):
            src=world.get("source_"+kind+"_rid");dst=world.get("active_"+kind+"_rid")
            expect(src not in ("null",None,"0") and dst not in ("null",None,"0",src),"actual distinct valid "+kind+" RID")
        paired=both=0
        for i,row in enumerate(rr):
            t=Fraction(i,fps);sample=film_time(t)*120
            lo=sample.numerator//sample.denominator;hi=math.ceil(sample)
            expect(row["internal"]==i*120//fps and row["source_lo"]==lo and row["source_hi"]==hi and abs(row["fraction"]-float(sample-lo))<1e-8,"exact intended source sample indices and weight")
            expect(all(len(v)==4 and all(math.isfinite(x) for x in v) for v in row["projection"]) and math.isfinite(row["fov"]),"actual engine finite projection")
            expect(abs(row["fov"]-row["optics"]["fov"])<1e-4,"actual camera FOV equals physical lens output")
            expect(abs(row["optics"]["ev100"]-row["optics"]["stage_ev100"])<1e-4,"actual lens preserves stage EV")
            if row["director"]["paired"]:
                paired+=1;both+=int(row["tire_framed"] and row["piano_framed"])
        expect(paired==arm["paired_count"] and both==arm["both_framed_count"],"raw actual frustum counts")
        metrics[str(fps)]={"paired":paired,"both_framed":both,"fov_min":min(x["fov"] for x in rr),"fov_max":max(x["fov"] for x in rr),"focal_min_mm":min(x["optics"]["focal_mm"] for x in rr),"focal_max_mm":max(x["optics"]["focal_mm"] for x in rr),"aperture_min_f":min(x["optics"]["aperture_f"] for x in rr),"aperture_max_f":max(x["optics"]["aperture_f"] for x in rr)}
    expect(rows[120][::4]==rows[30] and rows[120][::2]==rows[60] and w.get("same_common_rows") is True,"exact actual common projection/optics/proxy snapshots")
    result={"actual_witness_sha256":hashlib.sha256(raw).hexdigest(),"actual_record_sha256":source_sha,"passed":not failures,"failures":failures,"metrics":metrics,"diagnostic_only":True,"raster_qualified":False,"full_handoff_qualified":False,"live_gameplay_qualified":False,"original_cinematic_gate_qualified":False}
    a.out.write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print(json.dumps(result,sort_keys=True))
    raise SystemExit(1 if failures else 0)
if __name__=="__main__":main()
