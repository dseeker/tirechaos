#!/usr/bin/env python3
"""Source-only metric open LiDAR surface. No gameplay, UV, PBR, or collision."""
import hashlib,json,struct
from collections import Counter
from pathlib import Path
import numpy as np
R=Path(__file__).resolve().parent
H=np.load(R/'actual-gorner-2021-DSM-200m.npy').astype(np.float64);assert H.shape==(400,400) and np.isfinite(H).all()
PITCH=.5;N=399;DATUM=2460.
DZ,DX=np.gradient(H,PITCH,PITCH);NOR=np.stack([-DX,np.ones_like(H),-DZ],axis=-1);NOR/=np.linalg.norm(NOR,axis=-1,keepdims=True)
def source(x,z,array):
    i=min(int(x),N-1);j=min(int(z),N-1);u=x-i;v=z-j
    if u+v<=1:return array[j,i]+(array[j,i+1]-array[j,i])*u+(array[j+1,i]-array[j,i])*v
    return array[j+1,i+1]+(array[j+1,i]-array[j+1,i+1])*(1-u)+(array[j,i+1]-array[j+1,i+1])*(1-v)
def glb(path,v,n,f,extras):
    blobs=[np.asarray(v,dtype='<f4').tobytes(),np.asarray(n,dtype='<f4').tobytes(),np.asarray(f,dtype='<u4').tobytes()]
    data=b''.join(blobs);off=[0,len(blobs[0]),len(blobs[0])+len(blobs[1])]
    doc={'asset':{'version':'2.0','generator':'actual Gorner 2021 LiDAR source metric grid; no generated elevation'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0}],'meshes':[{'name':'Metric measured open source terrain','primitives':[{'attributes':{'POSITION':0,'NORMAL':1},'indices':2}],'extras':extras}],'buffers':[{'byteLength':len(data)}],'bufferViews':[{'buffer':0,'byteOffset':off[i],'byteLength':len(blobs[i]),'target':34963 if i==2 else 34962} for i in range(3)],'accessors':[{'bufferView':0,'componentType':5126,'count':len(v),'type':'VEC3','min':v.min(0).tolist(),'max':v.max(0).tolist()},{'bufferView':1,'componentType':5126,'count':len(n),'type':'VEC3'},{'bufferView':2,'componentType':5125,'count':f.size,'type':'SCALAR'}]}
    j=json.dumps(doc,separators=(',',':'),sort_keys=True).encode();j+=b' ' *((-len(j))%4);data+=b'\0' *((-len(data))%4)
    out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(data))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(data),b'BIN\0')+data
    path.write_bytes(out);return hashlib.sha256(out).hexdigest()
def build(step):
    grid=sorted(set(range(0,N+1,step))|{N});verts=[];normals=[];ids={};tri=[];err=np.full((N+1,N+1),np.nan)
    def vid(x,z):
        q=(float(x),float(z))
        if q not in ids:
            ids[q]=len(verts);v=source(x,z,H);n=source(x,z,NOR);n/=np.linalg.norm(n)
            verts.append((x*PITCH,v-DATUM,z*PITCH));normals.append(n)
        return ids[q]
    def face(a,b,c):
        # CCW looking from +Y, independent of Godot's internal winding.
        ia,ib,ic=(vid(*q) for q in (a,b,c));tri.append((ia,ic,ib))
    for j in range(len(grid)-1):
        for i in range(len(grid)-1):
            x0,x1=grid[i:i+2];z0,z1=grid[j:j+2]
            perimeter=[]
            for x in range(x0,x1,1 if z0==0 else x1-x0):perimeter.append((x,z0))
            for z in range(z0,z1,1 if x1==N else z1-z0):perimeter.append((x1,z))
            for x in range(x1,x0,-(1 if z1==N else x1-x0)):perimeter.append((x,z1))
            for z in range(z1,z0,-(1 if x0==0 else z1-z0)):perimeter.append((x0,z))
            if len(perimeter)==4:
                ff=[[(x0,z0),(x1,z0),(x0,z1)],[(x1,z0),(x1,z1),(x0,z1)]]
            else:
                center=((x0+x1)/2.,(z0+z1)/2.)
                ff=[[center,q,perimeter[(k+1)%len(perimeter)]] for k,q in enumerate(perimeter)]
            xx,zz=np.meshgrid(np.arange(x0,x1+1),np.arange(z0,z1+1));recon=np.full(xx.shape,np.nan)
            for a,b,c in ff:
                face(a,b,c)
                # evaluate actual mesh triangles on original observed grid.
                p=np.array(a,float);u=np.array(b,float)-p;v=np.array(c,float)-p;det=u[0]*v[1]-u[1]*v[0];assert abs(det)>0
                t=((xx-p[0])*v[1]-(zz-p[1])*v[0])/det;w=(u[0]*(zz-p[1])-u[1]*(xx-p[0]))/det
                inside=(t>=-1e-10)&(w>=-1e-10)&(t+w<=1.0000000001)
                est=source(*a,H)+(source(*b,H)-source(*a,H))*t+(source(*c,H)-source(*a,H))*w
                recon[inside]=est[inside]
            assert np.isfinite(recon).all()
            delta=np.abs(recon-H[z0:z1+1,x0:x1+1]);e=err[z0:z1+1,x0:x1+1];old=np.isfinite(e);assert np.max(np.abs(e[old]-delta[old]),initial=0)<1e-9;e[:]=delta
    v=np.asarray(verts,dtype=np.float32);n=np.asarray(normals,dtype=np.float32);f=np.asarray(tri,dtype=np.uint32);assert np.isfinite(err).all()
    # exact source boundary vertices on every LOD: no stitched-edge elevation approximation.
    boundary={(float(x),float(z)) for x in range(N+1) for z in (0,N)}|{(float(x),float(z)) for x in (0,N) for z in range(N+1)}
    assert len(boundary)==1596 and all(q in ids for q in boundary)
    bd=np.asarray([v[ids[q]] for q in sorted(boundary)],dtype='<f4');assert np.max(np.abs(err[0,:]))==0 and np.max(np.abs(err[-1,:]))==0 and np.max(np.abs(err[:,0]))==0 and np.max(np.abs(err[:,-1]))==0
    edge=Counter(tuple(sorted((int(a),int(b)))) for row in f for a,b in zip(row,np.roll(row,-1)))
    assert set(edge.values())=={1,2} and sum(x==1 for x in edge.values())==1596
    cross=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);assert (cross[:,1]>0).all()
    # Every literal measured vertex exact (float32 source height minus integer datum is exact).
    # Subcell center vertices are declared source-triangle interpolation only.
    measured=[q for q in ids if q[0].is_integer() and q[1].is_integer()]
    assert all(v[ids[q],1]==np.float32(H[int(q[1]),int(q[0])]-DATUM) for q in measured)
    metadata={'source':'© swisstopo; swissSURFACE3D Raster 2021 Gorner Glacier, Switzerland, DSM','source_sha256':'9d25bbe63d91771c3bcd84271511e5e7ac3b1d70370cdd22db957c80dfd9440f','source_crop_extent_LV95':[2628050,1090750,2628250,1090950],'source_first_post_LV95':[2628050.25,1090949.75],'source_local_axes':'X east, Y LN02 height above 2460m datum, Z south; real scale 1m/unit','source_post_spacing_m':.5,'approx_inner_LOD_spacing_m':step*.5,'source_retained_boundary_posts':1596,'boundary_sha256':hashlib.sha256(bd.tobytes()).hexdigest(),'actual_measured_vertices':len(measured),'source_interpolated_center_vertices':len(v)-len(measured),'vertex_count':len(v),'triangle_count':len(f),'mesh_vs_actual_source_grid_error_m':{str(k):float(np.percentile(err,k)) for k in (0,50,95,99,100)},'scope':'open source surface only; no collider, no geographic Everest or optical texture claim'}
    path=R/f'gorner-actual-open-ice-metric-lod-{step}.glb';metadata['glb_sha256']=glb(path,v,n,f,metadata);metadata['glb_size_bytes']=path.stat().st_size
    return metadata
if __name__=='__main__':
    out=[build(2),build(4)];assert len({q['boundary_sha256'] for q in out})==1
    (R/'ACTUAL-METRIC-OPEN-PATCH-LOD-METRICS.json').write_text(json.dumps(out,indent=2,sort_keys=True)+'\n');print(json.dumps(out,indent=2,sort_keys=True))
