#!/usr/bin/env python3
"""Verify actual next-gen scene trace: immutable equip identity, no clean powers,
one consumable, physical effect evidence and separated records. No synthetic scores."""
import argparse
import collections
import json
import math
from pathlib import Path

TIRE_IDS = ["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car","suv","forklift","skid_steer","heavy_truck","tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
IDS = ["","time_slow","ghost_tire","size_mutator","size_mutator","tire_cluster","magnetize","ice_studs","flaming","sticky","spring","rocket"]
POWERS = [0,2,6,3,4,1,5,0,0,0,0,0]
VARIANTS = [-1,-1,-1,-1,-1,-1,-1,5,6,7,8,9]
POWER_LABEL = {1:"TIRE CLUSTER",2:"TIME SLOW",3:"SIZE MUTATOR +",4:"SIZE MUTATOR −",5:"MAGNETIZE",6:"GHOST TIRE"}
EFFECT = {"size_mutator":"size_mutator","cluster_launch":"tire_cluster",
          "cluster_contact":"tire_cluster","power_time_slow_enter":"time_slow",
          "power_time_slow_exit":"time_slow","magnet_enter":"magnetize",
          "magnet_force":"magnetize","magnet_exit":"magnetize","ghost_armed":"ghost_tire",
          "ghost_pass":"ghost_tire","ghost_restored":"ghost_tire","career_ice_traction":"ice_studs",
          "wood_ignited":"flaming","wood_burned":"flaming","sticky_pickup":"sticky",
          "spring_rebound":"spring","rocket_boost":"rocket"}
CONTEXT = ["career_attempt_serial","career_mode","career_tire_id","career_ability_id","career_equip_choice"]

def near(a,b):
    return math.isclose(a,b,rel_tol=0.00005,abs_tol=0.00005)

def validate(path, require_all=False):
    es=[json.loads(line) for line in Path(path).read_text().splitlines() if line.strip()]
    loads={}
    results={}
    counts=collections.Counter()
    spent=collections.Counter()
    companion_wildlife=0
    armed=collections.Counter()
    actual=set()
    serials=set()
    for e in es:
        kind,trial,d=e["event"],e["trial"],e["data"]
        counts[kind]+=1
        if kind=="career_launch_loadout":
            assert trial not in loads and d["career_attempt_serial"] not in serials, d
            serials.add(d["career_attempt_serial"])
            choice=d["career_equip_choice"]
            assert 0<=choice<len(IDS) and d["career_ability_id"]==IDS[choice], d
            assert d["career_tire_id"] in TIRE_IDS and d["career_mode"] in (0,1,2),d
            assert d["consumable"]==POWERS[choice] and d["variant"]==VARIANTS[choice],d
            assert d["tire_mass_kg"]>0,d
            expected_stock=str(3 if d["consumable"]==4 else d["consumable"])
            assert set(d["stock"])<=({expected_stock} if d["consumable"] else set()),d
            assert all(v in (0,1) for v in d["stock"].values()),d
            if choice:
                assert d["career_mode"]!=0 and TIRE_IDS.index(d["career_tire_id"])>=4,d
            if d["career_mode"]==0:
                assert choice==0 and not d["stock"] and TIRE_IDS.index(d["career_tire_id"])<12,d
            loads[trial]=d
        elif kind in EFFECT or kind in ("launch","career_launch_energy","career_finite_prop_impact","career_target_resisted","wildlife_momentum","career_variant_armed","powerup_used"):
            assert trial in loads,(kind,trial,d)
            load=loads[trial]
            assert all(d[k]==load[k] for k in CONTEXT),(kind,d,load)
            if kind=="launch":
                continue
            if kind=="career_launch_energy":
                assert d["mass_kg"]>0 and near(d["translation_j"]+d["rotation_j"],d["total_j"]),d
                assert d["tire_id"]==load["career_tire_id"],d
                continue
            if kind=="career_target_resisted":
                # Wildlife yields on finite coupled transferred impulse; other
                # targets preserve the approach-momentum contract.
                assert d.get("transferred_j",d["momentum_ns"])<d["minimum_j"] or d["energy_j"]<d["minimum_e"],d
                continue
            if kind=="wildlife_momentum":
                assert d["momentum_error"]<.1 and d["energy_after_j"]<=d["energy_before_j"]+.1,d
                if d.get("source_actor","").startswith("Cluster_"):
                    assert load["career_ability_id"]=="tire_cluster" and d["ragdoll_momentum_error"]>=0 and d["ragdoll_momentum_error"]<.1,d
                    companion_wildlife+=1
                continue
            if kind=="career_finite_prop_impact":
                # Pure translational replacement budget, including inelastic
                # mass pickup before fragment impulse. Allowed in all modes.
                assert d["momentum_error_ns"]<.1,d
                assert d["post_translation_j"]<=d["initial_translation_j"]+.1<=d["original_translation_j"]+.2,d
                assert near(d["tire_mass_kg"],d["initial_tire_mass_kg"]+d["captured_payload_kg"]),d
                assert near(d["capture_dissipation_j"],d["original_translation_j"]-d["initial_translation_j"]),d
                initial=[d["initial_tire_mass_kg"]*x for x in d["original_tire_before"]]
                merged=[d["tire_mass_kg"]*x for x in d["tire_before"]]
                assert math.dist(initial,merged)<.1,d
                if d["captured_payload_kg"]>0:
                    assert load["career_ability_id"]=="sticky",d
                if d["source_actor"].startswith("Cluster_"):
                    assert load["career_ability_id"]=="tire_cluster",d
                continue
            assert load["career_mode"]!=0 and load["career_ability_id"],(kind,d)
            if kind=="career_variant_armed":
                assert d["variant"]==load["variant"]>=5 and armed[trial]==0,d
                armed[trial]+=1
            elif kind=="powerup_used":
                assert load["consumable"]>0 and d["power"]==POWER_LABEL[load["consumable"]] and d["stock_left"]==0 and spent[trial]==0,d
                assert sum(load["stock"].values())==1,d
                spent[trial]+=1
            else:
                assert load["career_ability_id"]==EFFECT[kind],(kind,d)
                assert spent[trial] or armed[trial],(kind,d)
                if kind in ("size_mutator","cluster_contact","power_time_slow_exit","magnet_force","ghost_pass","career_ice_traction","wood_burned","sticky_pickup","spring_rebound","rocket_boost"):
                    actual.add(EFFECT[kind])
                if kind=="size_mutator":
                    m=d["mass_kg"]
                    r,w,b=d["radius"],d["width"],d["bead_radius"]
                    axial=.5*m*(r*r+b*b)
                    diameter=.5*axial+m*w*w/12
                    assert near(m,load["tire_mass_kg"]*d["scale"]**3) and b<r,d
                    assert all(near(x,y) for x,y in zip(d["inertia"],[diameter,diameter,axial])),d
                    assert near(d["scale"],1.65 if load["career_equip_choice"]==3 else .62),d
                elif kind=="power_time_slow_exit" and "reason" not in d:
                    assert near(d["duration_real_s"],5),d
                elif kind=="cluster_launch":
                    assert d["count"]==3 and d["companions"]==2,d
                elif kind=="ghost_pass":
                    assert d["remaining"]==0 and d["speed_mps"]>0,d
                elif kind=="magnet_force":
                    assert d["distance"]<=11 and d["force_n"]>0 and near(d["force_n"],math.sqrt(sum(x*x for x in d["force"]))),d
                elif kind=="sticky_pickup":
                    assert near(d["base_mass_kg"]+d["loaded_kg"],d["tire_mass_kg"]) and d["added_kg"]>0,d
                elif kind=="rocket_boost":
                    assert d["fuel_left"]==0 and d["clearance"]>=.72 and near(d["impulse_ns"],load["tire_mass_kg"]*math.sqrt(sum(x*x for x in d["delta_v"]))),d
                elif kind=="spring_rebound":
                    assert d["delta_v"]>0 and near(d["impulse_ns"],load["tire_mass_kg"]*d["delta_v"]),d
        elif kind=="career_attempt_result":
            assert trial in loads and trial not in results,d
            load=loads[trial]
            a=d["attempt"]
            assert [a["serial"],a["mode"],a["tire_id"],a["ability"],d["equip_choice"]]==[load[k] for k in CONTEXT],d
            assert d["recorded"]==(a["mode"]!=2) and d["ability_used"]==bool(spent[trial] or armed[trial]),d
            if a["mode"]==2:
                assert not d["tires"] and not d["abilities"] and not d["mastery_unlocked"],d
            results[trial]=d
    assert loads and results,"missing actual career attempts"
    if require_all:
        assert actual==set(IDS)-{""},(actual,set(IDS)-{""})
        assert set(loads)==set(results), (loads.keys(),results.keys())
        assert any(d["career_mode"]==0 for d in loads.values())
        assert any(d["career_mode"]==2 and d["career_ability_id"] for d in loads.values())
        assert any(d["attempt"]["ability"] and not d["ability_used"] for d in results.values()),"missing spent-equipped retry proof"
        assert any(e["event"]=="career_finite_prop_impact" and e["data"]["source_actor"].startswith("Cluster_") for e in es),"missing finite companion contact"
        assert any(e["event"]=="career_finite_prop_impact" and e["data"]["captured_payload_kg"]>0 for e in es),"missing sticky inelastic capture proof"
        assert companion_wildlife>0,"missing articulated companion wildlife collision proof"
    return {"attempts":len(loads),"results":len(results),"actual_effects":sorted(actual),"equipped_attempts":sum(bool(v["career_ability_id"]) for v in loads.values()),"used_attempts":sum(bool(r["ability_used"]) for r in results.values()),"companion_wildlife_contacts":companion_wildlife,"practice_results":sum(not r["recorded"] for r in results.values()),"events":len(es)}

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("trace")
    p.add_argument("--all-effects",action="store_true")
    args=p.parse_args()
    print(json.dumps(validate(args.trace,args.all_effects),indent=2))
