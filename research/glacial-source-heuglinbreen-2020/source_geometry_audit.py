import numpy as np,pathlib,json,hashlib
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
root=pathlib.Path("native-terrain-review/glacial-source-heuglinbreen-2020");p=root/"Heuglinbreen_Spring_2020_Model.obj"
v=np.empty((931935,6),np.float32);uv=np.empty((931300,2),np.float32);f=np.empty((1846955,3),np.int32);ft=np.empty((1846955,3),np.int32);nv=nu=nf=0
with p.open() as s:
 for l in s:
  if l.startswith("v "):v[nv]=[float(x) for x in l.split()[1:]];nv+=1
  elif l.startswith("vt "):uv[nu]=[float(x) for x in l.split()[1:]];nu+=1
  elif l.startswith("f "):
   toks=[x.split("/") for x in l.split()[1:]];assert len(toks)==3 and all(len(x)==2 for x in toks)
   f[nf]=[int(x[0])-1 for x in toks];ft[nf]=[int(x[1])-1 for x in toks];nf+=1
assert (nv,nu,nf)==(len(v),len(uv),len(f));assert f.min()>=0 and f.max()<len(v) and ft.min()>=0 and ft.max()<len(uv)
for name,a in [("vertices",v),("uv",uv),("faces",f),("face_uv",ft)]:np.save(root/(name+".npy"),a)
print("actual vertices",v.shape,"uv",uv.shape,uv.min(0),uv.max(0),"faces",f.shape,"bounds",v[:,:3].min(0),v[:,:3].max(0),flush=True)
print("XYZ quantiles",np.percentile(v[:,:3],[1,10,50,90,99],axis=0),flush=True)
a=v[f[:,0],:3];b=v[f[:,1],:3];c=v[f[:,2],:3];cross=np.cross(b-a,c-a);areas=.5*np.linalg.norm(cross,axis=1);print("area m² quantiles",np.percentile(areas,[0,1,5,10,50,90,99,100]),flush=True)
# Source-derived normals area-weighted; source OBJ had no stored vn.
norm=np.zeros((len(v),3),np.float32)
for i in range(3):np.add.at(norm,f[:,i],cross)
length=np.linalg.norm(norm,axis=1);good=length>1e-10;norm[good]/=length[good,None];np.save(root/"derived_normals.npy",norm)
# Mesh components from actual triangle edges, no fabricated closure.
edge=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);g=coo_matrix((np.ones(len(edge),np.uint8),(edge[:,0],edge[:,1])),shape=(len(v),len(v))).tocsr()
k,labels=connected_components(g,directed=False);counts=np.bincount(labels);print("components",k,"largest",np.sort(counts)[-20:][::-1],flush=True)
for i in np.argsort(counts)[-15:][::-1]:
 m=labels==i;pts=v[m,:3];print("component",i,counts[i],"source span",np.ptp(pts,axis=0),"RGB",v[m,3:6].mean(0),"center",pts.mean(0),flush=True)
# Survey actual dense candidates with real measured relief and blue/white source
# vertex colours. A crop is surface only until topology proves closed.
tree=cKDTree(v[:,:2]);rng=np.random.default_rng(42);indices=np.flatnonzero((v[:,3]>.3)&(v[:,5]-v[:,3]>.035)&(v[:,2]>5)&good);sample=rng.choice(indices,min(14000,len(indices)),replace=False);rs=[]
for i in sample:
 idx=np.asarray(tree.query_ball_point(v[i,:2],5.0))
 if len(idx)<150:continue
 pts=v[idx];rad=np.linalg.norm(pts[:,:2]-v[i,:2],axis=1);inside=pts[rad<2.1];outer=pts[rad>=4.0]
 if len(inside)<15 or len(outer)<20:continue
 rel=float(np.percentile(inside[:,2],85)-np.percentile(outer[:,2],50));relief=float(np.percentile(pts[:,2],95)-np.percentile(pts[:,2],5));rgb=pts[:,3:6];blue=np.mean((rgb[:,2]-rgb[:,0]>.035)&(rgb[:,0]>.25));rough=np.mean(np.abs(norm[idx,2])<.7)
 if rel<.8 or relief<1.6 or blue<.55:continue
 score=rel*.9+relief*.3+rough*3+blue*2+min(len(idx)/300,3);rs.append((score,i,len(idx),rel,relief,rough,blue))
chosen=[]
for row in sorted(rs,reverse=True):
 _,i,*_=row
 if any(np.linalg.norm(v[i,:2]-v[j,:2])<12 for _,j,*_ in chosen):continue
 chosen.append(row)
 if len(chosen)==15:break
for score,i,count,rel,relief,rough,blue in chosen:print("candidate",i+1,"XYZ",v[i,:3].tolist(),"verts",count,"prominence",round(rel,2),"relief",round(relief,2),"steep",round(rough,2),"ice-blue",round(blue,2),"RGB",v[i,3:6].tolist(),"rank",round(score,2),flush=True)
(root/"candidate-source-audit.json").write_text(json.dumps({"actual_vertices":len(v),"actual_uv":len(uv),"actual_faces":len(f),"actual_source_normals":0,"derived_normals":True,"xyz_bounds":[v[:,:3].min(0).tolist(),v[:,:3].max(0).tolist()],"source_candidate_rows":[[float(s),int(i+1),int(c),float(r),float(rel),float(rough),float(blue)] for s,i,c,r,rel,rough,blue in chosen]},indent=2)+"\n")
