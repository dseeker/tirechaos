#!/usr/bin/env python3
"""Independent real fixed-step Formation camera geometry/optical parity gate."""
import argparse,json,pathlib,math
def load(p):return json.loads(p.read_bytes())
def main():
    p=argparse.ArgumentParser()
    for key in ("stock","positive","negative","comfort"):p.add_argument("--"+key,type=pathlib.Path,required=True)
    p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    ws={key:load(getattr(a,key)) for key in ("stock","positive","negative","comfort")}
    failures=[]
    def expect(cond,label):
        if not cond:failures.append(label)
    first=ws["stock"];metrics={}
    for key,w in ws.items():
        expect(w["profile"]==key and w["failures"]==0 and w["diagnostic_camera_only"] is True and not w["live_gameplay_qualified"] and not w["raster_qualified"],key+": actual fixture and scope")
        expect(w["actual_enabled"]==(key in ("positive","comfort")) and w["comfort"]==(key=="comfort"),key+": actual saved comfort / registry")
        expect(w["source_before"]==w["source_after"] and w["save_before"]==w["save_after"] and w["settings_before"]==w["settings_after"],key+": source physics/score/save untouched")
        expect(all(w[field]==first[field] for field in ("tire_id","source_site","source_radius","source_envelope")),key+": exact actual source geometry and site")
        def physical(s):
            # Absolute engine frame is different across processes; within
            # each actual source before/after is strictly unchanged.
            return {k:v for k,v in s.items() if k!="frame"}
        expect(physical(w["source_before"])==physical(first["source_before"]),key+": exact real source pose")
        rows=w["rows"]
        expect(len(rows)==2400 and [r["step"] for r in rows]==list(range(1,2401)),key+": exact fixed source camera updates")
        expect(all(r["camera"]==base["camera"] and r["formation"]==base["formation"] for r,base in zip(rows,first["rows"])),key+": exact real Formation flight path source camera position/orientation")
        if key in ("negative","comfort"):
            expect(all(r["fov"]==base["fov"] and r["projection"]==base["projection"] and r["lens"]==base["lens"] and r["adaptation"]=={} for r,base in zip(rows,first["rows"])),key+": exact original actual optical path")
        metrics[key]={"min_focal_mm":min(r["lens"]["focal_mm"] for r in rows),"max_focal_mm":max(r["lens"]["focal_mm"] for r in rows),"min_aperture_f":min(r["lens"]["aperture_f"] for r in rows),"max_aperture_f":max(r["lens"]["aperture_f"] for r in rows),"counts":w["counts"]}
    pos=ws["positive"]
    detail=near=far=unresolved=0
    radius=pos["source_radius"];near_m=max(2.4,radius*7);far_m=max(7.5,radius*17)
    for r in pos["rows"]:
        optical=r["lens"];adapt=r["adaptation"];framing=r["framing"]
        expect(abs(r["fov"]-optical["fov"])<1e-4 and all(all(math.isfinite(x) for x in col) for col in r["projection"]),"actual source physical lens and finite real projection")
        excursion=max(0,min(1,(r["formation"]["distance_m"]-near_m)/(far_m-near_m)))
        if excursion<.15 and optical["deep"] and optical["focal_mm"]<35:near+=1
        if excursion>.8 and optical["deep"] and optical["focal_mm"]<35:far+=1
        if adapt.get("valid"):
            expect(adapt["envelope_m"]==pos["source_envelope"] and adapt["actual_framing"]==framing,"actual measured conservative source envelope and frustum")
            if not framing["all_corners"]:unresolved+=1
            if not optical["deep"] and optical["focal_mm"]>=50 and optical["aperture_f"]<7 and framing["all_corners"]:detail+=1
            expect(not (not optical["deep"] and optical["focal_mm"]>=50 and not framing["all_corners"]),"actual telephoto never clips")
    expect(near>0 and far>0 and detail>0 and unresolved==0,"actual action/landscape/detail optics and all valid source envelope corners")
    expect(pos["counts"]["near"]==near and pos["counts"]["far"]==far and pos["counts"]["detail"]==detail and pos["counts"]["unresolved_valid"]==unresolved,"independent actual phase counts")
    result={"actual_controlled_camera_passed":not failures,"failures":failures,"tire_id":first["tire_id"],"metrics":metrics,"live_gameplay_qualified":False,"raster_qualified":False,"default_promotion_qualified":False}
    a.out.write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print(json.dumps(result,sort_keys=True));raise SystemExit(1 if failures else 0)
if __name__=="__main__":main()
