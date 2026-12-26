import os,json,numpy as np
from PIL import Image
from scipy import ndimage
import sys
# Offline tool: specify folder containing old_tyre_4k.gltf, old_tyre.bin and textures/.
root=sys.argv[1] if len(sys.argv)>1 else '/tmp/tc-tire-assets'
d=json.load(open(root+'/old_tyre_4k.gltf')); raw=open(root+'/old_tyre.bin','rb').read()
def accessor(i):
 a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];c={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
 return np.frombuffer(raw,dtype={5126:'<f4',5123:'<u2'}[a['componentType']],offset=v.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*c).reshape(-1,c)
P,N,UV,I=[accessor(i) for i in range(4)];I=I.reshape(-1,3)
r=np.linalg.norm(P[:,:2],axis=1)
print('r',r.min(),r.max(), 'z',P[:,2].min(),P[:,2].max())
imgs={}
for name in ['diff','nor_gl','arm']:
 imgs[name]=np.asarray(Image.open(root+'/textures/old_tyre_'+name+'_4k.jpg')).astype(np.float32)/255
W=4096; H=1024
def render(kind):
 depth=np.full((H,W),-1e9,np.float32)
 uvmap=np.zeros((H,W,2),np.float32)
 frame=np.zeros((H,W,3,3),np.float32)
 nmap=np.zeros((H,W,3),np.float32)
 for face in I:
  p=P[face];n=N[face];uv=UV[face]
  rho=r[face]
  angular=np.mod(np.arctan2(p[:,1],p[:,0])/(2*np.pi),1)
  if np.ptp(angular)>.5: angular=np.where(angular<.5,angular+1,angular)
  if kind=='crown':
   # z over full visible outer shoulder span of scanned tire.
   q=np.column_stack([angular,(p[:,2]/.165+.5)])
   zdepth=rho
   if rho.mean()<.255:continue
  else:
   sign=1 if kind=='front' else -1
   q=np.column_stack([angular,(rho/.3-.51)/.49])
   zdepth=p[:,2]*sign
   if zdepth.mean()<.015: continue
  # Tangent axes of source scan normal map, preserve orientation per triangle.
  e1=p[1]-p[0];e2=p[2]-p[0];duv1=uv[1]-uv[0];duv2=uv[2]-uv[0]
  det=duv1[0]*duv2[1]-duv1[1]*duv2[0]
  if abs(det)<1e-10:continue
  t=(e1*duv2[1]-e2*duv1[1])/det
  bt=(e2*duv1[0]-e1*duv2[0])/det
  # q normalized texture coordinate center mapping. Raster at sample centers.
  for shift in [-1,0,1]:
   xy=(q+[shift,0])*[W,H]-.5
   low=np.maximum(np.ceil(xy.min(0)).astype(int),[0,0]); high=np.minimum(np.floor(xy.max(0)).astype(int),[W-1,H-1])
   if (high<low).any():continue
   yy,xx=np.mgrid[low[1]:high[1]+1,low[0]:high[0]+1]
   a,b,c=xy
   den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
   if abs(den)<1e-9:continue
   u=((b[1]-c[1])*(xx-c[0])+(c[0]-b[0])*(yy-c[1]))/den
   v=((c[1]-a[1])*(xx-c[0])+(a[0]-c[0])*(yy-c[1]))/den
   w=1-u-v
   z=u*zdepth[0]+v*zdepth[1]+w*zdepth[2]
   use=(u>=-1e-5)&(v>=-1e-5)&(w>=-1e-5)&(z>depth[yy,xx])
   if not use.any():continue
   ys,xs=yy[use],xx[use]; bary=np.column_stack([u[use],v[use],w[use]])
   depth[ys,xs]=z[use]
   uvmap[ys,xs]=bary@uv
   nn=bary@n; nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-8)
   tt=t-nn*np.sum(nn*t,axis=1,keepdims=True);tt/=np.maximum(np.linalg.norm(tt,axis=1,keepdims=True),1e-8)
   bb=np.cross(nn,tt);bb*=np.sign(np.sum(bb*bt,axis=1,keepdims=True))
   frame[ys,xs,0]=tt;frame[ys,xs,1]=bb;frame[ys,xs,2]=nn
   nmap[ys,xs]=nn
 valid=depth>-1e8
 print(kind,'filled',valid.mean(), 'per row',valid.mean(1)[::32])
 # Fill gaps outside actual source scan coverage by nearest valid samples
 # (at edge maps, sampling shader restricts loaded zones; no black seams)
 missing=~valid
 idx=ndimage.distance_transform_edt(missing,return_distances=False,return_indices=True)
 uvmap=uvmap[idx[0],idx[1]]
 frame=frame[idx[0],idx[1]]
 sample={}
 for name,img in imgs.items():
  sy=np.clip(uvmap[:,:,1]*(img.shape[0]-1),0,img.shape[0]-1)
  sx=np.clip(uvmap[:,:,0]*(img.shape[1]-1),0,img.shape[1]-1)
  sample[name]=np.stack([ndimage.map_coordinates(img[:,:,c],[sy,sx],order=1,mode='nearest') for c in range(3)],axis=-1)
 # Transform texture tangent-space normals from source UV orientation into
 # azimuth/bitangent basis. Remove the source low-poly mesh normal component
 # so target procedural geometry supplies its actual base normal, not scan
 # silhouette. Keep normal perturbation projected around original base.
 src=sample['nor_gl']*2-1
 # glTF texture V down; for Blender exported glTF normalTexture, y sign is
 # encoded via computed source tangent handedness. Convert to canonical
 # azimuth tangent, bitangent cross(N,T) convention.
 theta=(np.arange(W)+.5)/W*2*np.pi
 t0=np.stack([-np.sin(theta),np.cos(theta),np.zeros(W)],-1)[None,:,:]
 base=frame[:,:,2];tt=t0-base*np.sum(base*t0,axis=-1,keepdims=True);tt/=np.maximum(np.linalg.norm(tt,axis=-1,keepdims=True),1e-8)
 bb=np.cross(base,tt)
 world=np.sum(frame*src[...,None],axis=-2)
 normal=np.stack([np.sum(world*tt,axis=-1),np.sum(world*bb,axis=-1),np.sum(world*base,axis=-1)],-1)
 normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-8)
 sample['nor_gl']=normal*.5+.5
 for name,img in sample.items():
  Image.fromarray(np.uint8(np.clip(img*255+.5,0,255))).save(f'{root}/{kind}-{name}.png')
 np.savez_compressed(root+'/'+kind+'-valid.npz',valid=valid)
for kind in ['crown','front','back']:render(kind)
