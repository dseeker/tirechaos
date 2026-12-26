import sys,zipfile,hashlib,array,pathlib,json,numpy as np
from pyproj import Transformer
from scipy.ndimage import distance_transform_edt
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
src=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);assert hashlib.sha256(src.read_bytes()).hexdigest()=="171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638"
z=zipfile.ZipFile(src);obj=next(n for n in z.namelist() if n.endswith(".obj"));vt=array.array("d");faces=array.array("I")
with z.open(obj) as f:
 for line in f:
  if line.startswith(b"v "):vt.extend(map(float,line.split()[1:4]))
  elif line.startswith(b"f "):
   for c in line.split()[1:]:faces.append(int(c.split(b"/",1)[0])-1)
V=np.frombuffer(vt,dtype=np.float64).reshape(-1,3);F=np.frombuffer(faces,dtype=np.uint32).reshape(-1,3)
e,n=Transformer.from_crs(32633,6708,always_xy=True).transform(V[:,0],V[:,1]);P=np.c_[e-306370.,V[:,2]-50.36181640625-1100.,5141033.-n]
# Exact original topological edges, no position-based tolerance.
N=len(V);edges=np.empty(len(F)*3,np.uint64)
for j,(a,b) in enumerate(((0,1),(1,2),(2,0))):
 u=F[:,a];v=F[:,b];edges[j*len(F):(j+1)*len(F)]=np.minimum(u,v).astype(np.uint64)*N+np.maximum(u,v)
edges.sort();change=np.r_[True,edges[1:]!=edges[:-1],True];first=np.flatnonzero(change);counts=np.diff(first);k=edges[first[:-1]]
openk=k[counts==1];non=k[counts>2];edge=np.c_[openk//N,openk%N].astype(np.int32)
verts,inv=np.unique(edge.ravel(),return_inverse=True);ei=inv.reshape(-1,2);degree=np.bincount(ei.ravel(),minlength=len(verts));A=coo_matrix((np.ones(len(ei)*2,np.uint8),(np.r_[ei[:,0],ei[:,1]],np.r_[ei[:,1],ei[:,0]])),shape=(len(verts),len(verts))).tocsr()
nc,lab=connected_components(A,directed=False);sizes=np.bincount(lab);groups=[]
for c in np.argsort(sizes)[::-1]:
 vi=verts[lab==c];mask=lab[ei[:,0]]==c;ee=edge[mask];p=P[vi];length=float(np.linalg.norm(P[ee[:,0]]-P[ee[:,1]],axis=1).sum());projected=float(np.linalg.norm(P[ee[:,0]][:,[0,2]]-P[ee[:,1]][:,[0,2]],axis=1).sum());deg=np.bincount(degree[lab==c]).tolist()
 groups.append({"id":int(c),"vertices":len(vi),"edges":len(ee),"degree_counts":deg,"bounds_world":[p.min(0).tolist(),p.max(0).tolist()],"3d_length_m":length,"projected_length_m":projected})
coverage=np.load(out/'coverage.npz');x0,z0,x1,z1=coverage['world_bounds'];valid=coverage['valid'];dist=distance_transform_edt(valid)/4
q=P[verts];ix=np.clip(np.rint((q[:,0]-x0)*4).astype(int),0,valid.shape[1]-1);iz=np.clip(np.rint((q[:,2]-z0)*4).astype(int),0,valid.shape[0]-1)
d=dist[iz,ix];big=lab==sizes.argmax()
# Source natural perimeter may fold inward in projection or contain vertical edges: quantify before collar.
outstats={"source_vertices":len(V),"source_faces":len(F),"unique_topological_edges":len(k),"open_edges":len(edge),"open_vertices":len(verts),"nonmanifold_edges":len(non),"boundary_components":nc,"degree_hist":np.bincount(degree).tolist(),"largest_boundary_fraction_edges":float(sum(lab[ei[:,0]]==sizes.argmax())/len(edge)),"largest_boundary_distance_inside_projected_support_p50_p90_p99_max_m":np.percentile(d[big],[50,90,99,100]).tolist(),"all_open_distance_inside_projected_support_p50_p90_p99_max_m":np.percentile(d,[50,90,99,100]).tolist(),"groups":groups}
print(json.dumps({k:v for k,v in outstats.items() if k!='groups'}),flush=True);print('largest groups',json.dumps(groups[:10]),flush=True)
(out/'BOUNDARY-TOPOLOGY.json').write_text(json.dumps(outstats,indent=2)+'\n');np.savez_compressed(out/'natural-boundary.npz',world_vertices=P[verts],edge_indices=ei,components=lab,source_vertex_indices=verts)
