#!/usr/bin/env python3
"""Baked measured-habitat guided crown positions on real DTM. Source
forest groups are potential types and ortho canopy is a probability;
positions are original deterministic game ecology, not surveyed trunks."""
import json, hashlib, zlib, struct
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[1]
folder=root/"assets/elevation/dolomite_survey"
art=root/"assets/elevation/dolomite_survey_art"
manifest=json.loads((folder/"manifest.json").read_text())
am=json.loads((art/"art_manifest.json").read_text())
raw=zlib.decompress((folder/"schlern_lossless.bin").read_bytes())
N=manifest["width"];count=N*N
pred=np.frombuffer(raw[:count*4],dtype="<i4").reshape(N,N)
centimeters=np.cumsum(np.cumsum(pred,axis=0,dtype=np.int64),axis=1,dtype=np.int64)
heights=(centimeters/100.0).astype("<f4")
del centimeters,pred
ex=np.frombuffer(raw[count*4:],dtype=[("i","<u4"),("v","<f4")])
heights.ravel()[ex["i"]]=ex["v"]
assert hashlib.sha256(heights.tobytes()).hexdigest()==manifest["original_float32_le_sha256"]
del raw,ex
origin=np.array(manifest["source_world_origin_xz"]);spacing=manifest["spacing_m"];datum=manifest["datum_offset_m"]
def elevation(x,z):
 u=np.clip((x-origin[0])/spacing,0,N-1);v=np.clip((z-origin[1])/spacing,0,N-1)
 ix=np.minimum(np.floor(u).astype(np.int32),N-2);iz=np.minimum(np.floor(v).astype(np.int32),N-2)
 fx=u-ix;fz=v-iz
 return (heights[iz,ix]*(1-fx)+heights[iz,ix+1]*fx)*(1-fz)+(heights[iz+1,ix]*(1-fx)+heights[iz+1,ix+1]*fx)*fz
def triangle_height(x,z,dx,dz,ox,oz):
 gx=ox+np.floor((x-ox)/dx)*dx;gz=oz+np.floor((z-oz)/dz)*dz
 u=(x-gx)/dx;v=(z-gz)/dz
 a=elevation(gx,gz);b=elevation(gx+dx,gz);c=elevation(gx,gz+dz);d=elevation(gx+dx,gz+dz)
 return np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))-datum
def smooth(a,b,t):
 x=np.clip((t-a)/(b-a),0,1);return x*x*(3-2*x)
rng=np.random.default_rng(907132)
STEP=10.5
grid=np.arange(-4146,4146,STEP)
X,Z=np.meshgrid(grid,grid,indexing="ij")
x=(X.ravel()+rng.uniform(-.27,.27,X.size)*STEP).astype("<f4")
z=(Z.ravel()+rng.uniform(-.27,.27,X.size)*STEP).astype("<f4")
chance=rng.random(x.size);species_rand=rng.random(x.size);height_rand=rng.random(x.size);yaw=rng.uniform(0,2*np.pi,x.size);tint=rng.random(x.size)
pixels=np.asarray(Image.open(art/"schlern_habitat.png").convert("RGBA"))
img=pixels.astype(np.float32)/255
p0=np.array(am["source_world_min_xz"]);width=am["map_width_m"];n=img.shape[0]
ix=np.clip(np.floor((x-p0[0])/width*n).astype(int),0,n-1);iz=np.clip(np.floor((z-p0[1])/width*n).astype(int),0,n-1)
c=img[iz,ix];cov=c[:,0];veg=c[:,1];group=np.round(c[:,3]*8).astype(int)
inside=(abs(x)<=2560)&(abs(z)<=2560)
# Existing real canopy-classification strong confidence drives density.
# Sparse natural edges, no group-4 dwarf or group-6 mixed/broadleaf proxy.
density=smooth(.28,.62,cov)*.96
density*=np.where(inside,1.0,.73)
valid=np.isin(group,[1,2,3,5])&(cov>.30)&(veg>.18)&(chance<density)&(abs(x)<4152)&(abs(z)<4152)
x=x[valid];z=z[valid];cov=cov[valid];group=group[valid];inside=inside[valid]
species_rand=species_rand[valid];height_rand=height_rand[valid];yaw=yaw[valid];tint=tint[valid]
h=elevation(x,z)
nx=elevation(x-.25,z)-elevation(x+.25,z);nz=elevation(x,z-.25)-elevation(x,z+.25)
normal_y=.5/np.sqrt(nx*nx+.25+nz*nz)
valid=(h>650)&(h<2290)&(normal_y>.70)
x=x[valid];z=z[valid];cov=cov[valid];group=group[valid];inside=inside[valid];h=h[valid];normal_y=normal_y[valid]
species_rand=species_rand[valid];height_rand=height_rand[valid];yaw=yaw[valid];tint=tint[valid]
# Group1/2 spruce; group3 uses shorter general conifer silhouette mix
# (not a species-identification claim); group5 pine. Source larch/stone
# pine templates are unavailable here, no false scientific inventory.
species=((group==5)|((group==3)&(species_rand<.33))|((group==1)&(species_rand<.075))).astype(np.float32)
height_bin=np.where((h>1970)|(group==2)|(group==3),np.floor(height_rand*3)+1,np.floor(height_rand*4)+1)
height_bin=np.clip(height_bin,0,4)
height_bin=np.where(h>2170,np.minimum(height_bin,2),height_bin)
physical_y=triangle_height(x,z,1.,1.,0.,0.)-.06
# Existing source scenic apron exact 40m mixed axes outside and 16m
# coarse inside. Roots in scenic-only exterior seat to rendered triangle.
dx=np.where(abs(x)>2560,40.,16.);dz=np.where(abs(z)>2560,40.,16.)
ox=np.where(x< -2560,-4160.,np.where(x>2560,2560.,-2560.))
oz=np.where(z< -2560,-4160.,np.where(z>2560,2560.,-2560.))
far_y=triangle_height(x,z,dx,dz,ox,oz)-.06
physical_y=np.where(inside,physical_y,far_y)
# Compact stable records: x,z,physical root y,coarse/scenic root y,yaw,
# height index,species (0 spruce 1 pine),tint,canopy,forest group,inside.
records=np.stack([x,z,physical_y,far_y,yaw,height_bin,species,tint,cov,group,inside],axis=-1).astype("<f4")
assert 25000<int(inside.sum())<80000 and records.shape[0]<170000,records.shape
out=folder/"schlern_dense_forest.bin";data=zlib.compress(records.tobytes(),9);out.write_bytes(data)
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
sizes=np.array([11.,14.,17.,20.,23.])[height_bin.astype(int)]
info={"schema":1,"exact_dtm_original_sha256":manifest["original_float32_le_sha256"],"habitat_sha256":sha(art/"schlern_habitat.png"),"habitat_rgba_sha256":hashlib.sha256(pixels.tobytes()).hexdigest(),"source_bbox":am["source_bbox_epsg25832"],"step_m":STEP,"jitter_fraction":.27,"seed":907132,"record_stride":11,"record_count":len(records),"compressed_sha256":sha(out),"raw_sha256":hashlib.sha256(records.tobytes()).hexdigest(),"inside_count":int(inside.sum()),"scenic_count":int((~inside).sum()),"forest_groups":{str(k):int((group==k).sum()) for k in [1,2,3,5]},"inside_heights_m":np.quantile(sizes[inside],[.1,.5,.9]).tolist(),"inside_min_slope_y":float(normal_y[inside].min()),"inside_canopy_min":float(cov[inside].min()),"record_spec":"x,z,physical_root_y,coarse_scenic_root_y,yaw,height_bin,species,tint,canopy_likelihood,forest_group,inside; little-endian float32 zlib","height_bins_m":[11,14,17,20,23],"source_limit":"Existing official RGB/CIR canopy likelihood + potential forest group; source DTM exact, original game placement, not observed trunks. Runtime only removes actual existing solid/target overlaps. Exterior scenic only."}
(folder/"schlern_dense_forest_manifest.json").write_text(json.dumps(info,indent=2)+"\n")
print(json.dumps(info,indent=2))
