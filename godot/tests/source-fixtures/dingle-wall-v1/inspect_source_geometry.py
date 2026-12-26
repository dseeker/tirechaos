import json,struct,pathlib,numpy as np
from PIL import Image,ImageDraw
D=pathlib.Path(__file__).parent
p=D/'nz-wall.glb'; b=p.read_bytes(); n,t=struct.unpack_from('<II',b,12); j=json.loads(b[20:20+n]); k=20+n; n2,t2=struct.unpack_from('<II',b,k); raw=memoryview(b)[k+8:k+8+n2]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]; dt={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]; cols={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]; off=v.get('byteOffset',0)+a.get('byteOffset',0); z=np.dtype(dt).itemsize; stride=v.get('byteStride',cols*z);return np.ndarray((a['count'],cols),dtype=dt,buffer=raw,offset=off,strides=(stride,z)).copy()
vs=[];ns=[];uvs=[];fs=[];off=0
for m in j['meshes']:
 p=m['primitives'][0];v=acc(p['attributes']['POSITION']);f=acc(p['indices']).reshape(-1,3).astype(np.int32);vs.append(v);ns.append(acc(p['attributes']['NORMAL']));uvs.append(acc(p['attributes']['TEXCOORD_0']));fs.append(f+off);off+=len(v)
V=np.concatenate(vs);N=np.concatenate(ns);UV=np.concatenate(uvs);F=np.concatenate(fs);print('actual input arrays',V.shape,N.shape,UV.shape,F.shape,'bounds',V.min(0),V.max(0),'y quantiles',np.quantile(V[:,1],[0,.1,.25,.5,.75,.9,.95,.99,1]));np.savez_compressed(D/'nz-wall-source-arrays.npz',position=V,normal=N,uv=UV,faces=F)
iv=j['images'][0]['bufferView'];v=j['bufferViews'][iv];image=bytes(raw[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]);(D/'nz-wall-source-photo.jpg').write_bytes(image);tex=Image.open(D/'nz-wall-source-photo.jpg');print('actual photo map',tex.size,'bytes',len(image));
# actual top-down point height map, no invented geometry
x0,z0=-300,-490; s=1.;nx=540;nz=1040;X=np.clip(((V[:,0]-x0)/s).astype(int),0,nx-1);Z=np.clip(((V[:,2]-z0)/s).astype(int),0,nz-1);h=np.full((nz,nx),-100.,np.float32);np.maximum.at(h,(Z,X),V[:,1]);filled=h>-99
lo,hi=-25,42;norm=np.clip((h-lo)/(hi-lo),0,1);cols=np.zeros((nz,nx,3),np.uint8);cols[...,0]=np.where(filled,255*np.clip((norm-.3)/.7,0,1),20);cols[...,1]=np.where(filled,255*np.clip(1.-abs(norm-.5)*1.3,0,1),25);cols[...,2]=np.where(filled,255*np.clip((.7-norm)/.7,0,1),30);im=Image.fromarray(cols);d=ImageDraw.Draw(im)
for x in range(-250,241,50):u=int((x-x0)/s);d.line((u,0,u,nz),fill=(160,160,160),width=1);d.text((u+2,2),str(x),fill='white')
for z in range(-450,521,50):v=int((z-z0)/s);d.line((0,v,nx,v),fill=(160,160,160),width=1);d.text((2,v+2),str(z),fill='white')
im.save(D/'nz-wall-topdown-height.png')
