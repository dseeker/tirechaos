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
verts=[];cols=[];tri=[];metrics=[]
for side in range(4):
 a,b=I[side],I[(side+1)%4];ao,bo=O[side],O[(side+1)%4];d=b-a;do=bo-ao
 if abs(d[0])>0:mask=np.abs(B[:,2]-a[1])<1e-4;tt=(B[mask,0]-a[0])/d[0]
 else:mask=np.abs(B[:,0]-a[0])<1e-4;tt=(B[mask,2]-a[1])/d[1]
 bp=B[mask];cc=bc[mask];order=np.argsort(tt);tt=tt[order];bp=bp[order];cc=cc[order]
 assert tt.min()>=-.00001 and tt.max()<=1.00001
 # All near source border vertices preserved exactly by Blender. Source edge must be a single upper boundary.
 # Merge duplicate positions only when heights agree to <1mm, else fail closed.
 uu,inv=np.unique(np.round(tt,8),return_inverse=True)
 hi=np.full(len(uu),-1e9);lo=np.full(len(uu),1e9);np.maximum.at(hi,inv,bp[:,1]);np.minimum.at(lo,inv,bp[:,1])
 assert (hi-lo).max()<.001,("multiple original surfaces at seam",side,float((hi-lo).max()))
 assert abs(uu[0])<1e-6 and abs(uu[-1]-1)<1e-6
 # Merge with physical 1m exact outer boundary vertices. Intermediate points on measured 1m triangle lines.
 tt=np.unique(np.r_[uu,np.linspace(0,1,int(np.linalg.norm(do))+1)])
 sy=np.interp(tt,uu,(hi+lo)/2);cx=np.array([np.interp(tt, np.round(( (bp[:,0]-a[0])/d[0]) if abs(d[0])>0 else ((bp[:,2]-a[1])/d[1]),8),cc[:,k]) for k in range(3)]).T
 innerxz=a[None,:]+d[None,:]*tt[:,None];outerxz=ao[None,:]+do[None,:]*tt[:,None]
 residual=sy-h(innerxz[:,0],innerxz[:,1]);start=len(verts);W=len(tt);rings=13
 for k in range(rings):
  r=k/(rings-1);q=innerxz*(1-r)+outerxz*r;y=h(q[:,0],q[:,1])+residual*(1-r)
  if k==0:y=sy
  verts.extend(np.c_[q[:,0],y,q[:,1]].astype(np.float32).tolist());cols.extend(np.c_[cx,np.full(W,1-r)].astype(np.float32).tolist())
 for k in range(rings-1):
  for j in range(W-1):
   a0=start+k*W+j;b0=a0+1;c0=a0+W;d0=c0+1
   # orient clockwise using projected XZ sign. Triangle front normal up in Godot.
   for ii in ((a0,b0,c0),(b0,d0,c0)):
    pa,pb,pc=np.asarray(verts[ii[0]]),np.asarray(verts[ii[1]]),np.asarray(verts[ii[2]])
    if np.cross(pb-pa,pc-pa)[1]>0:ii=(ii[0],ii[2],ii[1])
    tri.append(ii)
 metrics.append({"side":side,"actual_inner_edge_points":len(uu),"joined_edge_points":W,"source_old_height_residual_abs_p90_m":float(np.percentile(np.abs(residual),90)),"source_old_height_residual_max_abs_m":float(np.max(np.abs(residual))),"added_grade_bound_deg":float(np.degrees(np.arctan(np.max(np.abs(residual))/24))),"outer_join_exact_max_m":float(np.max(np.abs(h(outerxz[:,0],outerxz[:,1])-np.array(verts[-W:])[:,1])))})
# Each trapezoid's corners are identical, deduplicate by exact rounded coordinates for geometry. UV/vertex color consistent enough.
C=np.asarray(verts,dtype=np.float32);CC=np.asarray(cols,dtype=np.float32);CF=np.asarray(tri,dtype=np.int32)
assert all(row["outer_join_exact_max_m"]<.0002 for row in metrics)
# Normal orientation for Godot clockwise faces.
face_norm=-np.cross(C[CF[:,1]]-C[CF[:,0]],C[CF[:,2]]-C[CF[:,0]])
normals=np.zeros_like(C)
for k in range(3):np.add.at(normals,CF[:,k],face_norm)
normals/=np.maximum(np.linalg.norm(normals,axis=1),1e-12)[:,None]
assert (normals[:,1]>=0).all()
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
def query(x,z):
 i=min(W-1,max(0,int(np.floor(x-xl))));j=min(H-1,max(0,int(np.floor(z-zl))));k=j*W+i;p=allv[allf[face[offset[k]:offset[k+1]]]]
 a,b,c=p[:,0],p[:,1],p[:,2]
 den=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]);ok=np.abs(den)>1e-9;den=np.where(ok,den,1)
 u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/den
 v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/den
 ok&=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
 if not ok.any():return np.nan
 y=u*a[:,1]+v*b[:,1]+(1-u-v)*c[:,1];return float(y[ok].max())
holes=[]
for j in range(H):
 for i in range(W):
  if not np.isfinite(query(xl+i+.5,zl+j+.5)):holes.append([i,j])
assert not holes,("source/collar unsupported physical cells",holes[:20],len(holes))
# Typed binary, custom encoding for native source-only opt-in runtime. Keep material color source and UVs separate.
def write_bin(name,arrays):
 import struct
 p=base/name;raw=b"".join(np.ascontiguousarray(a).tobytes() for a in arrays);p.write_bytes(zlib.compress(raw,9));return {"name":name,"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"raw_sha256":hashlib.sha256(raw).hexdigest(),"raw_bytes":len(raw),"compressed_bytes":p.stat().st_size}
qfile=write_bin("surface-query.bin",[np.array([len(allv),len(allf),len(offset),len(face)],dtype="<i4"),allv,allf,offset,face.astype("<i4")])
cfile=write_bin("transition-collar.bin",[np.array([len(C),len(CF)],dtype="<i4"),C.astype("<f4"),normals.astype("<f4"),CC.astype("<f4"),CF.astype("<i4")])
manifest["collar"]={"geometry":cfile,"source_policy":"authored cross-survey join: original source perimeter to exact older 1m DTM via 24m linear vertical residual fade, original boundary source color to prior terrain material. Not surveyed new geometry.","vertices":len(C),"triangles":len(CF),"sides":metrics}
manifest["surface_query"]={"geometry":qfile,"source_near_vertices":len(V),"source_near_triangles":len(F),"all_triangles":len(allf),"grid_world_xz":outer,"grid_width":W,"grid_height":H,"candidate_triangle_count":len(face),"max_candidates_per_cell":int(counts.max()),"validated_cell_center_holes":len(holes),"launch_actual_mesh_upper_y":query(-12.,0.)}
(base/"REGISTERED-MESH.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("ACTUAL COLLAR AND SOURCE QUERY",json.dumps({"collar":manifest["collar"],"surface_query":manifest["surface_query"]}),flush=True)
