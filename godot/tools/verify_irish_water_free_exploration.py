import json, math, pathlib, sys
def check(ok, label):
    if not ok: raise ValueError(label)
def verify(root, source, sites=tuple(range(4))):
    result=[]
    for site in sites:
        arm=root/f"site{site}"
        r=json.loads((arm/"water.json").read_text())
        rows=[json.loads(line) for line in (arm/"trace.jsonl").read_text().splitlines() if line.strip()]
        check(r["site"]==site and r["source_sha"]==source and r["failures"]==0 and r["checks"]>=10, f"site {site} actual QA")
        placements=[x for x in rows if x["event"]=="exploration_placement"]
        launches=[x for x in rows if x["event"]=="launch"]
        check(len(placements)==1 and placements[0]["data"]["career_recorded"] is False, f"site {site} actual map placement")
        check(len(launches)==1 and launches[0]["data"]["career_tire_id"]=="child_bike" and math.isclose(launches[0]["data"]["speed"],12.,abs_tol=.02),f"site {site} ordinary launch")
        start=launches[0]["physics_tick"]
        def events(name):return [x for x in rows if x["event"]==name and x["physics_tick"]>=start]
        water=[x for x in events("water_entry") if x["data"]["pond"]==site]
        exits=[x for x in events("water_exit") if x["data"]["pond"]==site]
        spray=[x for x in events("water_spray") if x["data"]["pond"]==site]
        sound=[x for x in events("audio_cue") if x["data"]["cue"]=="water"]
        surf=[x for x in events("surface_changed") if x["data"]["surface"]=="WATER"]
        check(water and exits and spray and sound and surf, f"site {site} genuine source events")
        check(exits[-1]["physics_tick"]>=water[0]["physics_tick"] and spray[0]["physics_tick"]==water[0]["physics_tick"],f"site {site} chronological wet and splash")
        check(r["ripple"] and r["wet_contact"] and r["wet_surface"] and r["dry_far_bank"] and r["farthest_m"]>r["radius_m"]+.5, f"site {site} physically continued")
        obs=r["observations"]
        check(obs and all(all(math.isfinite(v) for v in x["position"]+x["velocity"]) for x in obs),f"site {site} real finite observed trajectory")
        check(obs[-1]["projected_m"]>r["radius_m"]+.5 and obs[-1]["wet"] is False, f"site {site} far dry bank")
        check(r["wet_horizontal_deceleration"] and (r["entry_after_horizontal_mps"]<r["entry_before_horizontal_mps"]-.0005 or any(a["wet"] and b["wet"] and b["tick"]==a["tick"]+1 and b["horizontal_mps"]<a["horizontal_mps"]-.0005 for a,b in zip(obs,obs[1:]))),f"site {site} actual horizontal resistance observation")
        check(r["save_before"]==r["save_after"]=="absent", f"site {site} no career writes")
        check(rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(rows)),f"site {site} exact trace boundary/sequence")
        result.append({"site":site,"actual_entries":len(water),"actual_exits":len(exits),"entry_tick":water[0]["physics_tick"],"peak_mps":r["peak_mps"],"crossed_m":r["farthest_m"],"entry_horizontal_mps":[r["entry_before_horizontal_mps"],r["entry_after_horizontal_mps"]],"resistance_observation":True})
    return {"source":source,"qualified_real_free_exploration_crossings":len(sites),"pure_drag_force_isolated":False,"native_splash_pixel_verified":False,"sites":result}
if __name__=="__main__":
    root=pathlib.Path(sys.argv[1]);out=verify(root,sys.argv[2])
    (root/"water-crossing-independent.json").write_text(json.dumps(out,indent=2)+"\n")
    print(json.dumps(out))
