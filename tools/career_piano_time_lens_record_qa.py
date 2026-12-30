#!/usr/bin/env python3
"""Independent real contact record gate. No production/gameplay or raster qualification."""
import argparse,hashlib,json,math,pathlib
from fractions import Fraction
def film_time(t):
    # Analytic integral of exact existing 0.16s in / 2.95→4s out
    # smoothstep time_factor. Rational common display timestamps.
    slow=Fraction(7,10); enter=Fraction(16,100); exit=Fraction(295,100); duration=Fraction(4)
    if t<enter:
        u=t/enter
        return t-slow*enter*(u**3-u**4/2)
    result=t-slow*(t-enter/2)
    if t>exit:
        span=duration-exit
        u=(t-exit)/span
        result+=slow*span*(u**3-u**4/2)
    return result
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("actual_record",type=pathlib.Path)
    parser.add_argument("out",type=pathlib.Path)
    args=parser.parse_args()
    raw=args.actual_record.read_bytes(); w=json.loads(raw)
    failures=[]
    def expect(value,label):
        if not value:failures.append(label)
    expect(w.get("diagnostic_only") is True and w.get("playback_qualified") is False and w.get("lifecycle_qualified") is False and w.get("original_cinematic_gate_qualified") is False,"strict diagnostic scope")
    expect(w.get("failures")==0 and w.get("physics_hz")==120 and w.get("one_x") is True and w.get("contiguous") is True,"actual one-x contiguous source fixture")
    expect(w.get("target")=="B0-FUN-00" and w.get("arm")==2 and w.get("speed_mps")==11.0 and w.get("tire_mass_kg")==205 and w.get("body_mass_kg")==88,"actual source identity")
    expect(w.get("save_before")==w.get("save_after")=="missing","actual read-only progress")
    seed=b"[format]\nversion=1\n\n[settings]\nreduce_motion=true\n"
    expect(w.get("settings_sha256")==hashlib.sha256(seed).hexdigest(),"actual disposable existing comfort preference")
    g=w.get("geometry",{})
    meshes=[g.get("tire_mesh",{})]+g.get("piano_meshes",[])
    expect(len(meshes)==31 and len(g.get("piano_shapes",[]))==30 and all(m.get("surface_sha256") and all(len(h)==64 for h in m["surface_sha256"]) for m in meshes),"actual source mesh arrays")
    c=w.get("contacts",[{}])[0] if w.get("contacts") else {}
    expect(c.get("direct") is True and c.get("actor")=="RollingTire" and c.get("estimated_impulse_ns",0)>=.045 and c.get("signed_gap_m",1)<=.0005,"actual direct physical contact")
    rows=w.get("rows",[]);window=w.get("window",[]);a=w.get("anchor",{})
    expect(len(window)==241 and all(r.get("time_scale")==1 and r.get("state")=="RUNNING" for r in window),"241 genuine running snapshots")
    expect(len(w.get("anchor_matches",[]))==1 and a.get("frame") in [c.get("solver_frame"),c.get("solver_frame",0)+1] and a.get("position_error_m",1)<=.0001 and a.get("basis_error",1)<=.0001,"unique source publication boundary")
    expect(all(rows[i]["frame"]==rows[i-1]["frame"]+1 for i in range(1,len(rows))),"absolute raw ordered engine frames")
    if window:
        begin=window[0]["frame"]
        expect([r["frame"] for r in window]==list(range(begin,begin+241)) and begin==a.get("frame"),"absolute anchored window")
        expect([r for r in rows if begin<=r["frame"]<=begin+240]==window,"window unmodified exact subset of raw")
        expect(window[0].get("piano_v")==c.get("body_after") and any(r.get("ledger_hit") is True for r in window),"actual post-solver velocity and scored target")
        for r in window:
            for field in ("tire_pose","piano_pose","camera_pose","tire_visual_local"):
                v=r[field]
                expect(len(v)==4 and all(len(x)==3 and all(math.isfinite(n) for n in x) for x in v),"finite actual transform")
    maps={}
    # Schedule only. This is not a renderer or a camera integration.
    for fps in (30,60,120):
        frames=[]
        for i in range(fps*4+1):
            t=Fraction(i,fps);sample=film_time(t)*120
            lo=sample.numerator//sample.denominator;hi=math.ceil(sample)
            expect(0<=lo<=hi<=240,"actual record covers analytic playback sample")
            frames.append({"display":[t.numerator,t.denominator],"source_tick_lo":lo,"source_tick_hi":hi,"fraction":[(sample-lo).numerator,(sample-lo).denominator]})
        maps[str(fps)]=frames
    expect(maps["120"][::4]==maps["30"] and maps["120"][::2]==maps["60"],"common display timestamps map to exactly same actual source indices")
    expect(film_time(Fraction(4))==Fraction(3247,2000),"exact four-second cinematic curve ends at 1.6235 source seconds")
    result={"actual_record_sha256":hashlib.sha256(raw).hexdigest(),"passed":not failures,"failures":failures,"diagnostic_only":True,"raster_qualified":False,"camera_qualified":False,"lifecycle_qualified":False,"original_cinematic_gate_qualified":False,"source_anchor":a,"schedules":maps}
    args.out.write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print(json.dumps({k:v for k,v in result.items() if k!="schedules"},sort_keys=True))
    raise SystemExit(1 if failures else 0)
if __name__=="__main__":main()
