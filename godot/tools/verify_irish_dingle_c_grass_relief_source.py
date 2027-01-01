#!/usr/bin/env python3
"""CPU source proof only: exact geographic owner gate and relative source parallax.
No native raster, measured physical depth, new geometry or gameplay claim."""
import argparse, hashlib, json, zlib
from pathlib import Path
import numpy as np
from PIL import Image
a=argparse.ArgumentParser();a.add_argument("godot",type=Path);a.add_argument("--oid",type=Path);a.add_argument("--out",type=Path);args=a.parse_args();g=args.godot
base=g/"assets/elevation/irish_dingle_c"
raw=zlib.decompress(b"".join(p.read_bytes() for p in sorted(base.glob("classes.*.bin"))))
assert hashlib.sha256(raw).hexdigest()=="5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646"
oid=zlib.decompress((args.oid or g/"assets/elevation/irish_dingle_c_habitat/source_polygon_ids.bin").read_bytes())
assert hashlib.sha256(oid).hexdigest()=="daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a"
classes=np.frombuffer(raw,"<u2").reshape(721,481);ids=np.frombuffer(oid,"<u4").reshape(721,481)
c=classes[:-1,:-1];o=ids[:-1,:-1];support=(o>0)&(c>0)
for i,j in [(1,0),(0,1),(1,1)]:
 support &= (classes[i:720+i,j:480+j]==c)&(ids[i:720+i,j:480+j]==o)
dry=np.isin(c,[1,8,12]);wet=c==22
assert support.sum()==302112 and (support&np.isin(c,[1,8,12,22])).sum()==249082
eligible=support&dry
assert not np.any(eligible&wet) and not np.any(eligible&~support)
manifest=json.loads((base/"manifest.json").read_text())
recipes=[int(i) for p in manifest["authored_seasonal_pond_options"] for i in p["native_triangle_ids"]]
tri=np.repeat(eligible.reshape(-1),2);before=int(np.count_nonzero(tri[recipes]));tri[recipes]=False
assert not np.any(tri[recipes])
def ss(a,b,x):
 q=np.clip((x-a)/(b-a),0,1);return q*q*(3-2*q)
def weight(edge,d,cos,source=True,site=0,wet=False,distant=False):
 return float(source and site==0 and not wet and not distant)*ss(0,16,edge)*(1-ss(6,14,d))*ss(.15,.28,cos)*(1-ss(.90,.995,cos))
assert all(weight(e,d,v,s,i,w,k)==0 for e,d,v,s,i,w,k in [(0,2,.5,True,0,False,False),(-5,2,.5,True,0,False,False),(24,14,.5,True,0,False,False),(24,2,.15,True,0,False,False),(24,2,1.,True,0,False,False),(24,2,.5,False,0,False,False),(24,2,.5,True,1,False,False),(24,2,.5,True,4,False,False),(24,2,.5,True,0,True,False),(24,2,.5,True,0,False,True)])
def sample(img,p):
 u=(p%1)*np.array([img.shape[1],img.shape[0]])-.5;i=np.floor(u).astype(int);f=u-i
 def pix(dx,dy):return img[(i[...,1]+dy)%img.shape[0],(i[...,0]+dx)%img.shape[1]]
 return (pix(0,0)*(1-f[...,0])+pix(1,0)*f[...,0])*(1-f[...,1])+(pix(0,1)*(1-f[...,0])+pix(1,1)*f[...,0])*f[...,1]
def march(h,uv,travel,cos):
 steps=int((12+(6-12)*ss(.25,.90,cos))+.5);prev=1-sample(h,uv);result=np.full(len(uv),1.);live=prev>.0001;result[~live]=0.
 for i in range(1,steps+1):
  d=i/steps;err=1-sample(h,uv+travel*d)-d
  hit=live&(err<=0)
  alpha=np.clip(prev/np.maximum(.0001,prev-err),0,1)
  # Two bounded bracket refinements (actual original mip0 CPU probe).
  lo=np.full(len(uv),(i-1)/steps);hi=np.full(len(uv),i/steps);elo=prev.copy();ehi=err.copy()
  for _ in range(2):
   mid=(lo+hi)*.5;em=1-sample(h,uv+travel*mid[:,None])-mid
   left=em>0;lo=np.where(left,mid,lo);elo=np.where(left,em,elo);hi=np.where(left,hi,mid);ehi=np.where(left,ehi,em)
  alpha=np.clip(elo/np.maximum(.0001,elo-ehi),0,1)
  result[hit]=(lo+alpha*(hi-lo))[hit]
  live &= ~hit;prev=err
 return uv+travel*result[:,None],steps,result
rng=np.random.default_rng(20270101);uv=rng.uniform(-2,2,(24000,2));theta=rng.uniform(0,2*np.pi,len(uv));v=np.stack([np.cos(theta),np.sin(theta)],-1)
sources=[]
for name,metric,depth,sha in [("grass005_height.jpg",1.35,.018,"5561732fa24d512132bbf84eb6c517fba82eb83d55bdfeac51cda60a7a2c2aac"),("grass001_height.jpg",1.4,.028,"1c6b8ad765f374958cc3fb35e4965830d3f967ec5764957d913c07494d8ea12d")]:
 p=g/"assets/irish_turf_relief"/name
 assert hashlib.sha256(p.read_bytes()).hexdigest()==sha
 h=np.asarray(Image.open(p).convert("L"),dtype=float)/255
 stats=[]
 for cos in [.15,.18,.28,.4,.6,.9,.95,1.]:
  w=weight(24,2,cos);slope=min(3.,np.sqrt(max(0.,1-cos*cos))/max(.18,cos));travel=v*(-slope*depth*w/metric)
  shifted,steps,d=march(h,uv,travel,cos);dist=np.linalg.norm(shifted-uv,axis=1)*metric
  assert np.max(dist)<=3*depth+1e-12 and np.all(d>=0) and np.all(d<=1) and steps<=12
  if w==0:assert np.array_equal(shifted,uv)
  stats.append({"view_cos":cos,"weight":float(w),"steps":steps,"max_actual_uv_travel_m":float(np.max(dist)),"median_actual_uv_travel_m":float(np.median(dist)),"p95_actual_uv_travel_m":float(np.percentile(dist,95)),"actual_relative_depth_error_p95":float(np.percentile(np.abs(1-sample(h,shifted)-d),95))})
 sources.append({"name":name,"sha":sha,"dimensions":[h.shape[1],h.shape[0]],"source_height_quantiles":np.percentile(h,[1,10,50,90,99]).tolist(),"stock_metric":metric,"artistic_max_depth_m":depth,"max_source_reads_per_eligible_fragment":15,"actual_parallax_probe":stats})
out={"source_exact":{"classes_sha":hashlib.sha256(raw).hexdigest(),"oid_sha":hashlib.sha256(oid).hexdigest()},"physical_posts":classes.size,"native_cells":c.size,"exact_supported_cells":int(support.sum()),"actual_dry_supported_cells":int(eligible.sum()),"wet_supported_cells_protected":int((support&wet).sum()),"actual_authored_pond_triangle_keys":len(recipes),"actual_dry_source_eligible_before_pond_recipe_mask":before,"recipe_active_leaks":int(np.count_nonzero(tri[recipes])),"same_source_owner_and_dry_scope_gate":True,"analytic_fade_zeros":10,"sources":sources,"additional_samplers":2,"max_additional_height_reads_if_both_grass_layers":30,"no_native_raster_claim":True}
print(json.dumps(out,indent=2))
if args.out:args.out.write_text(json.dumps(out,indent=2)+"\n")
