#!/usr/bin/env python3
"""Independent actual isolated SoftBody/Jolt point-cloud and finite actor gates.
No simulated evidence; direct rigid manifold is optional because exact Jolt
4.8 soft contact listener only exposes soft sensor/debug paths.
"""
import argparse,hashlib,json,math,struct
from pathlib import Path
from collections import Counter
N=751;WIDTH=N*3*4;ROWS=542;SETTLE=180;ARMED=2;IMPACT=360
def finite(x):return all(math.isfinite(z) for z in x)
def dist(a,b):return math.dist(a,b)
def edge_lengths(points,edges):return [dist(points[a],points[b]) for a,b in edges]
def rms(x):return math.sqrt(sum(v*v for v in x)/len(x))
def witness(folder):
    j=json.loads((folder/"barrel-elastic-witness.json").read_text());raw=(folder/"barrel-elastic-points.f32").read_bytes()
    assert j["isolated_not_gameplay"] is True and j["elastic_not_plastic"] is True and j["actual_physics_engine"]=="Jolt Physics" and j["actual_physics_hz"]==120
    assert j["checks"]>0 and j["failures"]==0 and j["actual_mass_kg"]==19 and j["stiffness"]==.85 and j["damping"]==.03 and j["pressure"]==0 and j["precision"]==8
    assert j["raw_bytes"]==len(raw)==WIDTH*ROWS and hashlib.sha256(raw).hexdigest()==j["raw_sha256"]
    g=j["source_geometry"];assert g["source_sha256"]=="45932a0b1491afb76d6d5cbf760ae86c1ee230558cf219a1e6d7495fd61caa18"
    assert (g["source_vertex_count"],g["welded_original_count"],g["original_triangles"],g["closed_triangles"])==(1126,749,1473,1494)
    assert len(g["positions"])==N and len(g["indices"])==4482 and len(g["edges"])==2241 and sorted(len(a["boundary"]) for a in g["caps"])==[5,16]
    assert -.56<g["signed_godot_volume_m3"]<-.35
    assert len(j["rows"])==ROWS
    # Rebuild actual closed source triangle edges and opposite winding.
    es=Counter();direct=Counter()
    for i in range(0,len(g["indices"]),3):
        a,b,c=g["indices"][i:i+3];assert len({a,b,c})==3 and 0<=min(a,b,c)<=max(a,b,c)<N
        for x,y in ((a,b),(b,c),(c,a)):es[tuple(sorted((x,y)))]+=1;direct[(x,y)]+=1
    assert len(es)==2241 and all(v==2 for v in es.values()) and all(direct[(x,y)]==direct[(y,x)]==1 for x,y in es)
    assert {tuple(sorted(e)) for e in g["edges"]}==set(es)
    clouds=[]
    for i,r in enumerate(j["rows"]):
        expected=("settle",i+1) if i<SETTLE else ("armed",i-SETTLE+1) if i<SETTLE+ARMED else ("impact",i-SETTLE-ARMED+1)
        assert (r["phase"],r["step"])==expected and r["raw_offset"]==i*WIDTH and r["point_count"]==N
        assert r["server_total_mass"]==19 and r["server_layer"]==2 and r["server_mask"]==(5 if j["contact_enabled"] else 1)
        if i:assert r["physics_frame"]==j["rows"][i-1]["physics_frame"]+1
        p=list(struct.iter_unpack("<fff",raw[i*WIDTH:(i+1)*WIDTH]));assert len(p)==N and all(finite(x) for x in p)
        center=tuple(sum(x[a] for x in p)/N for a in range(3));assert dist(center,r["center"])<.0002
        for a in range(3):
            assert abs(min(x[a] for x in p)-r["bounds_min"][a])<.0001 and abs(max(x[a] for x in p)-r["bounds_max"][a])<.0001
        assert max(abs(z) for x in p for z in x)<50
        clouds.append(p)
    return j,raw,clouds
def pair(pos,neg,tire):
    a,ar,ap=witness(pos);b,br,bp=witness(neg)
    assert a["tire_id"]==b["tire_id"]==tire and a["contact_enabled"] is True and b["contact_enabled"] is False
    assert a["source_geometry"]==b["source_geometry"] and all(a[k]==b[k] for k in ("tire_mass_kg","tire_radius_m","tire_width_m","launch_speed_mps"))
    # Before release actual point cloud must be bitwise canonical, controls differ only mask.
    assert ar[:(SETTLE+ARMED)*WIDTH]==br[:(SETTLE+ARMED)*WIDTH], "actual prelaunch physical point cloud mismatch"
    aa=a["rows"][SETTLE+ARMED:];bb=b["rows"][SETTLE+ARMED:]
    assert a["rows"][SETTLE+ARMED-1]["actor_position"]==b["rows"][SETTLE+ARMED-1]["actor_position"]
    m=a["tire_mass_kg"];speed=a["launch_speed_mps"]
    assert abs(speed-(13 if tire=="child_bike" else 10))<1e-8
    assert all(abs(r["actor_velocity"][0]-speed)<.0001 and abs(r["actor_velocity"][1])+abs(r["actor_velocity"][2])<.0001 for r in bb), "mask negative actor must be physically unimpeded in isolated scene"
    sensor=[r for r in aa if r["actor_overlap"]];sensor_negative=[r for r in bb if r["actor_overlap"]]
    assert sensor and sensor_negative and any(x["event"]=="enter" and x["soft_id"]==a["actual_soft_instance_id"] for x in a["actual_sensor_events"]) and any(x["event"]=="enter" and x["soft_id"]==b["actual_soft_instance_id"] for x in b["actual_sensor_events"]), "actual shape-space sensor evidence distinct from contact manifold"
    # Same finite rigid actor, no other colliders/forces; this is observed
    # longitudinal rigid momentum loss, not an engine-reported soft impulse.
    momentum=[m*(x["actor_velocity"][0]-y["actor_velocity"][0]) for x,y in zip(bb,aa)]
    max_momentum=max(momentum);loss_threshold=max(.03,m*speed*.01)
    assert max_momentum>=loss_threshold,("actual actor momentum loss",max_momentum,loss_threshold)
    origin=a["rows"][SETTLE+ARMED-1]["center"];origin_b=b["rows"][SETTLE+ARMED-1]["center"]
    movement=[(x["center"][0]-origin[0])-(y["center"][0]-origin_b[0]) for x,y in zip(aa,bb)]
    req=.005 if tire=="child_bike" else .05
    assert max(movement)>=req,("actual forward centroid displacements",max(movement),req)
    edges=a["source_geometry"]["edges"]
    rest=edge_lengths(ap[SETTLE+ARMED-1],edges)
    assert min(rest)>0
    positive_rms=[];negative_rms=[];differential_rms=[];count_changes=[]
    edge_threshold=.003 if tire=="child_bike" else .008
    for p,q in zip(ap[SETTLE+ARMED:],bp[SETTLE+ARMED:]):
        x=edge_lengths(p,edges);y=edge_lengths(q,edges)
        positive_rms.append(rms([i-z for i,z in zip(x,rest)]))
        negative_rms.append(rms([i-z for i,z in zip(y,rest)]))
        differential_rms.append(rms([i-j for i,j in zip(x,y)]))
        count_changes.append(sum(abs(i-j)>edge_threshold for i,j in zip(x,y)))
    rms_threshold=.0005 if tire=="child_bike" else .002
    edge_count_threshold=3 if tire=="child_bike" else 6
    assert max(differential_rms)>=rms_threshold and max(count_changes)>=edge_count_threshold,("actual rotation-independent edge length deformation",max(differential_rms),max(count_changes))
    assert max(positive_rms)-max(negative_rms)>=rms_threshold*.5,("actual impact strain above no-contact control",max(positive_rms),max(negative_rms))
    # Elastic recovery is a separate strict result, not assumed permanent plastic dent.
    end=max(positive_rms[-24:]);peak=max(positive_rms)
    recovered=bool(peak>0 and end<=peak*.8 and peak-end>=rms_threshold and not any(r["actor_overlap"] for r in aa[-24:]))
    assert recovered,("actual elastic recovery after physical separation",peak,end)
    return {"tire":tire,"actual_rows_per_arm":ROWS,"actual_points_per_row":N,"actual_prelaunch_point_cloud_bitwise_match":True,"positive_sensor_rows":len(sensor),"negative_sensor_rows":len(sensor_negative),"actual_rigid_manifold_rows":len(a["actual_rigid_direct_manifolds"]),"actual_longitudinal_actor_momentum_loss_ns":max_momentum,"actual_forward_centroid_delta_vs_control_m":max(movement),"maximum_differential_edge_rms_m":max(differential_rms),"maximum_edge_count_delta":max(count_changes),"peak_actual_contact_edge_rms_m":peak,"end_actual_contact_edge_rms_m":end,"peak_actual_control_edge_rms_m":max(negative_rms),"actual_elastic_recovered":recovered,"permanent_plastic_qualified":False}
def main():
    p=argparse.ArgumentParser();p.add_argument("child_positive",type=Path);p.add_argument("child_negative",type=Path);p.add_argument("heavy_positive",type=Path);p.add_argument("heavy_negative",type=Path);a=p.parse_args()
    c=pair(a.child_positive,a.child_negative,"child_bike");h=pair(a.heavy_positive,a.heavy_negative,"heavy_truck")
    assert h["actual_longitudinal_actor_momentum_loss_ns"]>c["actual_longitudinal_actor_momentum_loss_ns"] and h["actual_forward_centroid_delta_vs_control_m"]>c["actual_forward_centroid_delta_vs_control_m"],"actual heavy vs child trend"
    print(json.dumps({"strict_actual_elastic_isolated":True,"no_gameplay_or_art_claim":True,"permanent_plastic_qualified":False,"arms":[c,h]},indent=2,sort_keys=True))
if __name__=="__main__":main()
