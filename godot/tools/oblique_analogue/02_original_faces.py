import zipfile,numpy as np,json,hashlib
from pathlib import Path
from PIL import Image
from io import BytesIO
D=Path(__import__('sys').argv[1]);v=np.load(D/'v.npy');n=np.load(D/'n.npy');t=np.load(D/'t.npy');cx,cy,cz=95,-25,185
m=(abs(v[:,0]-cx)<8)&(abs(v[:,1]-cy)<5)&(abs(v[:,2]-cz)<5);a=v[m];p=np.linalg.lstsq(np.c_[a[:,1]-cy,a[:,2]-cz,np.ones(len(a))],a[:,0],rcond=None)[0];r=v[:,0]-(np.c_[v[:,1]-cy,v[:,2]-cz,np.ones(len(v))]@p);m &= abs(r)<1.5
z=zipfile.ZipFile(D/'CVM_mesh_textured_20220718.zip');f=z.open(next(n for n in z.namelist() if n.endswith('.obj')));faces=[];buf=[]
def flush():
 if not buf:return
 a=np.fromstring(b''.join(buf).replace(b'/',b' ').decode(),sep=' ',dtype=np.int32).reshape(-1,3,3)-1
 faces.extend(a[m[a[:,:,0]].all(1)].tolist());buf.clear()
for l in f:
 if l.startswith(b'f '):
  buf.append(l[2:]);
  if len(buf)>=100000:flush()
flush();faces=np.array(faces);print('faces',faces.shape,'normal index same',np.all(faces[:,:,0]==faces[:,:,2]));print('uv range',t[faces[:,:,1]].min((0,1)),t[faces[:,:,1]].max((0,1)));print('uv distinct',len(np.unique(faces[:,:,1])));np.save(D/'faces.npy',faces)
# Preserve original indexed face, per-corner UV seams, and source colors. Use compact texture crop.
uv=t[faces[:,:,1]]; mi=uv.min((0,1));mx=uv.max((0,1));im=Image.open(BytesIO(z.read(next(n for n in z.namelist() if n.endswith('.jpg')))));W,H=im.size;left=max(0,int(mi[0]*W)-3);right=min(W,int(np.ceil(mx[0]*W))+3);top=max(0,int((1-mx[1])*H)-3);bottom=min(H,int(np.ceil((1-mi[1])*H))+3);print('texture crop',left,top,right,bottom);im.crop((left,top,right,bottom)).thumbnail((1024,1024))
