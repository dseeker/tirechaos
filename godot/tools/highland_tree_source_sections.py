import numpy as np,json,struct,os
from pathlib import Path
ROOT=Path(os.environ.get('HIGHLAND_DECODED_MODELS','godot/assets/highland_playable_forest'))
def source_model(id,lod):
 p=ROOT/id/f'{id}_lod{lod}.glb';b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);bin=b[28+n:]
 def read(idx):
  a=j['accessors'][idx];v=j['bufferViews'][a['bufferView']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];dt=np.dtype({5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]);stride=v.get('byteStride',dt.itemsize*n);off=v.get('byteOffset',0)+a.get('byteOffset',0);return np.ndarray((a['count'],n),dtype=dt,buffer=bin,offset=off,strides=(stride,dt.itemsize)).copy()
 allv=[];bark=[]
 for node in j['nodes']:
  assert 'rotation' not in node and 'matrix' not in node
  if 'mesh' not in node:continue
  name=node['name']
  for pr in j['meshes'][node['mesh']]['primitives']:
   pos=read(pr['attributes']['POSITION'])*np.array(node.get('scale',[1]*3))+np.array(node.get('translation',[0]*3));allv.append(pos)
   mat=j['materials'][pr['material']]['name']
   if (name.startswith('trunk') or name.startswith('base') or name.startswith('stems')) and 'bark' in mat:
    bark.append(pos[read(pr['indices']).ravel().reshape(-1,3)])
 verts=np.concatenate(allv);return verts.min(0),verts.max(0),np.concatenate(bark)
def section(tris,y):
 out=[]
 for ij in [(0,1),(1,2),(2,0)]:
  a=tris[:,ij[0],:];b=tris[:,ij[1],:];valid=((a[:,1]<y)&(b[:,1]>=y))|((b[:,1]<y)&(a[:,1]>=y));ix=np.flatnonzero(valid)
  pts=np.full((len(tris),2),np.nan)
  frac=(y-a[ix,1])/(b[ix,1]-a[ix,1]);pts[ix]=a[ix][:,[0,2]]+(b[ix][:,[0,2]]-a[ix][:,[0,2]])*frac[:,None];out.append(pts)
 a=np.stack(out,axis=1);return a[np.sum(np.isfinite(a[:,:,0]),axis=1)==2][:,:,:].reshape(-1,3,2) if False else np.array([row[np.isfinite(row[:,0])] for row in a if np.sum(np.isfinite(row[:,0]))==2])
def center_segments(s):
 # Main ring nearest origin; find connected segment endpoint graph.
 if len(s)==0:return []
 pts=s.reshape(-1,2);rounded=np.round(pts,4);_,idx=np.unique(rounded,return_inverse=True,axis=0);edges=idx.reshape(-1,2);parent=np.arange(idx.max()+1)
 def root(i):
  while parent[i]!=i:parent[i]=parent[parent[i]];i=parent[i]
  return i
 for i,j in edges:
  a=root(i);b=root(j)
  if a!=b:parent[b]=a
 groups={}
 for k,(i,j) in enumerate(edges):groups.setdefault(root(i),[]).append(k)
 result=[]
 for ids in groups.values():
  x=s[ids];a=x.reshape(-1,2);lo=a.min(0);hi=a.max(0);c=(lo+hi)/2
  if len(ids)<4 or min(hi-lo)<.01:continue
  result.append((c,(hi-lo)/2,x))
 return sorted(result,key=lambda r:np.linalg.norm(r[0]))
if __name__=='__main__':
 for id in ['grey-alder','rowan','silver-birch','norway-spruce','scots-pine']:
  for lod in range(3):
   lo,hi,b=source_model(id,lod);print(id,lod,'source bbox',np.round(lo,3),np.round(hi-lo,3))
   for frac in [.025,.04,.06,.08,.12,.18]:
    y=lo[1]+(hi[1]-lo[1])*frac;t=center_segments(section(b,y))
    print(frac,[(np.round(c,3).tolist(),np.round(r,3).tolist(),len(s)) for c,r,s in t[:3]])
