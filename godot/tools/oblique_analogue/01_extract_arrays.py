import zipfile,numpy as np
from pathlib import Path
D=Path(__import__('sys').argv[1]);z=zipfile.ZipFile(D/'CVM_mesh_textured_20220718.zip');f=z.open(next(n for n in z.namelist() if n.endswith('.obj')))
V=[];N=[];T=[];buf=[];prev=None;off=np.array([306270,5141060,2000.]);
def flush(p):
 if not buf:return
 if p==b'v':
  a=np.fromstring(b''.join(buf).decode(),sep=' ').reshape(-1,6);a[:,:3]-=off;V.append(a.astype('f'))
 elif p==b'vn':N.append(np.fromstring(b''.join(buf).decode(),sep=' ').reshape(-1,3).astype('f'))
 elif p==b'vt':T.append(np.fromstring(b''.join(buf).decode(),sep=' ').reshape(-1,2).astype('f'))
 buf.clear()
for l in f:
 p,_,s=l.partition(b' ')
 if p!=prev:flush(prev);prev=p;print(p,flush=True)
 if p==b'f':print(l);break
 if p in (b'v',b'vn',b'vt'):
  buf.append(s)
  if len(buf)>=100000:flush(p)
for name,ar in [('v',V),('n',N),('t',T)]:
 a=np.concatenate(ar);np.save(D/(name+'.npy'),a);print(name,a.shape,flush=True)
