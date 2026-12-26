"""Generate representative canopy sections strictly from existing mapped class5.
No surveyed individual tree or height claim. Requires only baked classes + NumPy.
"""
import argparse, hashlib, json, math, struct, zlib
from pathlib import Path
import numpy as np
def sha(a):return hashlib.sha256(a).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('dataset',type=Path);a=p.parse_args()
 mpath=a.dataset/'manifest.json';m=json.loads(mpath.read_text())
 raw=zlib.decompress((a.dataset/'classes.bin').read_bytes())
 assert sha(raw)==m['files']['classes.bin']['raw_sha256']
 c=np.frombuffer(raw,dtype=np.uint8).reshape(1500,1500)
 mask=c==5;step=3
 records=bytearray();n=0;orientation=[]
 # 6m cells, representative actual class-5 pixel, orientation estimated
 # by local covariance of the actual hedge footprint, not a row lattice.
 for z in range(0,1500,step):
  for x in range(0,1500,step):
   candidates=np.argwhere(mask[z:z+step,x:x+step])
   if not len(candidates):continue
   j,i=candidates[np.argmin(np.sum((candidates-1.)**2,axis=1))]
   zz,xx=z+int(j),x+int(i)
   lo_z=max(0,zz-5);hi_z=min(1500,zz+6);lo_x=max(0,xx-5);hi_x=min(1500,xx+6)
   nz,nx=np.where(mask[lo_z:hi_z,lo_x:hi_x])
   if len(nx)>3:
    v=np.stack([nx,nz],axis=1).astype(float);v-=v.mean(axis=0)
    cov=v.T@v
    values,axes=np.linalg.eigh(cov);axis=axes[:,-1]
    angle=math.atan2(axis[1],axis[0])%math.pi
    confidence=float((values[-1]-values[0])/max(1.,values.sum()))
   else:
    angle=0.;confidence=0.
   # In broad polygons no line orientation is inferred; random but stable
   # botanical variation rather than claiming exact shape from coarse class.
   if confidence<.15:angle=((xx*73856093+zz*19349663)%65521)/65521*math.pi
   qx,qz=2*xx-2701,2*zz-329;h=round(angle/math.pi*255)
   records.extend(struct.pack('<hhB',qx,qz,h));n+=1
   orientation.append(confidence)
 assert len(records)==n*5
 packed=zlib.compress(records,9);(a.dataset/'hedges.bin').write_bytes(packed)
 m['files']['hedges.bin']={'raw_size':len(records),'sha256':sha(packed),'raw_sha256':sha(records)}
 m['hedges']={'count':n,'record_bytes':5,'schema':'i16_le world_x, i16_le world_z, uint8 orientation over pi','cell_m':6,'class_id':5,'orientation_median_confidence':float(np.median(orientation)),'placement_note':'representative actual classified pixel, authored vegetation geometry/height, nonblocking'}
 mpath.write_text(json.dumps(m,separators=(',',':'))+'\n')
 print('hedge cells',n,'compressed bytes',len(packed),'median orientation confidence',np.median(orientation))
if __name__=='__main__':main()
