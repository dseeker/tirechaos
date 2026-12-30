#!/usr/bin/env python3
"""Independent actual isolated finite steel barrel collision-radius witness."""
import argparse,json,math
from pathlib import Path
R=.42
def read(p):
    q=json.loads(p.read_text())
    assert q["isolated_not_gameplay"] is True and q["finite_collision_not_softbody"] is True and q["no_general_multi_dent_claim"] is True
    assert q["actual_physics_hz"]==120 and q["actual_physics_engine"]=="Jolt Physics" and q["checks"]>0 and q["failures"]==0,(str(p),q["checks"],q["failures"])
    return q
def canon(x):
    if isinstance(x,list):return [canon(y) for y in x]
    if isinstance(x,dict):return {k:canon(v) for k,v in x.items() if k not in ("id","rid","actor_id","first_actor_id","second_actor_id","frame")}
    return x
def clamp(x,a,b):return max(a,min(b,x))
def smooth(a,b,x):
    t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t)
def source_radius(theta,y,dents):
    band=max(.014*math.exp(-((y-h)/.022)**2) for h in (-.43,-.23,.23,.43))
    dent=0
    for d in dents:
        a=(theta-d["angle"]+math.pi)%math.tau-math.pi
        q=(a/d["width"])**2+((y-d["y"])/(.14+d["width"]*.14))**2
        dent+=d["depth"]*(math.exp(-q)-.075*math.exp(-(math.sqrt(q)-1.4)**2*9))
    return clamp(R-.014+band-clamp(dent,-.008,R*.28)*(1-smooth(.41,.5,abs(y)))+.014,.01,R)
def props(a,b):
    return all(a[k]==b[k] for k in ("id","rid","mass","inertia","pos","basis","v","w","server_pos","server_basis","server_v","server_w"))
def test(q):
    r=q["report"];positive=q["review"]
    assert r["actual_first_separated"] and r["no_contact_ticks"]>=2 and r["last_clear_solver_frame"]>=r["last_actual_contact_frame"]+2
    first=[x for x in q["source_accepted"] if x["actor_id"]==q["first_actor_id"] and x["direct"]]
    assert first and first[0]["evidence_type"]=="solver_manifold" and first[0]["dent_depth"]>=.02 and first[0]["impulse"]>.08
    a,b,n=r["before"],r["after"],r["next_solver"];assert props(a,b)
    assert a["rid"]==b["rid"]==n["rid"] and a["id"]==b["id"]==n["id"] and a["mass"]==b["mass"]==n["mass"]==19 and a["inertia"]==b["inertia"]==n["inertia"]
    assert a["frame"]==b["frame"] and n["actual_solver"]["frame"]>a["actual_solver"]["frame"]
    assert a["active_shapes"]==a["server_shapes"]==1 and b["active_shapes"]==n["active_shapes"]==n["actual_solver"]["enabled_shapes"]==(48 if positive else 1)
    assert b["server_shapes"]==n["server_shapes"]==(49 if positive else 1)
    assert math.dist(a["actual_solver"]["com"],n["actual_solver"]["com"])<.00001 and math.dist(a["actual_solver"]["inv_inertia"],n["actual_solver"]["inv_inertia"])<.00001
    assert abs(r["next_energy"]-r["before_energy"])<=max(.001,r["before_energy"]*.0005)
    assert len(r["source_hull_points"])==48 and len(r["cuts"])==5 and r["cuts"][0]==-.5 and r["cuts"][-1]==.5 and r["cuts"][2]==r["dent"]["y"]
    assert {(x["sector"],x["slab"]) for x in r["source_hull_points"]}=={(i,j) for i in range(12) for j in range(4)}
    for group in r["source_hull_points"]:
        assert len(group["points"])==12
        for x,y,z in group["points"]:
            rad=math.hypot(x,z)
            assert rad<=R+.000001 and abs(y)<=.500001
            if rad>1e-7:assert abs(rad-source_radius(math.atan2(z,x),y,a["dents"]))<.00001
    expected_owner=r["new_owner"] if positive else r["old_owner"]
    assert len(r["old_probes"])==len(r["new_probes"])==10
    for old,new in zip(r["old_probes"],r["new_probes"]):
        assert old["rid"]==new["rid"]==a["rid"] and old["owner"]==r["old_owner"] and new["owner"]==expected_owner
        assert abs(old["radius"]-R)<.005
    center=r["new_probes"][4];actual_support=source_radius(r["dent"]["angle"],r["dent"]["y"],a["dents"])
    if positive:
        assert r["center_reduction"]>=.02 and r["min_near_reduction"]>=.015 and abs(center["radius"]-actual_support)<.015
    else:assert abs(r["center_reduction"])<.005 and abs(r["min_near_reduction"])<.005
    assert r["opposite_shift"]<=.015
    assert r["second_clear"] and r["second_direct"] and r["second_solver_owner"] and r["second_forward_delta_mps"]>.05 and r["second_angle_delta_rad"]<=.35 and r["second_y_delta_m"]<=.25
    assert any(c["actor_id"]==r["second_actor_id"] and c["shape_owner"]==expected_owner and math.sqrt(sum(x*x for x in c["impulse"]))>.045 and c["signed_gap"]<=.0005 for c in q["actual_direct_solver_contacts"])
    assert all(not x["body"]["retired"] and x["body"]["rid"]==a["rid"] and x["body"]["mass"]==19 for x in q["rows"])
    assert len([x for x in q["rows"] if x["phase"]=="second"])==160
    return {"case":q["case"],"review":positive,"actual_first_contact_impulse_ns":first[0]["impulse"],"actual_first_dent_depth_m":first[0]["dent_depth"],"actual_center_collision_reduction_m":r["center_reduction"],"actual_neighbor_min_reduction_m":r["min_near_reduction"],"actual_opposite_change_m":r["opposite_shift"],"same_actual_body_rid":True,"actual_second_forward_delta_mps":r["second_forward_delta_mps"],"actual_second_contact_angle_delta_rad":r["second_angle_delta_rad"],"actual_second_contact_y_delta_m":r["second_y_delta_m"],"actual_solver_rows":len(q["rows"])}
def main():
    p=argparse.ArgumentParser();p.add_argument("baseline",type=Path);p.add_argument("positive",type=Path);p.add_argument("negative",type=Path);a=p.parse_args()
    b,y,n=map(read,[a.baseline,a.positive,a.negative])
    assert not b["review"] and y["review"] and not n["review"] and b["case"]==y["case"]==n["case"]
    assert canon(b)==canon(n),"actual old finite visual-only baseline and explicit negative differ"
    prefix=lambda q:canon([x for x in q["rows"] if x["phase"]=="first"])
    assert prefix(b)==prefix(y),"actual first untouched Jolt source collision path before swap differs"
    result=[test(q) for q in (b,y,n)]
    print(json.dumps({"strict_actual_finite_first_dent":True,"no_gameplay_or_art_claim":True,"no_softbody_or_general_multi_dent_claim":True,"profiles":result},indent=2,sort_keys=True))
if __name__=="__main__":main()
