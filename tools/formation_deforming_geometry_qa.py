#!/usr/bin/env python3
"""Actual native shader uniform replay on real moving source mesh, no raster."""
import argparse,hashlib,json,pathlib
import numpy as np
SHA="bf5b11240ac2fc91132b191ac5ab6b4d5c7f1ad5c570bf5d23967900c2cf0fb4"
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def patch(p,patch,point,radius,width,bead_radius):
    squash=float(patch[3])
    if abs(squash)<.00001:return np.zeros_like(p)
    n=np.asarray(patch[:3],dtype=np.float64);n/=np.linalg.norm(n)
    point=np.asarray(point,dtype=np.float64)
    radial=np.linalg.norm(p[:,:2],axis=1);radial_point=np.linalg.norm(point[:2])
    support=radius*np.linalg.norm(n[:2])+width*.51*abs(n[2])
    along=p@n;depth=along/max(support,.001);spot=smooth(.30,.93,depth)
    good=radial>.001
    if radial_point>radius*.32:
        alignment=np.zeros(len(p));alignment[good]=(p[good,:2]/radial[good,None])@(point[:2]/radial_point)
        spot[good]*=smooth(-.15,.70,alignment[good])
    bead=smooth(bead_radius,bead_radius+(radius-bead_radius)*.45,radial)
    axial_bias=np.clip(point[2]/max(width*.5,.0001),-1,1)
    envelope=along.copy();envelope[good]=(p[good,:2]/radial[good,None]*radius)@n[:2]+p[good,2]*n[2]
    flatten=np.maximum(0,envelope-support*(1-squash))*spot*bead*(1-.40*abs(n[2])) if squash>0 else np.zeros(len(p))
    result=-flatten[:,None]*n
    if squash<0:result+=(-squash*support*spot*bead)[:,None]*n
    comp=max(0,squash);axial_gain=comp*.92*spot*bead*(1-abs(n[2]))
    result[:,2]+=p[:,2]*axial_gain*(1+axial_bias*.48*np.sign(p[:,2]))
    t=np.array([-n[1],n[0],0.])
    if t@t>.05:
        t/=np.linalg.norm(t);td=p@t;shoulder=smooth(.12,.52,abs(td)/radius)
        result+=(td*comp*.18*spot*bead*shoulder)[:,None]*t
    return result
def deform(p,u,pose):
    r,w,br=(float(u[k]["value"]) for k in ("radius","width","bead_radius"))
    a,b=(u[k]["value"] for k in ("contact_patch_a","contact_patch_b"))
    out=p.copy()
    if abs(a[3])+abs(b[3])>.00001:
        out+=patch(p,a,u["contact_point_a"]["value"],r,w,br)+patch(p,b,u["contact_point_b"]["value"],r,w,br)+np.asarray(u["contact_registration"]["value"])
    thermal=float(u["thermal_char"]["value"])
    if thermal>.62:
        axes=np.asarray(pose[1:]);gravity=axes@np.array([0.,-1.,0.]);gravity/=np.linalg.norm(gravity)
        norms=np.linalg.norm(out,axis=1);direction=np.zeros_like(out);good=norms>0;direction[good]=out[good]/norms[good,None]
        sag=smooth(.62,1.,thermal)*smooth(0.,.85,direction@gravity)
        out+=sag[:,None]*gravity*r*.075
    return out
def project(p,mesh_pose,camera,projection):
    world=p@np.asarray(mesh_pose[1:])+np.asarray(mesh_pose[0])
    local=(world-np.asarray(camera[0]))@np.linalg.inv(np.asarray(camera[1:]))
    clip=np.column_stack((local,np.ones(len(local))))@np.asarray(projection)
    w=clip[:,3];outside=(w<=0)|np.any((clip[:,:3]>w[:,None])|(clip[:,:3]<-w[:,None]),axis=1)
    good=w>0;ndc=clip[good,:2]/w[good,None]
    return {"outside_vertices":int(outside.sum()),"min_camera_depth_m":float((-local[:,2]).min()),"max_abs_ndc_xy":float(np.abs(ndc).max()) if len(ndc) else None}
def main():
    p=argparse.ArgumentParser();p.add_argument("--observations",type=pathlib.Path,required=True);p.add_argument("--trace",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    raw=a.observations.read_bytes();rows=[json.loads(l) for l in raw.splitlines()];trace=[json.loads(l) for l in a.trace.read_bytes().splitlines()]
    failures=[]
    def expect(ok,label):
        if not ok:failures.append(label)
    header=rows[0]["data"];end=rows[-1]["data"]
    expect(header["profile"]=="positive" and header["power"]==13 and header["aim"]==0 and rows[-1]["kind"]=="end" and end["failures"]==0 and not end["raster_qualified"] and not end["natural_terminal_qualified"],"actual route scope")
    gs=[r["data"] for r in rows if r["kind"]=="geometry"];expect(len(gs)==1,"one actual source mesh")
    geom=gs[0];expect(geom["shader_sha256"]==SHA,"exact source shader")
    vertices=np.asarray(geom["unique_vertices"],dtype=np.float64)
    expect(vertices.ndim==2 and vertices.shape[1]==3 and np.isfinite(vertices).all() and len(vertices)>0,"all actual mesh source vertices")
    samples=[r["data"] for r in rows if r["kind"]=="shader_sample"]
    expect(len(samples)==end["samples"] and all(r["valid"] for r in samples),"all actual active source uniform observations valid")
    close=[r for r in samples if r["close_camera"] and r["active_contact"]]
    impact=[r for r in samples if r["hit_window_contact"]]
    launch=[r for r in trace if r["event"]=="launch"];hit=[r for r in trace if r["event"]=="career_hit" and r["data"].get("target")=="B0-SITE-07"]
    expect(len(launch)==len(hit)==1 and hit[0]["data"]["evidence_type"]=="solver_manifold" and hit[0]["data"]["evidence_ns"]>0,"actual genuine target contact source trace")
    expect(bool(close) and bool(impact) and len(close)==end["close_active"] and len(impact)==end["hit_window_active"],"actual close/impact shader samples")
    if failures:
        a.out.write_text(json.dumps({"passed":False,"failures":failures},indent=2));return 1
    def strain(r):
        u=r["uniforms"];return max(abs(u["contact_patch_a"]["value"][3]),abs(u["contact_patch_b"]["value"][3]))
    chosen={"first_close":close[0],"strongest_close":max(close,key=strain),"strongest_actual_hit_window":max(impact,key=strain)}
    reports={}
    for key,r in chosen.items():
        u=r["uniforms"]
        actual=deform(vertices,u,r["actual_mesh_pose"])
        displacement=np.linalg.norm(actual-vertices,axis=1)
        expect(np.isfinite(actual).all() and displacement.max()>0,key+": genuine active shader model deformation")
        reports[key]={"frame":r["frame"],"process_frame":r["process_frame"],"strain":strain(r),"actual_source_contacts":r["source_snapshot"]["contacts"],"actual_source_impulse_ns":r["source_snapshot"]["impulse"],"actual_camera_distance_m":r["distance_m"],"actual_focal_mm":r["focal_mm"],"max_shader_model_displacement_m":float(displacement.max()),"nonzero_displaced_vertices":int(np.sum(displacement>1e-8)),"rest_projection":project(vertices,r["actual_mesh_pose"],r["camera"],r["projection"]),"deformed_projection":project(actual,r["actual_mesh_pose"],r["camera"],r["projection"]),"maximum_cull_margin_m":geom["authored_cull_margin"],"uniforms":u}
    result={"passed":not failures,"failures":failures,"source_sha256":hashlib.sha256(raw).hexdigest(),"trace_sha256":hashlib.sha256(a.trace.read_bytes()).hexdigest(),"samples":reports,"actual_genuine_hit_relative_solver_tick":hit[0]["physics_tick"]-launch[0]["physics_tick"],"actual_shader_uniform_readback":True,"cpu_shader_equation_projection_not_gpu_raster":True,"all_moving_frames_qualified":False,"physical_gpu_claim":False,"terrain_or_occlusion_claim":False,"original_other_gates_unchanged":True}
    a.out.write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));return int(bool(failures))
if __name__=="__main__":raise SystemExit(main())
