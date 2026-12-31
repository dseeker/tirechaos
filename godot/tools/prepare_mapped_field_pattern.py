#!/usr/bin/env python3
'''Derive exact source classified subset and representative class-5 roots.''' 
import argparse, hashlib, json, pathlib, zlib, numpy as np
from scipy.ndimage import label, convolve
P=argparse.ArgumentParser(); P.add_argument('source'); P.add_argument('out'); a=P.parse_args(); out=pathlib.Path(a.out); out.mkdir(parents=True,exist_ok=True)
def sha(b):return hashlib.sha256(b).hexdigest()
raw=zlib.decompress(pathlib.Path(a.source).read_bytes()); assert sha(raw)=='0ef4235e4f24a007803ef4c002854de7db480ce3ff0a496f35bd7991e3c23f90'
c=np.frombuffer(raw,np.uint8).reshape(1500,1500)[200:680,520:1240].copy(); assert sha(c.tobytes())=='75982de1d07662b43898741adf34f34e400dde45f135969ea7ac619cfd9d73bc'
mask=c==5; s=mask.copy()
# Zhang-Suen thinning: no new pixel is ever created; crop edge padded false.
while True:
 removed=0
 for phase in (0,1):
  p=np.pad(s,1); q=[p[0:-2,1:-1],p[0:-2,2:],p[1:-1,2:],p[2:,2:],p[2:,1:-1],p[2:,:-2],p[1:-1,:-2],p[:-2,:-2]]
  n=sum(x.astype(np.uint8) for x in q); t=sum((~q[i]&q[(i+1)%8]).astype(np.uint8) for i in range(8))
  k=(s&(n>=2)&(n<=6)&(t==1)); k &= (~(q[0]&q[2]&(q[4] if phase==0 else q[6]))) & (~((q[2] if phase==0 else q[0])&q[4]&q[6]))
  removed+=int(k.sum());s[k]=False
 if not removed:break
# Preserve any isolated source component erased by thinning, using actual class pixels only.
components,ncomp=label(mask,np.ones((3,3))); present=set(components[s]);
for i in range(1,ncomp+1):
 if i in present:continue
 y,x=np.nonzero(components==i); mid=((x-x.mean())**2+(y-y.mean())**2).argmin();s[y[mid],x[mid]]=True
assert np.all(~s|mask); assert set(components[s])==set(range(1,ncomp+1))
# Actual root coordinate x,z uint16, orientation uint8 from PCA of actual class-5 pixels in 7px neighborhood.
records=bytearray(); ys,xs=np.where(s)
for y,x in zip(ys,xs):
 y0,y1=max(0,y-3),min(480,y+4);x0,x1=max(0,x-3),min(720,x+4); yy,xx=np.where(mask[y0:y1,x0:x1]);
 if len(xx)>=2:
  cov=np.cov(np.stack((xx,yy))); v=np.linalg.eigh(cov)[1][:,-1]; angle=np.arctan2(v[1],v[0])%np.pi
 else:angle=0
 records.extend(int(x).to_bytes(2,'little')+int(y).to_bytes(2,'little')+bytes([round(angle/np.pi*255)%256]))
# Exact digest both packed and uncompressed. Source root positions are representative authored vegetation only.
for name,data in [('classes.bin',c.tobytes()),('hedge_roots.bin',bytes(records))]:
 packed=zlib.compress(data,9);(out/name).write_bytes(packed);print(name,len(data),len(packed),sha(data),sha(packed))
degree=convolve(s.astype(np.uint8),np.ones((3,3),np.uint8),mode='constant')-s
print('roots',len(xs),'components',ncomp,'degree3',int(((degree>=3)&s).sum()),'endpoints',int(((degree==1)&s).sum()))
