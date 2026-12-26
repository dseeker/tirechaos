import sys,json,pathlib,hashlib,zlib,math
import numpy as np
from PIL import Image
base=pathlib.Path(sys.argv[1]);dtm=pathlib.Path(sys.argv[2])
manifest=json.loads((base/"LOD-MANIFEST.json").read_text())
assert manifest["source_archive_sha256"]=="171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638"
grid=np.frombuffer(zlib.decompress(dtm.read_bytes()),dtype="<f4").reshape(2601,2601)-1100.
assert hashlib.sha256(zlib.decompress(dtm.read_bytes())).hexdigest()=="cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8"
src=np.load(base/"clipped-source.npz");near=np.load(base/"near-geometry.npz")
# Actual source color at clipped boundary from original per-corner UVs and preserved original texture.
P=src["positions"];F=src["faces"];T=src["uvs"];TF=src["texfaces"];border=src["border"];pos=near["positions"];faces=near["faces"]
photo=np.asarray(Image.open(base/"original-photo.jpg").convert("RGB"),dtype=np.uint8)
assert photo.shape[:2]==(8192,8192) and hashlib.sha256((base/"original-photo.jpg").read_bytes()).hexdigest()==manifest["source_texture_sha256"]
is_border=np.zeros(len(P),bool);is_border[border]=True
border_lookup=np.full(len(P),-1,np.int32);border_lookup[border]=np.arange(len(border),dtype=np.int32)
idx=F.reshape(-1);uv=T[TF.reshape(-1)[is_border[idx]]]
pidx=border_lookup[idx[is_border[idx]]]
tx=np.clip(np.rint(uv[:,0]*8191).astype(int),0,8191);ty=np.clip(np.rint((1-uv[:,1])*8191).astype(int),0,8191)
colors=photo[ty,tx].astype(np.float32)/255
# sRGB source photo converted to linear vertex color for Godot source_color blend.
colors=np.where(colors<=.04045,colors/12.92,((colors+.055)/1.055)**2.4)
acc=np.zeros((len(border),3),float);cnt=np.zeros(len(border),int)
np.add.at(acc,pidx,colors);np.add.at(cnt,pidx,1);assert (cnt>0).all()
bc=(acc/cnt[:,None]).astype(np.float32)
B=P[border][:,[0,2,1]].copy();B[:,2]*=-1
# Convert local Blender X east, Y north, Z up to Godot X east, Y up, Z south.
V=pos[:,[0,2,1]].copy();V[:,2]*=-1
# Godot surface winding clockwise; source original Blender CCW -> reverse indices in this rotation.
F=faces[:,[0,2,1]].astype(np.int32)
inner=manifest["inner_world_xz"];outer=manifest["outer_world_xz"]
def h(x,z):
 gx=np.floor(x);gz=np.floor(z);u=x-gx;v=z-gz
 ix=(gx+1370).astype(int);iz=(gz+467).astype(int)
 a=grid[iz,ix];b=grid[iz,ix+1];c=grid[iz+1,ix];d=grid[iz+1,ix+1]
 return np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
# Four sides oriented clockwise in xz, with shared corners. Each uses actual source boundary polyline.
def corners(rect):
 xl,zl,xh,zh=rect;return np.array([[xl,zl],[xh,zl],[xh,zh],[xl,zh]],float)
I=corners(inner);O=corners(outer)
# Actual boundary topology: use edges from original source, not a projection-sort heuristic.
from collections import defaultdict
E=np.vstack((src["faces"][:,[0,1]],src["faces"][:,[1,2]],src["faces"][:,[2,0]])).astype(np.int64)
key=(np.minimum(E[:,0],E[:,1]).astype(np.uint64)<<np.uint64(32))|np.maximum(E[:,0],E[:,1]).astype(np.uint64)
_,idx,cnt0=np.unique(key,return_counts=True,return_index=True);openE=E[idx[cnt0==1]]
assert len(openE)==7610
worldP=P[:,[0,2,1]].copy();worldP[:,2]*=-1
color_index=np.full(len(P),-1,np.int32);color_index[border]=np.arange(len(border),dtype=np.int32)
def vertex_color(ids):
    assert (color_index[ids]>=0).all()
    return bc[color_index[ids]]
def isotonic(y):
    means=[];counts=[]
    for q in y:
        means.append(float(q));counts.append(1)
        while len(means)>1 and means[-2]>means[-1]:
            n=counts[-2]+counts[-1];m=(means[-2]*counts[-2]+means[-1]*counts[-1])/n
            means[-2:]=[m];counts[-2:]=[n]
    return np.repeat(means,counts)
def walk(graph,start,closed=False):
    path=[start];prev=-1
    while True:
        candidates=[q for q in graph[path[-1]] if q!=prev]
        if not candidates:break
        q=candidates[0]
        if q==start:assert closed;break
        assert q not in path,"source perimeter loop repeats"
        prev=path[-1];path.append(q)
    return np.asarray(path,dtype=int)
def polygon_area(p):
    return float((p[:,0]*np.roll(p[:,1],-1)-np.roll(p[:,0],-1)*p[:,1]).sum()*.5)
def cross2(a,b):return float(a[0]*b[1]-a[1]*b[0])
def cap_faces(p):
    # Minimum planar cut-surface closure. Exact original loop vertices; no arbitrary
    # extension. Ear clipping respects concave boundary, no synthetic rock detail.
    ori=1 if polygon_area(p)>0 else -1
    ids=list(range(len(p)));result=[]
    while len(ids)>3:
        found=False
        for i,k in enumerate(ids):
            ia=ids[i-1];ib=k;ic=ids[(i+1)%len(ids)];a,b,c=p[ia],p[ib],p[ic]
            if cross2(b-a,c-a)*ori<=1.e-12:continue
            occupied=False
            for j in ids:
                if j in (ia,ib,ic):continue
                q=p[j]
                if cross2(b-a,q-a)*ori>1.e-12 and cross2(c-b,q-b)*ori>1.e-12 and cross2(a-c,q-c)*ori>1.e-12:
                    occupied=True;break
            if occupied:continue
            result.append((ia,ib,ic));ids.pop(i);found=True;break
        assert found, "source cut cap polygon is non-simple or numerically invalid"
    result.append(tuple(ids))
    area=sum(abs(cross2(p[b]-p[a],p[c]-p[a]))*.5 for a,b,c in result)
    assert abs(area-abs(polygon_area(p)))<1.e-5
    return result,area
verts=[];cols=[];tri=[];metrics=[];all_source_edges=0;cap_area=0.;cap_count=0;cap_tris=0
for side in range(4):
 a,b=I[side],I[(side+1)%4];ao,bo=O[side],O[(side+1)%4];d=b-a;do=bo-ao
 axis=2 if abs(d[0])>0 else 0;lim=a[1] if axis==2 else a[0]
 mask=worldP[:,axis]==lim;edges=openE[mask[openE].all(1)]
 graph=defaultdict(list)
 for i,j in edges:graph[int(i)].append(int(j));graph[int(j)].append(int(i))
 ends=[i for i in graph if len(graph[i])==1]
 assert len(ends)==2 and max(map(len,graph.values()))==2
 st=min(ends,key=lambda i:np.linalg.norm(worldP[i,[0,2]]-a));main=walk(graph,st)
 assert np.linalg.norm(worldP[main[0],[0,2]]-a)<.001 and np.linalg.norm(worldP[main[-1],[0,2]]-b)<.001
 remaining=set(graph)-set(main.tolist());closed=[]
 while remaining:
    loop=walk(graph,min(remaining),closed=True)
    assert len(loop)>=3 and int(loop[0]) in graph[int(loop[-1])]
    remaining-=set(loop.tolist());closed.append(loop)
 assert len(main)-1+sum(len(loop) for loop in closed)==len(edges)
 all_source_edges+=len(edges)
 bp=worldP[main].astype(float);cc=vertex_color(main)
 raw_t=((bp[:,[0,2]]-a)@d)/(d@d)
 backtrack=float(np.max(np.maximum.accumulate(raw_t)-raw_t)*np.linalg.norm(d))
 assert raw_t.min()>=-.00001 and raw_t.max()<=1.00001
 # Arc-length regularization of monotone parameter: preserve every original source position,
 # while the artificial transition removes the small folds within the first 2m outward.
 iso=isotonic(raw_t);iso=(iso-iso[0])/(iso[-1]-iso[0])
 arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(bp,axis=0),axis=1))];arc/=arc[-1]
 par=iso*.995+arc*.005;par[0]=0.;par[-1]=1.
 assert (np.diff(par)>0).all()
 # First ring uses exact original source edges, last ring exact 1m old DTM edges.
 # Internal zipper rings reduce submitted seam triangles without T-junctions.
 outer_t=np.linspace(0,1,int(np.linalg.norm(do))+1)
 span_t=np.linspace(0,1,int(np.linalg.norm(do))*2+1)
 ring_params=[par,np.unique(np.r_[par,outer_t])]
 for k in range(2,12):ring_params.append(span_t)
 ring_params.append(outer_t)
 ring_ids=[];max_residual=0.;residual_samples=[]
 for k,tt in enumerate(ring_params):
  r=k/12.;sy=np.interp(tt,par,bp[:,1]);cx=np.stack([np.interp(tt,par,cc[:,j]) for j in range(3)],axis=1)
  source_xz=np.stack([np.interp(tt,par,bp[:,j]) for j in (0,2)],axis=1)
  innerxz=a[None,:]+d[None,:]*tt[:,None];outerxz=ao[None,:]+do[None,:]*tt[:,None]
  residual=sy-h(source_xz[:,0],source_xz[:,1])
  if k==0:residual_samples=residual.tolist()
  max_residual=max(max_residual,float(np.max(np.abs(residual))))
  q=innerxz*(1-r)+outerxz*r+(source_xz-innerxz)*max(0.,1.-r*12.)
  y=h(q[:,0],q[:,1])+residual*(1-r)
  vv=np.c_[q[:,0],y,q[:,1]].astype(np.float32)
  if k==0:vv=bp.astype(np.float32)
  rid=np.arange(len(verts),len(verts)+len(tt));ring_ids.append(rid)
  verts.extend(vv.tolist());cols.extend(np.c_[cx,np.full(len(tt),1-r)].astype(np.float32).tolist())
  if k==12:outer_join_error=float(np.max(np.abs(h(outerxz[:,0],outerxz[:,1])-vv[:,1])))
 # Zipper topology joins each actual original inner edge exactly once and each old DTM outer edge once.
 def emit(ii):tri.append(ii)
 for k in range(12):
  ta=ring_params[k];tb=ring_params[k+1];aa=ring_ids[k];bb=ring_ids[k+1];i=0;j=0
  while i<len(aa)-1 or j<len(bb)-1:
   u=ta[i+1] if i<len(aa)-1 else np.inf;w=tb[j+1] if j<len(bb)-1 else np.inf
   if u<=w:
    emit((int(aa[i]),int(bb[j]),int(aa[i+1])));i+=1
   else:
    emit((int(aa[i]),int(bb[j]),int(bb[j+1])));j+=1
 side_caps=[];other=0 if axis==2 else 2
 outward=np.array([0.,0.,0.]);outward[axis]=-1. if side in (0,3) else 1.
 for loop in closed:
    lp=worldP[loop];lc=vertex_color(loop);cf,area=cap_faces(lp[:,[other,1]].astype(float))
    start_cap=len(verts);verts.extend(lp.tolist());cols.extend(np.c_[lc,np.ones(len(loop))].astype(np.float32).tolist())
    for i,j,k in cf:
        pa,pb,pc=lp[i],lp[j],lp[k]
        if float(np.dot(np.cross(pb-pa,pc-pa),outward))>0:i,k=k,i
        tri.append((start_cap+i,start_cap+j,start_cap+k))
    cap_area+=area;cap_count+=1;cap_tris+=len(cf);side_caps.append({"actual_loop_vertices":len(loop),"authored_planar_cap_area_m2":area})
 metrics.append({"side":side,"actual_main_boundary_vertices":len(main),"actual_open_edges":len(edges),"joined_first_ring_points":len(ring_params[1]),"mid_ring_points":len(span_t),"exact_outer_posts":len(outer_t),"source_boundary_backtrack_m":backtrack,"closure_fold_width_m":2.,"source_old_height_residual_abs_p90_m":float(np.percentile(np.abs(residual_samples),90)),"source_old_height_residual_max_abs_m":float(np.max(np.abs(residual))),"added_grade_bound_deg":float(np.degrees(np.arctan(max_residual/24))),"outer_join_exact_max_m":outer_join_error,"exact_source_cut_loops":side_caps})
assert all_source_edges==7610 and cap_count==19 and abs(cap_area-4.080949778246576)<.01, (all_source_edges,cap_count,cap_area)
# Weld exact coincident collar points only, preserving source and DTM positions bit-for-bit.
C0=np.asarray(verts,dtype=np.float32);CC0=np.asarray(cols,dtype=np.float32);CF0=np.asarray(tri,dtype=np.int32)
C,inv=np.unique(C0,axis=0,return_inverse=True);CF=inv[CF0].astype(np.int32)
CC=np.zeros((len(C),4),np.float64);cn=np.zeros(len(C),np.int32)
np.add.at(CC,inv,CC0);np.add.at(cn,inv,1);CC=(CC/cn[:,None]).astype(np.float32)
zero=(CF[:,0]==CF[:,1])|(CF[:,1]==CF[:,2])|(CF[:,0]==CF[:,2])
collapsed_collar_triangles=int(zero.sum());CF=CF[~zero]
face_norm=-np.cross(C[CF[:,1]]-C[CF[:,0]],C[CF[:,2]]-C[CF[:,0]])
zero_area=np.linalg.norm(face_norm,axis=1)<=1e-12
assert not zero_area.any(),("authored noncoincident zero-area collar faces",int(zero_area.sum()))
normals=np.zeros_like(C)
for k in range(3):np.add.at(normals,CF[:,k],face_norm)
normals/=np.maximum(np.linalg.norm(normals,axis=1),1e-12)[:,None]
assert np.isfinite(normals).all()
assert all(row["outer_join_exact_max_m"]<.0002 for row in metrics)
# Geometric topology audit: exact source/collar open edges cancel after audit-only weld.
# Only the 928 actual 1m external DTM rectangle edges are open. Original source triangle geometry untouched.
def topology_edges(v,f):
 e=np.vstack((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]])).astype(np.int64)
 key=(np.minimum(e[:,0],e[:,1]).astype(np.uint64)<<np.uint64(32))|np.maximum(e[:,0],e[:,1]).astype(np.uint64)
 _,idx,cnt=np.unique(key,return_counts=True,return_index=True)
 def coordkey(i):
  aa,bb=tuple(v[e[i,0]].astype(float)),tuple(v[e[i,1]].astype(float));return (aa,bb) if aa<=bb else (bb,aa)
 return {coordkey(i) for i in idx[cnt==1]},int((cnt>2).sum())
orig_open,orig_nonmanifold=topology_edges(V,F)
assert len(orig_open)==7610
combo=np.vstack((V,C));comboF=np.vstack((F,CF+len(V)))
combined,combo_inv=np.unique(combo,axis=0,return_inverse=True);comboF=combo_inv[comboF].astype(np.int32)
opened,nonmanifold=topology_edges(combined,comboF)
expected=set()
for side in range(4):
 a,b=O[side],O[(side+1)%4];tt=np.linspace(0,1,int(np.linalg.norm(b-a))+1);q=a+(b-a)*tt[:,None];pp=np.c_[q[:,0],h(q[:,0],q[:,1]),q[:,1]].astype(np.float32)
 for e0,e1 in zip(pp[:-1],pp[1:]):
    aa,bb=tuple(e0.astype(float)),tuple(e1.astype(float));expected.add((aa,bb) if aa<=bb else (bb,aa))
assert len(expected)==928 and opened==expected,("source/collar topology gap",len(opened),len(expected),len(opened-expected),len(expected-opened))
assert nonmanifold==orig_nonmanifold,("new nonmanifold seam edges",orig_nonmanifold,nonmanifold)
topology={"original_open_edges":len(orig_open),"combined_open_edges":len(opened),"exact_DTM_outer_edges":len(expected),"unmatched_edges":0,"original_nonmanifold_edges":orig_nonmanifold,"combined_nonmanifold_edges":nonmanifold,"new_nonmanifold_edges":0,"coincident_collar_vertices_welded":len(C0)-len(C),"zero_area_coincident_collar_faces_removed":collapsed_collar_triangles}
print("ACTUAL exact source-collar topology",topology,flush=True)
# Source actual near mesh plus collar: exact runtime triangle height query acceleration on 1m cells.
allv=np.vstack((V,C)).astype("<f4");allf=np.vstack((F,CF+len(V))).astype("<i4")
xl,zl,xh,zh=map(int,outer);W=xh-xl;H=zh-zl
cell_chunks=[];face_chunks=[]
for start in range(0,len(allf),100000):
 stop=min(len(allf),start+100000);p=allv[allf[start:stop]]
 i0=np.clip(np.floor(p[:,:,0].min(1)-xl).astype(int),0,W-1);i1=np.clip(np.floor(p[:,:,0].max(1)-xl).astype(int),0,W-1)
 j0=np.clip(np.floor(p[:,:,2].min(1)-zl).astype(int),0,H-1);j1=np.clip(np.floor(p[:,:,2].max(1)-zl).astype(int),0,H-1)
 nx=i1-i0+1;ny=j1-j0+1;sizes=nx*ny;k=np.repeat(np.arange(len(p)),sizes);pos=np.arange(sizes.sum())-np.repeat(np.cumsum(sizes)-sizes,sizes)
 cx=i0[k]+pos%nx[k];cz=j0[k]+pos//nx[k]
 cell_chunks.append((cz*W+cx).astype(np.int32));face_chunks.append((start+k).astype(np.int32))
cell=np.concatenate(cell_chunks);face=np.concatenate(face_chunks);order=np.argsort(cell,kind="stable");face=face[order];counts=np.bincount(cell,minlength=W*H);offset=np.r_[0,np.cumsum(counts)].astype("<i4")
assert counts.min()>0,"unsupported runtime source query cell"
# Validate actual triangle upper envelope at all 1m interior cell centers.
def query(x,z,spread=False):
 i=min(W-1,max(0,int(np.floor(x-xl))));j=min(H-1,max(0,int(np.floor(z-zl))));k=j*W+i;p=allv[allf[face[offset[k]:offset[k+1]]]]
 a,b,c=p[:,0],p[:,1],p[:,2]
 den=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]);ok=np.abs(den)>1e-9;den=np.where(ok,den,1)
 u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/den
 v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/den
 ok&=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
 if not ok.any():return np.nan
 y=u*a[:,1]+v*b[:,1]+(1-u-v)*c[:,1];return (float(y[ok].max()),float(y[ok].max()-y[ok].min())) if spread else float(y[ok].max())
holes=[];fold_cells=[];far_fold=[]
for j in range(H):
 for i in range(W):
  x=xl+i+.5;z=zl+j+.5;hit=query(x,z,True)
  if not isinstance(hit,tuple):holes.append([i,j]);continue
  dist=float(np.hypot(x-np.clip(x,inner[0],inner[2]),z-np.clip(z,inner[1],inner[3])))
  if dist>0 and hit[1]>.03:
   fold_cells.append([x,z,dist,hit[1]])
   if dist>3.:far_fold.append([x,z,dist,hit[1]])
assert not holes,("source/collar unsupported physical cells",holes[:20],len(holes))
assert not far_fold,("physical collar multiple surfaces beyond near-source transition",len(far_fold),far_fold[:10])
# Dense independent triangle intersections at .25m along four actual source edges and across join.
dense_count=0;dense_holes=[];dense_far_fold=[]
for side in range(4):
 a,b=I[side],I[(side+1)%4];outward=np.array([0.,-1.]) if side==0 else (np.array([1.,0.]) if side==1 else (np.array([0.,1.]) if side==2 else np.array([-1.,0.])))
 for t in np.linspace(0,1,int(np.linalg.norm(b-a)*4)+1):
  p=a+(b-a)*t
  for radial in [-.25,.25,.5,1.,1.5,2.,2.5,3.,3.25,4.]:
   x,z=p+outward*radial;hit=query(x,z,True);dense_count+=1
   if not isinstance(hit,tuple):dense_holes.append([float(x),float(z),radial]);continue
   if radial>3. and hit[1]>.03:dense_far_fold.append([float(x),float(z),radial,hit[1]])
assert not dense_holes and not dense_far_fold,("dense seam physical support",len(dense_holes),len(dense_far_fold),dense_holes[:6],dense_far_fold[:6])
# Typed binary, custom encoding for native source-only opt-in runtime. Keep material color source and UVs separate.
def write_bin(name,arrays):
 import struct
 p=base/name;raw=b"".join(np.ascontiguousarray(a).tobytes() for a in arrays);p.write_bytes(zlib.compress(raw,9));return {"name":name,"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"raw_sha256":hashlib.sha256(raw).hexdigest(),"raw_bytes":len(raw),"compressed_bytes":p.stat().st_size}
qfile=write_bin("surface-query.bin",[np.array([len(allv),len(allf),len(offset),len(face)],dtype="<i4"),allv,allf,offset,face.astype("<i4")])
cfile=write_bin("transition-collar.bin",[np.array([len(C),len(CF)],dtype="<i4"),C.astype("<f4"),normals.astype("<f4"),CC.astype("<f4"),CF.astype("<i4")])
manifest["collar"]={"geometry":cfile,"source_policy":"authored cross-survey join: original source perimeter to exact older 1m DTM via 24m linear vertical residual fade, original boundary source color to prior terrain material. Not surveyed new geometry.","vertices":len(C),"triangles":len(CF),"sides":metrics,"exact_source_perimeter_edges_joined":all_source_edges,"topology":topology,"dense_seam_025m_triangle_rays":dense_count,"dense_seam_holes":len(dense_holes),"dense_seam_multisurface_beyond_3m":len(dense_far_fold),"authored_minimal_planar_loop_caps":cap_count,"authored_planar_cap_triangles":cap_tris,"authored_planar_cap_area_m2":cap_area,"collar_multisurface_center_cells_within_3m_source_edge":len(fold_cells),"collar_multisurface_center_cells_beyond_3m":len(far_fold)}
manifest["surface_query"]={"geometry":qfile,"source_near_vertices":len(V),"source_near_triangles":len(F),"all_triangles":len(allf),"grid_world_xz":outer,"grid_width":W,"grid_height":H,"candidate_triangle_count":len(face),"max_candidates_per_cell":int(counts.max()),"validated_cell_center_holes":len(holes),"launch_actual_mesh_upper_y":query(-12.,0.)}
(base/"REGISTERED-MESH.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("ACTUAL COLLAR AND SOURCE QUERY",json.dumps({"collar":manifest["collar"],"surface_query":manifest["surface_query"]}),flush=True)
