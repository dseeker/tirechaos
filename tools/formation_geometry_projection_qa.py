#!/usr/bin/env python3
"""Read-only projection of all actual READY source vertices and oriented bounds.
No new camera pose, optical setting or game source mutation; no runtime claim."""
import argparse,hashlib,itertools,json,pathlib
import numpy as np
CORNERS=np.array(list(itertools.product((0.,1.),repeat=3)))
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def points(box,size,margin):
    b=np.asarray(box);s=np.asarray(size)
    return b-margin+CORNERS*(s+2*margin)
def world(local,tf):
    return np.asarray(local)@np.asarray(tf[1:])+np.asarray(tf[0])
def camera(local,pose):
    return (np.asarray(local)-np.asarray(pose[0]))@np.linalg.inv(np.asarray(pose[1:]))
def project(world_points,row):
    local=camera(world_points,row['camera'])
    proj=np.asarray(row['projection'])
    clip=np.column_stack((local,np.ones(len(local))))@proj
    w=clip[:,3]
    outside=(w<=0)|np.any((clip[:,:3]>w[:,None])|(clip[:,:3]<-w[:,None]),axis=1)
    depth=-local[:,2]
    # Actual same sensor geometry, not an actual alternate rendered focal.
    max_ratio=np.maximum(abs(local[:,1]),abs(local[:,0])/(proj[1,1]/proj[0,0]))
    needed=12*depth/np.maximum(max_ratio,1e-12)
    return int(np.sum(outside)),float(np.min(needed)),float(np.min(depth))
def main():
    p=argparse.ArgumentParser()
    p.add_argument('--mesh',type=pathlib.Path,required=True)
    p.add_argument('--camera',type=pathlib.Path,required=True)
    p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args()
    mesh=json.loads(a.mesh.read_bytes());cam=json.loads(a.camera.read_bytes())
    fail=[]
    def expect(ok,label):
        if not ok:fail.append(label)
    expect(mesh['failures']==0 and mesh['tire_id']=='ultra_mining_truck' and mesh['profile']=='positive' and not mesh['camera_mutated'],'actual source geometry fixture')
    expect(cam['tire_id']==mesh['tire_id'] and cam['profile']=='positive' and len(cam['rows'])==2400,'same actual camera source route')
    for k in ('source_site','source_radius','source_envelope','save_before','settings_before'):
        expect(cam[k]==mesh[k],k+': actual source parity')
    for k in ('body','velocity','angular','frozen','state','tick','score','ledger','time_scale'):
        expect(cam['source_before'][k]==mesh['source_before'][k],k+': actual source pose/state parity')
    expect(mesh['source_before']==mesh['source_after'] and mesh['save_before']==mesh['save_after'] and mesh['settings_before']==mesh['settings_after'],'source unchanged by extraction')
    rest=[];plain=[];margin=[];details=[]
    for m in mesh['mesh_rows']:
        vs=[]
        for s in m['surfaces']:
            expect(s['material']['rest_verified'] and s['material']['actual_rest_vertex_displacement_bound_m']==0,'actual shader branch inactive')
            expect(s['material']['sha256']=='bf5b11240ac2fc91132b191ac5ab6b4d5c7f1ad5c570bf5d23967900c2cf0fb4','exact actual shader')
            vs.extend(s['unique_vertices'])
        vs=np.asarray(vs)
        box=np.asarray(m['aabb_position']);size=np.asarray(m['aabb_size'])
        expect(vs.ndim==2 and vs.shape[1]==3 and np.isfinite(vs).all() and len(vs)>0,'actual rest vertices')
        # Godot mesh AABB float32 max can round a few ulps differently;
        # report difference, never exclude real vertices from projection.
        bound_out=float(max(0,(box-vs).max(),(vs-box-size).max()))
        expect(bound_out<=1e-5,'actual all vertices enclosed by measured AABB')
        rest.append(world(vs,m['transform']));plain.append(world(points(box,size,0),m['transform']));margin.append(world(points(box,size,m['authored_cull_margin']),m['transform']))
        details.append({'relative_path':m['relative_path'],'unique_vertices':len(vs),'authored_cull_margin':m['authored_cull_margin'],'max_aabb_float_residual_m':bound_out})
    expect(bool(rest),'actual source mesh set')
    if fail:
        report={'passed':False,'failures':fail,'mesh_sha256':digest(a.mesh),'camera_sha256':digest(a.camera)}
        a.out.write_text(json.dumps(report,indent=2));return 1
    rest=np.concatenate(rest);plain=np.concatenate(plain);margin=np.concatenate(margin)
    center=np.asarray(cam['source_before']['body'][0]);env=cam['source_envelope']
    records=[]
    for row in cam['rows']:
        # Reproduce original exact conservative camera-aligned sphere/cube
        # and compare the actual source Camera3D frustum count as a control.
        axes=np.asarray(row['camera'][1:]);x=axes[0]/np.linalg.norm(axes[0]);y=axes[1]-x*np.dot(x,axes[1]);y=y/np.linalg.norm(y);z=axes[2]-x*np.dot(x,axes[2])-y*np.dot(y,axes[2]);z=z/np.linalg.norm(z);axes=np.stack((x,y,z))
        cube=center+((CORNERS*2-1)*env)@axes
        co,cc,cd=project(cube,row)
        expect(8-co==row['framing']['count'],f"step {row['step']}: original actual cube frustum count")
        ao,ac,ad=project(plain,row);mo,mc,md=project(margin,row);vo,vc,vd=project(rest,row)
        records.append({'step':row['step'],'original_plan_valid':bool(row['adaptation'].get('valid')),'original_cube_outside':co,'rest_vertices_outside':vo,'oriented_aabb_outside':ao,'oriented_author_cull_margin_aabb_outside':mo,'min_full_focal_mm':{'cube':cc,'rest_vertices':vc,'oriented_aabb':ac,'oriented_margin_aabb':mc},'min_camera_depth_m':{'cube':cd,'rest_vertices':vd,'oriented_aabb':ad,'oriented_margin_aabb':md},'actual_focal_mm':row['lens']['focal_mm']})
    def summarize(rows):
        out={}
        for k in ('original_cube_outside','rest_vertices_outside','oriented_aabb_outside','oriented_author_cull_margin_aabb_outside'):
            out[k+'_frames']=sum(r[k]>0 for r in rows)
        for k in ('cube','rest_vertices','oriented_aabb','oriented_margin_aabb'):
            out[k+'_min_full_focal_mm']=min(r['min_full_focal_mm'][k] for r in rows)
            out[k+'_min_safe_82pct_focal_mm']=out[k+'_min_full_focal_mm']*.82
            out[k+'_full_fit_possible_at18_frames']=sum(r['min_full_focal_mm'][k]>=18 and r['min_camera_depth_m'][k]>0 for r in rows)
        return out
    invalid=[r for r in records if not r['original_plan_valid']]
    report={'passed':not fail,'failures':fail,'mesh_sha256':digest(a.mesh),'camera_sha256':digest(a.camera),'camera_original_fixture_failures':cam['failures'],'mesh_details':details,'frames':len(records),'invalid_plan_frames':len(invalid),'all':summarize(records),'invalid':summarize(invalid) if invalid else {},'rows':records,'projection_only':True,'actual_shader_replayed_rest':True,'moving_deformation_bound_claim':False,'rendered_or_hardware_claim':False,'original_gate_unchanged':True}
    a.out.write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items() if k!='rows'},indent=2));return int(bool(fail))
if __name__=='__main__':raise SystemExit(main())
