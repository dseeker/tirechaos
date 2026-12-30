#!/usr/bin/env python3
"""Independent actual isolated early low-yield source physics proof."""
import argparse,json,math
from pathlib import Path
RECIPES={"farm_lath":.24,"empty_pail":.26,"orchard_apple":.16,"loose_field_pebble":.14}
def check(p):
    q=json.loads(p.read_text());assert q["isolated_not_gameplay"] is True and q["checks"]>0 and q["failures"]==0,(str(p),q["checks"],q["failures"])
    assert q["recipe"] in RECIPES and q["tire_id"] in ("child_bike","adult_bike")
    assert abs(q["actual_mass_kg"]-RECIPES[q["recipe"]])<.00001
    assert 0<q["actual_size"][1]<=.20001 and q["actual_size"][0]<=.22001 and q["actual_size"][2]<=.54001
    rows=q["rows"];assert len(rows)==1200 and all(r["step"]==i+1 for i,r in enumerate(rows))
    assert all(rows[i]["frame"]==rows[i-1]["frame"]+1 for i in range(1,len(rows)))
    assert all(math.isfinite(x) for r in rows for k in ("prop_pos","prop_v","prop_spin","actor_pos","actor_v","actor_spin") for x in r[k])
    h=q["actual_first_hit_step"];assert 1<=h<=1200 and q["contacts"]
    c=q["contacts"][0];assert c["direct"] and c["actor_id"]==q["actor_id"] and c["evidence_type"]=="solver_manifold" and c["impulse_ns"]>=.045 and c["signed_gap_m"]<=.0005 and c["shape"]>=0 and c["other_shape"]>=0
    assert c["frame"]<=rows[h-1]["frame"] and c["frame"]>=rows[h-1]["frame"]-2
    delta=[a-b for a,b in zip(c["body_after"],c["body_before"])];projection=sum(a*b for a,b in zip(delta,c["incoming"]))/math.sqrt(sum(x*x for x in c["incoming"]))
    assert projection>.01 and abs(projection-q["actual_forward_prop_delta_mps"])<.00001
    displacement=max(math.dist(r["prop_pos"],q["actual_prop_start"]) for r in rows);assert displacement>.02 and abs(displacement-q["max_prop_movement_m"])<.00001
    tire_forward=max(r["actor_pos"][0]-q["actual_actor_at_hit"][0] for r in rows[h-1:min(h+120,len(rows))]);assert tire_forward>.5 and abs(tire_forward-q["actual_tire_forward_first120_after_hit_m"])<.00001
    assert math.dist(rows[-1]["actor_pos"],q["actual_actor_start"])>.5 and rows[-1]["actual_prop_contacts"]>0
    return {"recipe":q["recipe"],"tire":q["tire_id"],"first_contact_seconds":h/120.,"actual_impulse_ns":c["impulse_ns"],"forward_prop_delta_mps":projection,"prop_displacement_m":displacement,"tire_forward_after_contact_m":tire_forward}
def main():
    p=argparse.ArgumentParser();p.add_argument("witnesses",type=Path,nargs="+");a=p.parse_args()
    res=[check(q) for q in a.witnesses];assert len(res)==8 and {(x["recipe"],x["tire"]) for x in res}=={(r,t) for r in RECIPES for t in ("child_bike","adult_bike")}
    print(json.dumps({"strict_actual_isolated_early_prop_physics":True,"natural_ireland_route_qualified":False,"no_gameplay_or_art_claim":True,"profiles":res},indent=2,sort_keys=True))
if __name__=="__main__":main()
