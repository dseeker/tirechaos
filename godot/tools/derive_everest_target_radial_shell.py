#!/usr/bin/env python3
"""Derive conservative radial relief fields from already-licensed source GLBs.
No external data. Actual source triangles, not procedural rock displacement.
The collision-preserving shell deliberately compresses radial relief to 2.5%.
"""
from pathlib import Path
import hashlib, json, struct
import numpy as np
from scipy.spatial import ConvexHull
ROOT=Path(__file__).resolve().parents[1]
SOURCES=[('boulder_01','boulder_upland_near.glb',0),('rock_07','caldera_angular_stone.glb',0),('rock_09','photogrammetry_detail/rock_09.glb',0)]
DEPTH=.025

def glb_mesh(path,index):
    blob=path.read_bytes(); magic,version,total=struct.unpack_from('<III',blob)
    assert magic==0x46546c67 and version==2 and total==len(blob)
    n,kind=struct.unpack_from('<II',blob,12);assert kind==0x4e4f534a
    j=json.loads(blob[20:20+n]);start=20+n; n2,kind2=struct.unpack_from('<II',blob,start);assert kind2==0x004e4942
    raw=blob[start+8:start+8+n2]
    def accessor(i):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dtype={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
        width={'VEC3':3,'SCALAR':1}[a['type']];size=np.dtype(dtype).itemsize;stride=v.get('byteStride',width*size)
        return np.ndarray((a['count'],width),dtype=dtype,buffer=raw,offset=a.get('byteOffset',0)+v.get('byteOffset',0),strides=(stride,size)).copy()
    node=next(x for x in j['nodes'] if x.get('mesh')==index)
    assert not any(k in node for k in ('matrix','scale','rotation','translation')),node
    parts=j['meshes'][index]['primitives'];assert len(parts)==1
    p=parts[0];assert p.get('mode',4)==4
    v=accessor(p['attributes']['POSITION']).astype(np.float64);f=accessor(p['indices']).reshape(-1,3)
    assert np.isfinite(v).all() and f.max()<len(v)
    return v,f,hashlib.sha256(blob).hexdigest()

def geodesic():
    phi=(1+np.sqrt(5))/2
    v=np.array([(0,a,b*phi) for a in [-1,1] for b in [-1,1]]+[(a,b*phi,0) for a in [-1,1] for b in [-1,1]]+[(a*phi,0,b) for a in [-1,1] for b in [-1,1]],dtype=float)
    v/=np.linalg.norm(v,axis=1)[:,None]
    verts=list(v); faces=[]
    # Sorted face vertex identities give stable generated output independent of Qhull face order.
    for i,j,k in sorted(tuple(sorted(t)) for t in ConvexHull(v).simplices):
        if np.dot(np.cross(v[j]-v[i],v[k]-v[i]),v[i])<0:j,k=k,j
        faces.append((i,j,k))
    for level in range(3):
        edges={}; out=[]
        def mid(i,j):
            k=tuple(sorted((i,j)))
            if k not in edges:
                x=verts[i]+verts[j];edges[k]=len(verts);verts.append(x/np.linalg.norm(x))
            return edges[k]
        for a,b,c in faces:
            ab,bc,ca=mid(a,b),mid(b,c),mid(c,a)
            out.extend([(a,ab,ca),(b,bc,ab),(c,ca,bc),(ab,bc,ca)])
        faces=out
        if level==1: coarse=np.array(faces)
    return np.array(verts),np.array(faces),coarse

def field(v,f,dirs):
    center=(v.min(0)+v.max(0))/2; q=v-center
    # Farthest positive true mesh-ray hit represents the source external skin.
    a,b,c=q[f[:,0]],q[f[:,1]],q[f[:,2]]
    e1,e2=b-a,c-a; tvec=-a; qvec=np.cross(tvec,e1); numer=np.einsum('ij,ij->i',e2,qvec)
    hull=ConvexHull(q); normals,offset=hull.equations[:,:3],hull.equations[:,3]; assert np.max(offset)<0
    radii=[]; missing=0
    for d in dirs:
        pvec=np.cross(d,e2); det=np.einsum('ij,ij->i',e1,pvec); inv=np.zeros(len(det)); ok=np.abs(det)>1e-14;inv[ok]=1/det[ok]
        u=np.einsum('ij,ij->i',tvec,pvec)*inv; w=qvec@d*inv; t=numer*inv
        good=ok&(u>=-1e-8)&(w>=-1e-8)&(u+w<=1+1e-8)&(t>0)
        if np.any(good):radii.append(t[good].max())
        else:
            dot=normals@d;good=dot>1e-12;radii.append(np.min(-offset[good]/dot[good]));missing+=1
    a=np.array(radii); assert np.isfinite(a).all() and a.min()>0
    assert a.max()>a.min()>0
    compress=1-DEPTH*(a.max()-a)/(a.max()-a.min())
    return compress,dict(source_bounds_min=v.min(0).tolist(),source_bounds_max=v.max(0).tolist(),source_center=center.tolist(),source_vertices=len(v),source_triangles=len(f),source_radial_min=float(a.min()),source_radial_max=float(a.max()),actual_mesh_rays=len(a)-missing,convex_fallback_rays=missing)

def write():
    dirs,faces,coarse=geodesic(); rows=[]; meta=[]
    for name,file,index in SOURCES:
        v,f,sha=glb_mesh(ROOT/'assets/models'/file,index);r,info=field(v,f,dirs);rows.append(r)
        shell=dirs*r[:,None];a,b,c=shell[faces[:,0]],shell[faces[:,1]],shell[faces[:,2]]
        n=np.cross(b-a,c-a);n/=np.linalg.norm(n,axis=1)[:,None];bounds=np.einsum('ij,ij->i',n,a);assert bounds.min()>0
        a2,b2,c2=shell[coarse[:,0]],shell[coarse[:,1]],shell[coarse[:,2]]
        n2=np.cross(b2-a2,c2-a2);n2/=np.linalg.norm(n2,axis=1)[:,None];bounds2=np.einsum("ij,ij->i",n2,a2);assert bounds2.min()>0
        meta.append(dict(asset=name,path='assets/models/'+file,sha256=sha,**info,shell_min_vertex_radius=float(r.min()),shell_max_vertex_radius=float(r.max()),shell_global_radial_gap_bound=float(1-bounds.min()),lod_global_radial_gap_bound=float(1-bounds2.min())))
    def lines(values,formatter,count=9):
        return '\n'.join('\t'+','.join(formatter(x) for x in values[i:i+count])+',' for i in range(0,len(values),count))
    text='''extends RefCounted
# Generated by tools/derive_everest_target_radial_shell.py from verified existing CC0 source GLBs.
# Unit sphere directions, clockwise face indices, and bounded source radial samples.
const SOURCE_NAMES=["boulder_01","rock_07","rock_09"]
const DIRECTIONS=[\n'''+lines(dirs.reshape(-1),lambda x:f'{x:.9f}')+'\n]\nconst INDICES=[\n'+lines(faces[:,[0,2,1]].reshape(-1),lambda x:str(int(x)),18)+'\n]\nconst LOD_INDICES=[\n'+lines(coarse[:,[0,2,1]].reshape(-1),lambda x:str(int(x)),18)+'\n]\nconst RADII=[\n'+',\n'.join('[\n'+lines(r,lambda x:f'{x:.9f}',12)+'\n]' for r in rows)+'\n]\n'
    (ROOT/'scripts/everest/everest_target_radial_data.gd').write_text(text)
    doc=dict(method='actual source triangle rays from local AABB center; convex hull only when true source ray missing; compressed to unit spherical envelope, no physical shape change',directions=len(dirs),triangles=len(faces),lod_triangles=len(coarse),max_vertex_relief_ratio=DEPTH,sources=meta)
    (ROOT/'docs/qa/everest_target_radial_source.json').write_text(json.dumps(doc,indent=2)+'\n')
    print(json.dumps(doc,indent=2))
if __name__=='__main__':write()
