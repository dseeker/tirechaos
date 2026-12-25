#!/usr/bin/env python3
"""Source-informed Highland habitat probabilities from the exact licensed
measured local DTM. These are authored ecological probabilities, not an
observed vegetation/species/soil survey. No change to source elevations."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from osgeo import gdal
from PIL import Image,ImageDraw
parser=argparse.ArgumentParser()
parser.add_argument("crop",type=Path)
parser.add_argument("--out",type=Path,default=Path(__file__).resolve().parents[1]/"assets/elevation/highland_survey_art")
parser.add_argument("--diagnostic",type=Path)
args=parser.parse_args()
gdal.UseExceptions()
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(args.crop)=="8fc3f407c3967207c71958f3e4a1366836a3e2f46acd0974d70faa33e19934da"
d=gdal.Open(str(args.crop))
z=d.ReadAsArray().astype("<f4")
assert z.shape==(2981,2981) and np.isfinite(z).all() and (z!=d.GetRasterBand(1).GetNoDataValue()).all()
source_hash=hashlib.sha256(z.tobytes()).hexdigest()
assert source_hash=="42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c"
STRIDE=5
spacing=float(d.GetGeoTransform()[1])*STRIDE
# Exact selected original measured posts, no resample or height changes;
# source-only gradients/hydrology derived at the nominal five-metre grid.
h=z[::STRIDE,::STRIDE].astype(np.float64);del z
rz,rx=np.gradient(h,spacing,spacing)
slope=np.arctan(np.hypot(rx,rz))
deg=np.degrees(slope)
smooth=gaussian_filter(h,2.1,mode="nearest")
sz,sx=np.gradient(smooth,spacing,spacing)
broad=gaussian_filter(h,10.5,mode="nearest")
relative=h-broad
rough=np.sqrt(gaussian_filter((h-smooth)**2,2.5,mode="nearest"))
# Deterministic D8 flow on genuine source heights without pit filling.
# Drainage tendency and relative terrain concavity are independent of any
# player route. Boundary exits remain boundary exits; no synthetic river.
nrows,ncols=h.shape
ids=np.arange(h.size,dtype=np.int32).reshape(h.shape)
best=np.zeros(h.shape,dtype=np.float64)
down=np.full(h.shape,-1,dtype=np.int32)
for dz,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
 neighbor=np.roll(h,(-dz,-dx),(0,1))
 target=np.roll(ids,(-dz,-dx),(0,1))
 grade=(h-neighbor)/(spacing*np.hypot(dz,dx))
 if dz<0:grade[:1,:]=-np.inf
 if dz>0:grade[-1:,:]=-np.inf
 if dx<0:grade[:,:1]=-np.inf
 if dx>0:grade[:,-1:]=-np.inf
 select=grade>best
 best[select]=grade[select];down[select]=target[select]
flow=np.ones(h.size,dtype=np.float64);down=down.ravel()
for i in np.argsort(h.ravel())[::-1]:
 j=down[i]
 if j>=0:flow[j]+=flow[i]
flow=flow.reshape(h.shape)
def sm(a,b,x):
 q=np.clip((x-a)/(b-a),0.,1.);return q*q*(3.-2.*q)
def norm(x,q0,q1):
 lo,hi=np.quantile(x,[q0,q1]);return np.clip((x-lo)/(hi-lo+1e-9),0.,1.)
rng=np.random.default_rng(413082)
coherent=norm(gaussian_filter(rng.normal(size=h.shape),6.2),.03,.97)
fine=norm(gaussian_filter(rng.normal(size=h.shape),1.9),.03,.97)
north_exposure=np.clip((rz/np.maximum(np.hypot(rx,rz),.08))*.5+.5,0,1)
raw_wetness=norm(np.log1p(flow*spacing**2/(np.tan(slope)+.09)),.12,.96)
# Broaden D8 sub-cell flow into natural damp vegetation patches rather
# than painting a bright/dark hairline river on every sampled slope.
wetness=norm(.77*gaussian_filter(raw_wetness,2.0)+.23*raw_wetness,.10,.96)
wet=np.clip(.54*wetness+.24*sm(4.,38.,-relative)+.14*(1-sm(4.,25.,deg))+.08*coherent,0.,1.)
# Real exposed rock/scree: source slope, actual local ruggedness/convexity,
# elevation and wind exposure; avoid assigning everything snowy/white.
cliff=sm(30.,55.,deg)
roughrock=sm(.45,3.8,rough)
high=sm(680.,950.,h)
rock=np.clip(.66*cliff+.33*roughrock+.20*high+.16*sm(5.,30.,relative)+.10*(1.-north_exposure)-.12*wet,0.,1.)
scree=np.clip(sm(16.,32.,deg)*(1-sm(46.,60.,deg))*(.45+.40*roughrock+.15*fine)*(1-.3*wet),0.,1.)
# Ecological probability: coherent heather patches on draining mid/high
# slopes, wet peat/sedge in lower gentle hollows, mixed rough grass and
# fern/bracken analog in sheltered lower terrain. No asserted actual flora.
alt_heath=sm(125.,280.,h)*(1-sm(710.,890.,h))
heath=sm(.28,.65,.63*coherent+.37*fine)*alt_heath*(1-.76*rock)*(1-.66*sm(.58,.88,wet))
peat=sm(.34,.67,wet)*(1-.72*rock)*(1-.55*sm(17.,36.,deg))*(.6+.4*fine)
grass=np.clip((.46+.33*north_exposure+.20*wet)*(1-.77*rock)*(1-.60*heath)*(1-.45*peat),.03,1.)
weights=np.stack([grass,heath*.97,peat*1.15,rock*1.35+scree*.24],axis=-1)
weights=np.power(np.maximum(weights,.002),1.55)
weights/=weights.sum(axis=-1,keepdims=True)
# Plant masks retain density rather than normalized albedo weights:
# heather, rough grass/sedge, scree clasts, wetness. Exact ground heights
# still queried from original 1m profile at every runtime placement.
heather_density=np.clip(heath*1.30*(1-.42*cliff),0.,1.)
sedge_density=np.clip((.48*grass+.62*peat+.22*wet)*(1-.70*rock)*(1-.62*heath),0.,1.)
clast_density=np.clip((.63*scree+.24*roughrock+.10*rock)*(1-.55*cliff),0.,1.)
plants=np.stack([heather_density,sedge_density,clast_density,wet],axis=-1)
nn=np.stack([-sx,np.ones_like(sx),-sz],axis=-1)
nn/=np.linalg.norm(nn,axis=-1,keepdims=True)
normals=nn*.5+.5
# Actual slope/relative exposure for rock/macro material blending.
geom=np.stack([cliff,scree,sm(-12.,28.,relative),north_exposure],axis=-1)
args.out.mkdir(parents=True,exist_ok=True)
def write(name,data,mode):
 a=np.rint(np.clip(data,0.,1.)*255.).astype(np.uint8)
 p=args.out/name
 Image.fromarray(a,mode).save(p,optimize=True)
 return {"file":name,"mode":mode,"size":[a.shape[1],a.shape[0]],"pixel_sha256":hashlib.sha256(a.tobytes()).hexdigest(),"png_sha256":sha(p)}
records=[write("habitat_weights.png",weights,"RGBA"),write("plant_likelihood.png",plants,"RGBA"),write("geom_exposure.png",geom,"RGBA"),write("survey_light_normals.png",normals,"RGB")]
manifest={"schema":1,"exact_float32_source_sha256":source_hash,"source_crop_sha256":sha(args.crop),"source_stride_posts":STRIDE,"source_sample_spacing_m":spacing,"source_world_min_xz":[-1675.99068159999,-2005.98876639999],"source_world_max_xz":[1303.99263039999,973.994545599996],"source_grid":[int(ncols),int(nrows)],"source_channels":{"habitat_weights":"rough grass, heather, wet peat/soil, exposed rock/scree probability normalized","plant_likelihood":"heather, wet grass/sedge proxy, scree clasts, drainage-derived wetness","geom_exposure":"steep cliff, scree slope/roughness, locally exposed ridge, north aspect","survey_light_normals":"actual smoothed terrain gradient normal encoded XYZ"},"source_limit":"Original measured LiDAR DTM geometry; deterministic habitat probabilities from actual slope, elevation, D8 unfilled drainage, relative terrain and aspect plus coherent authored patches; NOT a surveyed species, vegetation, water table, geology or actual aerial photo claim.","metrics":{"actual_samples":int(h.size),"flow_cells_with_downstream":int(np.count_nonzero(down>=0)),"flow_max_cells":int(flow.max()),"slope_ge45_posts":int((deg>=45).sum()),"role_mean":[float(x) for x in weights.mean(axis=(0,1))],"heather_prob_ge30":int((heather_density>=.30).sum()),"sedge_prob_ge30":int((sedge_density>=.30).sum()),"clast_prob_ge30":int((clast_density>=.30).sum()),"wet_prob_ge55":int((wet>=.55).sum()),"cliff_prob_ge50":int((cliff>=.50).sum())},"maps":records}
(args.out/"habitat_manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
print(json.dumps(manifest["metrics"],indent=2))
if args.diagnostic:
 colors=np.array([[102,117,64],[112,81,91],[59,63,46],[99,100,95]],np.float64)
 habitat=np.sum(weights[:,:,:,None]*colors[None,None,:,:],axis=2)
 light=np.array([-.45,.72,-.52]);light/=np.linalg.norm(light)
 shade=np.clip(np.sum(nn*light,axis=-1)*.52+.62,.25,1.10)
 image=np.clip(habitat*shade[:,:,None],0,255).astype(np.uint8)
 panels=[(image,"Measured DTM-derived habitat probabilities (not game render)"),(np.clip(np.stack([heather_density,sedge_density,clast_density],-1)*255,0,255).astype(np.uint8),"Plant probabilities: heather R / grass G / scree B"),(np.clip(np.stack([wet,wet,wet],-1)*255,0,255).astype(np.uint8),"Actual unfilled D8 / slope / relative terrain wetness")]
 board=Image.new("RGB",(597*3,650),"#18232b");draw=ImageDraw.Draw(board)
 for i,(a,label) in enumerate(panels):board.paste(Image.fromarray(a),(i*597,0));draw.text((i*597+8,610),label,fill="white")
 board.save(args.diagnostic,quality=90)
