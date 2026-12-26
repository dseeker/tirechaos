import sys,io,zipfile,hashlib,json,array,pathlib,math,zlib
import numpy as np
from pyproj import Transformer
from PIL import Image
src=pathlib.Path(sys.argv[1]);dtm=pathlib.Path(sys.argv[2]);out=pathlib.Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True)
assert hashlib.sha256(src.read_bytes()).hexdigest()=="171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638"
grid=np.frombuffer(zlib.decompress(dtm.read_bytes()),dtype="<f4").reshape(2601,2601)
assert hashlib.sha256(grid.tobytes()).hexdigest()=="cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8"
# Original source coordinate transform, local engine X=east, Y=north in Blender, Z=altitude.
BIAS=50.36181640625;datum=1100.;origin=[306370.,5141033.]
# Inner rectangle in Godot X/Z. Outer 24m collar to verified old DTM (not claimed source SfM).
# Measured minimum oriented projected support rectangle is 15.5886556° from world X.
# Conservative 1m inset, rounded inward by at most .1m; all quarter-metre support points verified.
theta=0.27207336632636103
R=np.array([[np.cos(theta),-np.sin(theta)],[np.sin(theta),np.cos(theta)]])
box=[-127.2,-235.4,117.2,105.0] # local u,v
inner_uv=np.array([[box[0],box[1]],[box[2],box[1]],[box[2],box[3]],[box[0],box[3]]])
inner_xz=inner_uv@R.T
outer=[int(np.floor(inner_xz[:,0].min()))-24,int(np.floor(inner_xz[:,1].min()))-24,int(np.ceil(inner_xz[:,0].max()))+24,int(np.ceil(inner_xz[:,1].max()))+24]
z=zipfile.ZipFile(src);obj=next(n for n in z.namelist() if n.endswith(".obj"));jpg=next(n for n in z.namelist() if n.endswith(".jpg"))
vt=array.array("d");uv=array.array("f");faces=array.array("I");tfaces=array.array("I")
with z.open(obj) as f:
 for line in f:
  if line.startswith(b"v "):vt.extend(map(float,line.split()[1:4]))
  elif line.startswith(b"vt "):uv.extend(map(float,line.split()[1:3]))
  elif line.startswith(b"f "):
   a=line.split()[1:];assert len(a)==3
   for c in a:
    k=c.split(b"/");faces.append(int(k[0])-1);tfaces.append(int(k[1])-1)
V=np.frombuffer(vt,dtype=np.float64).reshape(-1,3);T=np.frombuffer(uv,dtype=np.float32).reshape(-1,2);F=np.frombuffer(faces,dtype=np.uint32).reshape(-1,3);TF=np.frombuffer(tfaces,dtype=np.uint32).reshape(-1,3)
assert len(V)==2686222 and len(F)==5358060
tr=Transformer.from_crs(32633,6708,always_xy=True);e,n=tr.transform(V[:,0],V[:,1]);xz=np.c_[e-origin[0],origin[1]-n];uvxy=xz@R
P=np.c_[uvxy,V[:,2]-BIAS-datum]
print("ACTUAL ORIGINAL LOCAL SOURCE",P.min(0),P.max(0),flush=True)
# Keep all original triangles fully inside. Clip intersecting originals exactly to four vertical planes.
# UV coordinates linearly interpolated along actual original source face edges; no procedural triangles inside.
inside=(P[:,0]>=box[0])&(P[:,0]<=box[2])&(P[:,1]>=box[1])&(P[:,1]<=box[3])
retain=inside[F].all(1);ids=np.flatnonzero(retain);newF=F[ids].copy();newUV=TF[ids].copy()
cross=[]
for start in range(0,len(F),200000):
 pp=P[F[start:start+200000]]
 overlap=(pp[:,:,0].max(1)>=box[0])&(pp[:,:,0].min(1)<=box[2])&(pp[:,:,1].max(1)>=box[1])&(pp[:,:,1].min(1)<=box[3])
 cross.extend((start+np.flatnonzero(overlap&(~retain[start:start+len(pp)]))).tolist())
extraV=[];extraT=[];clipF=[];clipT=[];cache={}
def cutpoly(poly,axis,limit,keep_positive):
 if not poly:return []
 out_poly=[]
 for a,b in zip(poly,poly[1:]+poly[:1]):
  da=(a[0][axis]-limit)*(1 if keep_positive else -1);db=(b[0][axis]-limit)*(1 if keep_positive else -1)
  if da>=0:out_poly.append(a)
  if (da>=0)!=(db>=0):
   t=da/(da-db);pos=a[0]+t*(b[0]-a[0]);pos[axis]=limit;tc=a[1]+t*(b[1]-a[1])
   out_poly.append((pos,tc,-1,-1))
 return out_poly
def iv(x):
 p,t,i,j=x
 if i>=0:return i
 key=tuple(np.round(p,6))
 if key not in cache:cache[key]=len(P)+len(extraV);extraV.append(p)
 return cache[key]
def it(x):
 p,t,i,j=x
 if j>=0:return j
 i=len(T)+len(extraT);extraT.append(t);return i
for k in cross:
 polygon=[(P[int(i)].copy(),T[int(j)].astype(float),int(i),int(j)) for i,j in zip(F[k],TF[k])]
 for axis,limit,positive in [(0,box[0],True),(0,box[2],False),(1,box[1],True),(1,box[3],False)]:polygon=cutpoly(polygon,axis,limit,positive)
 if len(polygon)<3:continue
 a=[iv(v) for v in polygon];b=[it(v) for v in polygon]
 for i in range(1,len(a)-1):
  if len({a[0],a[i],a[i+1]})==3:clipF.append([a[0],a[i],a[i+1]]);clipT.append([b[0],b[i],b[i+1]])
P=np.vstack((P,np.asarray(extraV))) if extraV else P;T=np.vstack((T,np.asarray(extraT,dtype=np.float32))) if extraT else T
F=np.vstack((newF,np.asarray(clipF,dtype=np.uint32)));TF=np.vstack((newUV,np.asarray(clipT,dtype=np.uint32)))
# Compact original vertex index, preserve all per-corner source UVs.
used,inv=np.unique(F.reshape(-1),return_inverse=True);P=P[used];F=inv.reshape(-1,3).astype(np.int32)
usedt,invt=np.unique(TF.reshape(-1),return_inverse=True);T=T[usedt];TF=invt.reshape(-1,3).astype(np.int32)
# Actual clipped mesh border edges; geometry is source-supported, rectangular, single-valued perimeter.
boundary=[];bd_ids=[]
for axis,limit in ((0,box[0]),(0,box[2]),(1,box[1]),(1,box[3])):
 mask=np.abs(P[:,axis]-limit)<1e-7;ff=F[mask[F].sum(1)>=2]
 edge=np.sort(np.vstack((ff[:,[0,1]],ff[:,[1,2]],ff[:,[2,0]])),axis=1);edge=edge[mask[edge].all(1)]
 ue,c=np.unique(edge,axis=0,return_counts=True);ed=ue[c==1]
 vv=np.unique(ed);oth=1-axis;vv=vv[np.argsort(P[vv,oth])]
 # Source boundary can have very tiny nearly coincident UV-seam positions; verify chain coverage, not arbitrary linefit.
 intervals=np.sort(P[ed,oth],axis=1);intervals=intervals[np.argsort(intervals[:,0])]
 gaps=[];right=float(intervals[0,0])
 for a,b in intervals:
  if a>right:gaps.append(float(a-right))
  right=max(right,float(b))
 assert len(ed)>10 and right-intervals[0,0]>((box[3]-box[1]) if oth==1 else (box[2]-box[0]))-.01
 assert max(gaps or [0])<.001,"actual clipped border has hole"
 bpts=P[vv];boundary.append({"axis":axis,"limit":limit,"vertex_indices":vv.tolist(),"edge_count":len(ed),"bounds_along":[float(intervals[0,0]),right],"gap_max_m":max(gaps or [0]),"point_count":len(vv)})
 bd_ids.extend(vv.tolist())
border=np.unique(np.asarray(bd_ids,dtype=np.int32))
# Convert only after exact local-plane clipping. World coordinates remain registered, never rotated as art.
local=P.copy()
worldxz=P[:,:2]@R.T
P=np.c_[worldxz[:,0],-worldxz[:,1],P[:,2]].astype(np.float32)
# Actual source geometric sample points for independent Blender BVH nearest-surface audit.
rng=np.random.default_rng(20221218);ids=rng.choice(len(F),min(30000,len(F)),replace=False);sample=P[F[ids]].mean(1);v=P[F[ids]];nrm=np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]);nrm/=np.maximum(1e-10,np.linalg.norm(nrm,axis=1))[:,None];steep=np.abs(nrm[:,2])<.5
# sample all original near clipped boundary, not just broad silhouette.
np.savez(out/"clipped-source.npz",positions=P,faces=F,uvs=T,texfaces=TF,border=border,source_samples=sample,source_sample_steep=steep,rotated_local_uv=local[:,:2].astype(np.float64))
tex=z.read(jpg);assert hashlib.sha256(tex).hexdigest()=="67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0";(out/"original-photo.jpg").write_bytes(tex)
meta={"source_archive_sha256":"171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638","source_texture_sha256":"67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0","source_texture_size":[8192,8192],"license":"CC BY 4.0","attribution":"Tavasci, L.; Lambertini, A.; Donati, D.; Girelli, V.A. (2023), University of Bologna, DOI 10.6092/unibo/amsacta/7377","source_horizontal_crs":"EPSG:32633 -> EPSG:6708, published ITRF2014 source","empirical_vertical_offset_m":BIAS,"datum_m":datum,"origin_E_N":origin,"inner_world_xz":[float(inner_xz[:,0].min()),float(inner_xz[:,1].min()),float(inner_xz[:,0].max()),float(inner_xz[:,1].max())],"outer_world_xz":outer,"rotated_inner_angle_rad":theta,"rotated_inner_uv_bounds":box,"rotated_inner_xz_corners":inner_xz.tolist(),"rotated_inner_area_m2":float((box[2]-box[0])*(box[3]-box[1])),"coverage_audit":"quarter-metre all support independently measured; 1m inset of min-area oriented hull, rounded inward","clipped_original_triangles":len(F),"clipped_original_vertices":len(P),"clipped_original_uvs":len(T),"added_boundary_clipped_triangles":len(clipF),"clipped_border_vertices":len(border),"boundary_sides":[{k:v for k,v in x.items() if k!="vertex_indices"} for x in boundary],"geometry_note":"Original source triangles retained inside, crossing triangles linearly clipped and UV interpolated; minimum 24m collar toward exact axis-aligned original DTM outer rectangle is separately authored measured-source cross-survey join, not original photogrammetry."}
(out/"CLIPPED-SOURCE.json").write_text(json.dumps(meta,indent=2)+"\n")
print("CLIPPED SOURCE",json.dumps(meta),flush=True)
