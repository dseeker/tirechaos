#!/usr/bin/env python3
"""Replay original real Swiss 40m vs 20m emitted fan at all measured 10m posts.
Input exact actual Godot DEM resource raw Float32 posts; no source download.
"""
import argparse,hashlib,json,pathlib
import numpy as np
P=argparse.ArgumentParser();P.add_argument("raw",type=pathlib.Path);P.add_argument("--out",type=pathlib.Path);A=P.parse_args()
raw=A.raw.read_bytes();sha=hashlib.sha256(raw).hexdigest()
assert sha=="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b" and len(raw)==1025*1025*4
source=np.frombuffer(raw,dtype="<f4").reshape(1025,1025).astype("float64")
tiles=np.array([source[z*64:z*64+65,x*64:x*64+65] for z in range(16) for x in range(16)])
def cross(a,b):return a[0]*b[1]-a[1]*b[0]
def emitted_fan(step):
 pred=np.full_like(tiles,np.nan)
 for z in range(0,64,step):
  for x in range(0,64,step):
   ring=[]
   for d in range(0,step,1 if z==0 else step):ring.append((x+d,z))
   for d in range(0,step,1 if x+step==64 else step):ring.append((x+step,z+d))
   for d in range(0,step,1 if z+step==64 else step):ring.append((x+step-d,z+step))
   for d in range(0,step,1 if x==0 else step):ring.append((x,z+step-d))
   c=np.array([x+step//2,z+step//2],float)
   for p in [(px,pz) for pz in range(z,z+step+1) for px in range(x,x+step+1)]:
    p=np.array(p,float);d=p-c
    for a,b in zip(ring,ring[1:]+ring[:1]):
     aa=np.array(a)-c;bb=np.array(b)-c;den=cross(aa,bb);u=cross(d,bb)/den;v=cross(aa,d)/den
     if min(u,v)>=-1e-8 and u+v<=1.00000001:
      pred[:,int(p[1]),int(p[0])]=(1-u-v)*tiles[:,int(c[1]),int(c[0])]+u*tiles[:,a[1],a[0]]+v*tiles[:,b[1],b[0]];break
 assert np.isfinite(pred).all()
 return np.abs(pred-tiles)
def metric(d,step):
 tri=(4*(64//step)**2+4*(64//step)*(step-1))*256
 verts=((64//step)**2)*256+tri
 return {"step":step,"spacing_m":step*10,"tile_local_measured_posts":int(d.size),"mean_abs_m":round(float(d.mean()),6),"rms_m":round(float(np.sqrt(np.mean(d*d))),6),"p95_m":round(float(np.quantile(d,.95)),6),"p99_m":round(float(np.quantile(d,.99)),6),"max_m":round(float(d.max()),6),"exact_posts":int(np.count_nonzero(d<1e-7)),"posts_gt5m":int(np.count_nonzero(d>5)),"posts_gt10m":int(np.count_nonzero(d>10)),"emitted_triangles":tri,"emitted_vertices":verts,"raw_array_bytes_estimate":verts*24+tri*12}
x,y=(emitted_fan(step) for step in (4,2))
r={"source_raw_sha256":sha,"source_credit":"© swisstopo SwissALTI3D 2023","scope":"original geographic 10m DEM, no authored pond modification, source replay not native raster","stock":metric(x,4),"review":metric(y,2),"individual_improved":int(np.count_nonzero(y<x-1e-7)),"individual_worse":int(np.count_nonzero(y>x+1e-7)),"all_tile_mean_improved":bool(np.all(x.mean((1,2))>y.mean((1,2)))),"tile_mean_abs_improvement_m":[round(float(v),6) for v in x.mean((1,2))-y.mean((1,2))]}
assert r["all_tile_mean_improved"] and r["stock"]["emitted_triangles"]==311296 and r["review"]["emitted_triangles"]==1081344 and r["stock"]["raw_array_bytes_estimate"]==12779520 and r["review"]["raw_array_bytes_estimate"]==45219840
s=json.dumps(r,indent=2,sort_keys=True)+"\n"
if A.out:A.out.write_text(s)
print(s,end="")
