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
from collections import defaultdict
from scipy.ndimage import gaussian_filter1d
R=np.array([[np.cos(manifest['rotated_inner_angle_rad']),-np.sin(manifest['rotated_inner_angle_rad'])],[np.sin(manifest['rotated_inner_angle_rad']),np.cos(manifest['rotated_inner_angle_rad'])]])
box=np.asarray(manifest['rotated_inner_uv_bounds'],dtype=float);I=np.asarray(manifest['rotated_inner_xz_corners']);center=I.mean(0)
local=src['rotated_local_uv'];worldP=P[:,[0,2,1]].copy();worldP[:,2]*=-1
paths=[];actual_plane_edges=[];loop_caps=[]
for side,(axis,lim) in enumerate(((1,box[1]),(0,box[2]),(1,box[3]),(0,box[0]))):
 mask=np.abs(local[:,axis]-lim)<1.e-7;ff=src['faces'][mask[src['faces']].sum(1)>=2]
 ee=np.sort(np.vstack((ff[:,[0,1]],ff[:,[1,2]],ff[:,[2,0]])),axis=1);ee=ee[mask[ee].all(1)];ue,c=np.unique(ee,axis=0,return_counts=True);ed=ue[c==1]
 graph=defaultdict(list)
 for a,b in ed:graph[int(a)].append(int(b));graph[int(b)].append(int(a))
 ends=[k for k in graph if len(graph[k])==1];assert len(ends)==2 and max(map(len,graph.values()))==2
 st=min(ends,key=lambda i:np.linalg.norm(worldP[i,[0,2]]-I[side]));path=[st];prev=-1
 while True:
  candidates=[q for q in graph[path[-1]] if q!=prev]
  if not candidates:break
  q=candidates[0];assert q not in path;prev=path[-1];path.append(q)
 assert np.linalg.norm(worldP[path[0],[0,2]]-I[side])<.001 and np.linalg.norm(worldP[path[-1],[0,2]]-I[(side+1)%4])<.001
 remaining=set(graph)-set(path);closed=[]
 while remaining:
  start=min(remaining);loop=[start];prev=-1
  while True:
   candidates=[q for q in graph[loop[-1]] if q!=prev];assert candidates
   nxt=candidates[0]
   if nxt==start:break
   assert nxt not in loop;prev=loop[-1];loop.append(nxt)
  assert len(loop)>=3 and loop[-1] in graph[start];remaining-=set(loop);closed.append(loop);loop_caps.append((side,loop))
 assert len(path)-1+sum(len(q) for q in closed)==len(ed)
 paths.extend(path[:-1]);actual_plane_edges.extend(ed.tolist())
assert len(actual_plane_edges)==12437 and len(set(paths))==len(paths) and len(paths)+sum(len(q[1]) for q in loop_caps)==12437
bp=worldP[paths].astype(float);cc=bc[border_lookup[paths]];assert (border_lookup[paths]>=0).all()
# Digital 1m original-terrain cells selected by the authored 24.5m rotated buffer.
lo=box[:2]-24.5;hi=box[2:]+24.5;O=np.array([[lo[0],lo[1]],[hi[0],lo[1]],[hi[0],hi[1]],[lo[0],hi[1]]])@R.T
xl,zl=np.floor(O.min(0)).astype(int);xh,zh=np.ceil(O.max(0)).astype(int)
outer=[int(xl),int(zl),int(xh),int(zh)];manifest['outer_world_xz']=outer
zz,xx=np.mgrid[zl:zh,xl:xh];q=np.c_[xx.ravel()+.5,zz.ravel()+.5]@R
cover=((q>=lo)&(q<=hi)).all(1).reshape(xx.shape);assert int(cover.sum())==114250
G={}
for iz,ix in zip(*np.nonzero(cover)):
 x=xl+ix;z=zl+iz
 for valid,a,b in [(iz==0 or not cover[iz-1,ix],(x,z),(x+1,z)),(ix==cover.shape[1]-1 or not cover[iz,ix+1],(x+1,z),(x+1,z+1)),(iz==cover.shape[0]-1 or not cover[iz+1,ix],(x+1,z+1),(x,z+1)),(ix==0 or not cover[iz,ix-1],(x,z+1),(x,z))]:
  if valid:assert a not in G;G[a]=b
assert len(G)==1682 and len(set(G.values()))==len(G)
st=min(G);path=[st];q=G[st]
while q!=st:path.append(q);q=G[q]
assert len(path)==len(G)
outer_xz=np.asarray(path,dtype=float);outer_boundary=np.c_[outer_xz[:,0],h(outer_xz[:,0],outer_xz[:,1]),outer_xz[:,1]]
outer_boundary=np.vstack((outer_boundary,outer_boundary[0]))
# Keep a genuine old-DTM outer band: 22m convex rotated join then exact
# original grid cells until the digital 24.5m staircase. No radial loft enters
# the staircase concavities. Every old triangle is clipped linearly, never resampled.
join_box=box+np.array([-22.,-22.,22.,22.]);Juv=np.array([[join_box[0],join_box[1]],[join_box[2],join_box[1]],[join_box[2],join_box[3]],[join_box[0],join_box[3]]]);J=Juv@R.T
planes=((0,join_box[0],True),(0,join_box[2],False),(1,join_box[1],True),(1,join_box[3],False))
def clip_half(poly,axis,lim,positive):
 if len(poly)<3:return []
 out=[]
 for a,b in zip(poly,poly[1:]+poly[:1]):
  da=((a[[0,2]]@R)[axis]-lim)*(1 if positive else -1);db=((b[[0,2]]@R)[axis]-lim)*(1 if positive else -1)
  if da>=0:out.append(a)
  if (da>=0)!=(db>=0):out.append(a+(b-a)*(da/(da-db)))
 return out
band_v=[];band_f=[];band_skipped_zero=0
for iz,ix in zip(*np.nonzero(cover)):
 x=xl+ix;z=zl+iz;q=np.array([[x,z],[x+1,z],[x,z+1],[x+1,z+1]],float);uv=q@R
 if ((uv>=join_box[:2])&(uv<=join_box[2:])).all():continue
 pp=np.c_[q[:,0],h(q[:,0],q[:,1]),q[:,1]]
 for ids0 in ((0,1,2),(1,3,2)):
  poly=[pp[i] for i in ids0]
  # Do not let an extension of a join plane split original DTM triangles
  # that have no intersection with the actual convex join polygon.
  core=poly
  for axis,lim,positive in planes:core=clip_half(core,axis,lim,positive)
  area=0. if len(core)<3 else abs(sum(a[0]*b[2]-b[0]*a[2] for a,b in zip(core,core[1:]+core[:1])))*.5
  if area<1e-12:
   off=len(band_v);band_v.extend(np.asarray(poly,np.float32));band_f.append((off,off+1,off+2));continue
  for axis,lim,positive in planes:
   outside=clip_half(poly,axis,lim,not positive);poly=clip_half(poly,axis,lim,positive)
   if len(outside)>=3:
    for i in range(1,len(outside)-1):
     a,b,c=np.array([outside[0],outside[i],outside[i+1]],np.float32)
     if np.linalg.norm(np.cross((b-a).astype(float),(c-a).astype(float)))<=1e-10:band_skipped_zero+=1;continue
     off=len(band_v);band_v.extend((a,b,c));band_f.append((off,off+1,off+2))
   if len(poly)<3:break
BV,binv=np.unique(np.asarray(band_v,np.float32),axis=0,return_inverse=True);BF=binv[np.asarray(band_f,np.int32)].astype(np.int32)
assert not ((BF[:,0]==BF[:,1])|(BF[:,1]==BF[:,2])|(BF[:,0]==BF[:,2])).any()
BE=np.sort(np.vstack((BF[:,[0,1]],BF[:,[1,2]],BF[:,[2,0]])),axis=1);ue,c=np.unique(BE,axis=0,return_counts=True);bo=ue[c==1]
# Actual band inner boundary from exact clipped terrain triangles, ordered by side.
BUV=BV[:,[0,2]].astype(float)@R;join_path=[];join_edges=[]
for side,(axis,lim) in enumerate(((1,join_box[1]),(0,join_box[2]),(1,join_box[3]),(0,join_box[0]))):
 mask=np.abs(BUV[:,axis]-lim)<1.e-4;edges=bo[mask[bo].all(1)];g=defaultdict(list)
 for a,b in edges:g[int(a)].append(int(b));g[int(b)].append(int(a))
 ends=[k for k in g if len(g[k])==1];assert len(ends)==2 and max(map(len,g.values()))==2,(side,len(ends),len(edges))
 st=min(ends,key=lambda i:np.linalg.norm(BV[i,[0,2]]-J[side]));path=[st];prev=-1
 while True:
  candidates=[q for q in g[path[-1]] if q!=prev]
  if not candidates:break
  nxt=candidates[0];assert nxt not in path;prev=path[-1];path.append(nxt)
 assert len(path)==len(g) and np.linalg.norm(BV[path[0],[0,2]]-J[side])<.001 and np.linalg.norm(BV[path[-1],[0,2]]-J[(side+1)%4])<.001
 join_path.extend(path[:-1]);join_edges.extend(edges.tolist())
def _k(a,b):
 a,b=tuple(a.astype(float)),tuple(b.astype(float));return (a,b) if a<=b else (b,a)
_expected={_k(a,b) for a,b in zip(outer_boundary[:-1].astype(np.float32),outer_boundary[1:].astype(np.float32))}|{_k(BV[a],BV[b]) for a,b in join_edges}
_actual={_k(BV[a],BV[b]) for a,b in bo}
# Exact DTM polygon complement can split a shared original triangle edge on
# one side only. Split the opposite original planar triangle at that *existing*
# clipped vertex. No vertex moves, no gap filling, no changed raster outer edge.
band_tjunction_splits=0;band_tjunction_max_error=0.
while _actual!=_expected:
 assert not (_expected-_actual),'actual prescribed source/DTM boundary edge missing'
 extra={tuple(map(int,e)) for e in bo if _k(BV[e[0]],BV[e[1]]) not in _expected}
 adj=defaultdict(set)
 for a,b in extra:adj[a].add(b);adj[b].add(a)
 found=False
 for a,c in sorted(extra,key=lambda e:-np.linalg.norm(BV[e[0]]-BV[e[1]])):
  for b in sorted(adj[a]&adj[c]):
   v=BV[c].astype(float)-BV[a];u=BV[b].astype(float)-BV[a];t=float(np.dot(u,v)/np.dot(v,v));err=float(np.linalg.norm(u-v*t))
   if not (0<t<1 and err<.0002):continue
   faces=np.flatnonzero(np.any(BF==a,axis=1)&np.any(BF==c,axis=1));assert len(faces)==1
   fi=int(faces[0]);f=BF[fi];edges=[(int(f[j]),int(f[(j+1)%3]),int(f[(j+2)%3])) for j in range(3)]
   aa,cc0,dd=next(e for e in edges if {e[0],e[1]}=={a,c})
   BF=np.vstack((np.delete(BF,fi,axis=0),np.array([[aa,b,dd],[b,cc0,dd]],np.int32)))
   band_tjunction_splits+=1;band_tjunction_max_error=max(band_tjunction_max_error,err);found=True;break
  if found:break
 assert found,('unresolved exact old-DTM internal band edges',list(_actual-_expected)[:12])
 BE=np.sort(np.vstack((BF[:,[0,1]],BF[:,[1,2]],BF[:,[2,0]])),axis=1);ue,c=np.unique(BE,axis=0,return_counts=True);bo=ue[c==1];_actual={_k(BV[a],BV[b]) for a,b in bo}
assert _actual==_expected and band_tjunction_splits==4
print('ACTUAL exact planar DTM T-junction splits',band_tjunction_splits,'max existing point interpolation error m',band_tjunction_max_error,flush=True)
assert len(join_path)==len(join_edges) and len(bo)==1682+len(join_edges),(len(join_path),len(join_edges),len(bo),1682+len(join_edges),len(BV),len(BF),band_skipped_zero)
op=BV[join_path].astype(float)
print('ACTUAL EXACT OUTER DTM BAND',len(BV),len(BF),'join edges',len(join_edges),'zero-area clipping triangles omitted',band_skipped_zero,flush=True)
def isotonic(y):
 means=[];counts=[]
 for q in y:
  means.append(float(q));counts.append(1)
  while len(means)>1 and means[-2]>means[-1]:
   n=counts[-2]+counts[-1];m=(means[-2]*counts[-2]+means[-1]*counts[-1])/n;means[-2:]=[m];counts[-2:]=[n]
 return np.repeat(means,counts)
def param(path):
 p=np.vstack((path,path[0]));q=p[:,[0,2]]-center;ang=np.unwrap(np.arctan2(q[:,1],q[:,0]));raw=(ang-ang[0])/(2*np.pi);raw[-1]=1.
 arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];length=arc[-1];arc/=length
 iso=isotonic(raw);iso=(iso-iso[0])/(iso[-1]-iso[0]);par=.998*iso+.002*arc;par[0]=0.;par[-1]=1.;assert (np.diff(par)>0).all()
 return p,par,arc,float(length),float(np.max(np.maximum.accumulate(raw)-raw)*2*np.pi)
bp,sp,sa,sl,sback=param(bp);op,opar,oa,ol,oback=param(op);cc=np.vstack((cc,cc[0]))
# Exact original color at the edge; localized smoothed tint fades within six metres.
fine=np.linspace(0,1,int(np.ceil(sl/.5))+1);cf=np.stack([np.interp(fine,sa,cc[:,i]) for i in range(3)],axis=1);cf=gaussian_filter1d(cf,sigma=4,axis=0,mode='wrap')
def interp(p,t,tt):return np.stack([np.interp(tt,t,p[:,i]) for i in range(p.shape[1])],axis=1)
ring_count=18;uniform=np.linspace(0,1,int(np.ceil(max(sl,ol)*1.5))+1)
params=[sp,np.unique(np.r_[sp,uniform])]+[uniform]*(ring_count-3)+[np.unique(np.r_[uniform,opar]),opar]
assert len(params)==ring_count+1
verts=[];cols=[];tri=[];ids=[];max_res=0.;width_min=1.e9;width_max=0.;max_added_grade=0.
residual=bp[:,1]-h(bp[:,0],bp[:,2])
for k,tt in enumerate(params):
 r=k/ring_count;s=interp(bp,sp,tt);o=interp(op,opar,tt);xz=s[:,[0,2]]*(1-r)+o[:,[0,2]]*r
 delta=np.interp(tt,sp,residual);width=np.linalg.norm(o[:,[0,2]]-s[:,[0,2]],axis=1);width_min=min(width_min,float(width.min()));width_max=max(width_max,float(width.max()));max_res=max(max_res,float(np.max(np.abs(delta))));max_added_grade=max(max_added_grade,float(np.max(np.degrees(np.arctan(np.abs(delta)/np.maximum(width,1.e-5))))))
 y=h(xz[:,0],xz[:,1])+delta*(1-r);vv=np.c_[xz[:,0],y,xz[:,1]]
 if k==0:vv=bp.copy()
 if k==ring_count:vv=op.copy()
 d=np.linalg.norm(vv[:,[0,2]]-s[:,[0,2]],axis=1);raw=interp(cc,sp,tt);smooth=interp(cf,fine,np.interp(tt,sp,sa));blend=np.clip(d/1.5,0,1);color=raw*(1-blend[:,None])+smooth*blend[:,None]
 alpha=np.clip(1.-d/6.,0,1);alpha=alpha*alpha*(3-2*alpha)
 if k==0:color=cc.copy();alpha=np.ones(len(cc))
 if k==ring_count:alpha=np.zeros(len(vv))
 rid=np.arange(len(verts),len(verts)+len(tt)-1);ids.append(np.r_[rid,rid[0]]);verts.extend(vv[:-1].astype(np.float32).tolist());cols.extend(np.c_[color[:-1],alpha[:-1]].astype(np.float32).tolist())
for k in range(ring_count):
 ta=params[k];tb=params[k+1];aa=ids[k];bb=ids[k+1];i=0;j=0
 while i<len(aa)-1 or j<len(bb)-1:
  u=ta[i+1] if i<len(aa)-1 else np.inf;w=tb[j+1] if j<len(bb)-1 else np.inf
  if u<=w:tri.append((int(aa[i]),int(bb[j]),int(aa[i+1])));i+=1
  else:tri.append((int(aa[i]),int(bb[j]),int(bb[j+1])));j+=1
# Separate minimal planar closure of real cross-section loops, not invented source rock.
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
cap_area=0.;cap_tris=0
for side,loop in loop_caps:
 lp=worldP[loop];lc=bc[border_lookup[loop]];d=I[(side+1)%4]-I[side];d=d/np.linalg.norm(d);along=(lp[:,[0,2]]-I[side])@d
 cf,area=cap_faces(np.c_[along,lp[:,1]].astype(float));st=len(verts);verts.extend(lp.tolist());cols.extend(np.c_[lc,np.ones(len(loop))].astype(np.float32).tolist())
 outward=np.array([d[1],0.,-d[0]])
 for i,j,k in cf:
  a,b,c=lp[i],lp[j],lp[k]
  if float(np.dot(np.cross(b-a,c-a),outward))>0:i,k=k,i
  tri.append((st+i,st+j,st+k))
 cap_area+=area;cap_tris+=len(cf)
print('ACTUAL AUTHORED CROSS-SECTION LOOP CAPS',len(loop_caps),cap_tris,cap_area,flush=True)
# Exact old-DTM outer band shares the radial join and exterior grid edges.
start_band=len(verts);verts.extend(BV.tolist());cols.extend(np.zeros((len(BV),4),np.float32).tolist());tri.extend((BF+start_band).tolist())
C0=np.asarray(verts,dtype=np.float32);CC0=np.asarray(cols,dtype=np.float32);CF0=np.asarray(tri,dtype=np.int32)
C,inv=np.unique(C0,axis=0,return_inverse=True);CF=inv[CF0].astype(np.int32);CC=np.zeros((len(C),4),np.float64);cn=np.zeros(len(C),np.int32)
np.add.at(CC,inv,CC0);np.add.at(cn,inv,1);CC=(CC/cn[:,None]).astype(np.float32)
zero=(CF[:,0]==CF[:,1])|(CF[:,1]==CF[:,2])|(CF[:,0]==CF[:,2]);collapsed=int(zero.sum());CF=CF[~zero]
face_norm=-np.cross(C[CF[:,1]]-C[CF[:,0]],C[CF[:,2]]-C[CF[:,0]])
assert not (np.linalg.norm(face_norm,axis=1)<=1e-12).any(),'authored noncoincident zero-area collar'
normals=np.zeros_like(C)
for k in range(3):np.add.at(normals,CF[:,k],face_norm)
normals/=np.maximum(np.linalg.norm(normals,axis=1),1e-12)[:,None];assert np.isfinite(normals).all()
outer_height_error=float(np.max(np.abs(outer_boundary[:,1]-h(outer_boundary[:,0],outer_boundary[:,2]))));assert outer_height_error<.0002
print('ACTUAL COLLAR RINGS',len(C),len(CF),'width',width_min,width_max,'max added grade',max_added_grade,'source/outer angular backtrack',sback,oback,flush=True)
def topology_edges(v,f):
 e=np.vstack((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]])).astype(np.int64)
 key=(np.minimum(e[:,0],e[:,1]).astype(np.uint64)<<np.uint64(32))|np.maximum(e[:,0],e[:,1]).astype(np.uint64)
 _,idx,cnt=np.unique(key,return_counts=True,return_index=True)
 def coordkey(i):
  aa,bb=tuple(v[e[i,0]].astype(float)),tuple(v[e[i,1]].astype(float));return (aa,bb) if aa<=bb else (bb,aa)
 return {coordkey(i) for i in idx[cnt==1]},int((cnt>2).sum())
def edgekey(a,b):
 aa,bb=tuple(a.astype(float)),tuple(b.astype(float));return (aa,bb) if aa<=bb else (bb,aa)
orig_open,orig_nonmanifold=topology_edges(V,F)
cut_keys={edgekey(worldP[a],worldP[b]) for a,b in actual_plane_edges};assert len(cut_keys)==12437 and cut_keys<=orig_open
inherited=orig_open-cut_keys;assert len(inherited)==6,('source inherited original internal open edges',len(inherited))
combo=np.vstack((V,C));comboF=np.vstack((F,CF+len(V)));combined,combo_inv=np.unique(combo,axis=0,return_inverse=True);comboF=combo_inv[comboF].astype(np.int32)
opened,nonmanifold=topology_edges(combined,comboF);expected={edgekey(a,b) for a,b in zip(outer_boundary[:-1].astype(np.float32),outer_boundary[1:].astype(np.float32))}
assert len(expected)==1682 and opened==expected|inherited,('source/collar topology gap',len(opened),len(expected),len(inherited),len(opened-(expected|inherited)),len((expected|inherited)-opened))
assert nonmanifold==orig_nonmanifold,('new nonmanifold seam edges',orig_nonmanifold,nonmanifold)
topology={'original_open_edges':len(orig_open),'exact_original_cut_edges_joined':len(cut_keys),'original_internal_open_edges_retained':len(inherited),'combined_open_edges':len(opened),'exact_DTM_outer_edges':len(expected),'unmatched_edges':0,'original_nonmanifold_edges':orig_nonmanifold,'combined_nonmanifold_edges':nonmanifold,'new_nonmanifold_edges':0,'coincident_collar_vertices_welded':len(C0)-len(C),'zero_area_coincident_collar_faces_removed':collapsed}
print('ACTUAL exact source-collar topology',topology,flush=True)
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
assert (counts.reshape(H,W)[cover]>0).all(),"unsupported runtime covered query cell"
def query(x,z,spread=False):
 i=min(W-1,max(0,int(np.floor(x-xl))));j=min(H-1,max(0,int(np.floor(z-zl))));k=j*W+i;p=allv[allf[face[offset[k]:offset[k+1]]]]
 a,b,c=p[:,0],p[:,1],p[:,2]
 den=(b[:,2]-c[:,2])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,2]-c[:,2]);ok=np.abs(den)>1e-9;den=np.where(ok,den,1)
 u=((b[:,2]-c[:,2])*(x-c[:,0])+(c[:,0]-b[:,0])*(z-c[:,2]))/den
 v=((c[:,2]-a[:,2])*(x-c[:,0])+(a[:,0]-c[:,0])*(z-c[:,2]))/den
 ok&=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
 if not ok.any():return np.nan
 y=u*a[:,1]+v*b[:,1]+(1-u-v)*c[:,1];return (float(y[ok].max()),float(y[ok].max()-y[ok].min())) if spread else float(y[ok].max())
def footprint_distance(x,z):
 q=np.array([x,z])@R;return float(np.linalg.norm(q-np.clip(q,box[:2],box[2:])))
def mask_has(x,z):
 ix=int(np.floor(x-xl));iz=int(np.floor(z-zl));return 0<=ix<W and 0<=iz<H and bool(cover[iz,ix])
holes=[];fold_cells=[];far_fold=[];unexpected_outside=[];band_error=0.;band_rays=0
for j,i in zip(*np.nonzero(cover)):
 x=xl+i+.5;z=zl+j+.5;hit=query(x,z,True)
 if not isinstance(hit,tuple):holes.append([int(i),int(j)]);continue
 dist=footprint_distance(x,z)
 q=np.array([x,z])@R
 if np.any(q<join_box[:2]) or np.any(q>join_box[2:]):
  band_error=max(band_error,abs(hit[0]-float(h(np.asarray(x),np.asarray(z)))));band_rays+=1
 if dist>0 and hit[1]>.03:
  fold_cells.append([float(x),float(z),dist,hit[1]])
  if dist>3.:far_fold.append([float(x),float(z),dist,hit[1]])
for j,i in zip(*np.nonzero(~cover & (counts.reshape(H,W)>0))):
 x=xl+i+.5;z=zl+j+.5;hit=query(x,z,True)
 if isinstance(hit,tuple):unexpected_outside.append([float(x),float(z),hit[0]])
assert band_error<.001,('exact old-DTM outer band changed',band_error)
assert not holes and not far_fold and not unexpected_outside,('source/collar runtime ray coverage',len(holes),len(far_fold),len(unexpected_outside),holes[:5],far_fold[:5],unexpected_outside[:5])
# Actual dense interior/exterior triangle ray coverage at both exact boundaries.
dense_count=0;dense_holes=[];dense_far_fold=[];dense_outer_holes=[];dense_outer_extra=[];outer_samples=0
for side in range(4):
 a,b=I[side],I[(side+1)%4];d=b-a;outward=np.array([d[1],-d[0]])/np.linalg.norm(d)
 for t in np.linspace(0,1,int(np.linalg.norm(d)*4)+1):
  p=a+d*t
  for radial in [-.25,.25,.5,1.,1.5,2.,2.5,3.,3.25,4.]:
   x,z=p+outward*radial;hit=query(x,z,True);dense_count+=1
   if not isinstance(hit,tuple):dense_holes.append([float(x),float(z),radial]);continue
   if radial>3. and hit[1]>.03:dense_far_fold.append([float(x),float(z),radial,hit[1]])
for a,b in zip(outer_boundary[:-1],outer_boundary[1:]):
 v=b[[0,2]]-a[[0,2]];outward=np.array([v[1],-v[0]])/np.linalg.norm(v)
 for t in [.25,.5,.75]:
  p=a[[0,2]]+v*t
  for d in [.1,.25,.45]:
   x,z=p-outward*d
   if mask_has(x,z):
    hit=query(x,z,True);outer_samples+=1
    if not isinstance(hit,tuple) or hit[1]>.03:dense_outer_holes.append([float(x),float(z)])
   x,z=p+outward*d
   if mask_has(x,z)==False:
    outer_samples+=1;hit=query(x,z,True)
    if isinstance(hit,tuple):dense_outer_extra.append([float(x),float(z)])
assert not dense_holes and not dense_far_fold and not dense_outer_holes and not dense_outer_extra,('dense seam physical support',len(dense_holes),len(dense_far_fold),len(dense_outer_holes),len(dense_outer_extra),dense_holes[:6],dense_far_fold[:6],dense_outer_holes[:6],dense_outer_extra[:6])
def write_bin(name,arrays):
 import struct
 p=base/name;raw=b"".join(np.ascontiguousarray(a).tobytes() for a in arrays);p.write_bytes(zlib.compress(raw,9));return {"name":name,"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"raw_sha256":hashlib.sha256(raw).hexdigest(),"raw_bytes":len(raw),"compressed_bytes":p.stat().st_size}
qfile=write_bin('surface-query.bin',[np.array([len(allv),len(allf),len(offset),len(face)],dtype='<i4'),allv,allf,offset,face.astype('<i4')])
cfile=write_bin('transition-collar.bin',[np.array([len(C),len(CF)],dtype='<i4'),C.astype('<f4'),normals.astype('<f4'),CC.astype('<f4'),CF.astype('<i4')])
maskfile=write_bin('surface-mask.bin',[cover.astype(np.uint8)])
manifest['collar']={'geometry':cfile,'source_policy':'authored radial cross-survey join to convex 22m rotated boundary; exact old-DTM clipped original 1m terrain triangles in outer digital 24.5m band; exact original source edges, exact old-DTM grid exterior. Original boundary photo tint vanishes in six metres, local existing PBR outside. Not new survey.','vertices':len(C),'triangles':len(CF),'source_area_m2':manifest['rotated_inner_area_m2'],'digital_footprint_area_m2':int(cover.sum()),'exact_old_DTM_band_triangles':len(BF),'exact_old_DTM_band_inner_edges':len(join_edges),'exact_old_DTM_band_center_rays':band_rays,'exact_old_DTM_band_height_error_m':band_error,'old_DTM_band_zero_area_clipped_faces_omitted':band_skipped_zero,'old_DTM_band_existing_vertex_tjunction_splits':band_tjunction_splits,'old_DTM_band_tjunction_interpolation_max_error_m':band_tjunction_max_error,'authored_collar_area_m2':float(cover.sum()-manifest['rotated_inner_area_m2']),'exact_source_perimeter_edges_joined':len(cut_keys),'authored_minimal_planar_loop_caps':len(loop_caps),'authored_planar_cap_triangles':cap_tris,'authored_planar_cap_area_m2':cap_area,'topology':topology,'actual_source_outer_angular_backtrack_rad':[sback,oback],'radial_join_width_min_max_m':[width_min,width_max],'source_boundary_residual_abs_p90_max_m':[float(np.percentile(np.abs(residual),90)),max_res],'added_grade_bound_deg':max_added_grade,'exact_outer_height_error_m':outer_height_error,'dense_seam_025m_triangle_rays':dense_count,'dense_seam_holes':len(dense_holes),'dense_seam_multisurface_beyond_3m':len(dense_far_fold),'dense_outer_triangle_rays':outer_samples,'dense_outer_holes':len(dense_outer_holes),'dense_outer_ghost_hits':len(dense_outer_extra),'collar_multisurface_center_cells_within_3m_source_edge':len(fold_cells),'collar_multisurface_center_cells_beyond_3m':len(far_fold)}
manifest['surface_query']={'geometry':qfile,'coverage_mask':maskfile,'source_near_vertices':len(V),'source_near_triangles':len(F),'all_triangles':len(allf),'grid_world_xz':outer,'grid_width':W,'grid_height':H,'candidate_triangle_count':len(face),'max_candidates_per_cell':int(counts.max()),'validated_cell_center_holes':len(holes),'validated_outside_cell_center_ghost_hits':len(unexpected_outside),'launch_actual_mesh_upper_y':query(-12.,0.)}
manifest['geometry_note']='Original source triangles retained inside conservative rotated inset; crossings linearly clipped and original UV interpolated. The separate authored radial cross-survey join extends to the convex rectangle expanded 22m in local rotated axes. Its remaining 2.5m digital-mask band consists of exact original 1m DTM triangles clipped to that convex boundary. Outside the verified digital grid-cell mask, old DTM remains unchanged. No new surveyed geometry is claimed.'
manifest['inner_world_xz_note']='This axis-aligned bounding box only locates the rotated original source inset; actual footprint is rotated_inner_xz_corners and rotated_inner_uv_bounds.'
loft=(box[2]-box[0]+44)*(box[3]-box[1]+44)-manifest['rotated_inner_area_m2']
manifest['collar']['authored_radial_loft_projected_area_m2']=float(loft)
manifest['collar']['exact_old_DTM_outer_band_projected_area_m2']=float(manifest['collar']['authored_collar_area_m2']-loft)
manifest['collar']['authored_collar_area_note']='Total replacement footprint outside original photo source; includes authored radial loft and separately exact old-DTM outer band.'
(base/'REGISTERED-MESH.json').write_text(json.dumps(manifest,indent=2)+'\n')
print('ACTUAL COLLAR AND SOURCE QUERY',json.dumps({'collar':manifest['collar'],'surface_query':manifest['surface_query']}),flush=True)
