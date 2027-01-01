"""CC0 source-derived optical sward layer. Not a real landscape photo or gameplay."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
import json,hashlib,math,time
from collections import Counter
import argparse
ap=argparse.ArgumentParser()
ap.add_argument('--source-dir',type=Path,required=True,help='Exact extracted ambientCG Foliage008 1K PNG provider source')
ap.add_argument('--analysis',type=Path,required=True,help='SOURCE-LEAF-ANALYSIS.json')
ap.add_argument('--base-color',type=Path,required=True,help='Existing metric Grass001 source for inspection only')
ap.add_argument('--out',type=Path,required=True)
args=ap.parse_args()
SRC=args.source_dir;AN=args.analysis;OUT=args.out;OUT.mkdir(parents=True,exist_ok=True)
N=2048; METRES=1.; WIDTH=.06; N_PER_M=16000; SEED=914028
ANGLES=32; TILTS=[0.78,0.9,1.0]
asset=json.loads(AN.read_text())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def load(n):
 p=SRC/f'Foliage008_1K-PNG_{n}.png'
 assert sha(p)==asset['map_sha256'][n]
 return np.array(Image.open(p),np.float32)/255
def linear(x):return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def srgb(x):return np.where(x<=.0031308,12.92*x,1.055*x**(1/2.4)-.055)
def norm(x):return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-8)
def bilinear_resize_rotate(arr,sz,theta):
 im=Image.fromarray(np.asarray(arr,np.float32),mode='F')
 return np.asarray(im.resize(sz,Image.Resampling.BOX).rotate(theta,Image.Resampling.BILINEAR,expand=True,fillcolor=0.),np.float32)
op=load('Opacity')
rgb=linear(load('Color'))
normal=norm(load('NormalGL')*2-1)
rough=load('Roughness')
scatter=linear(load('Scattering')) # provider scattering is RGB color
maps=np.concatenate([rgb,normal,rough[...,None],scatter],axis=-1)
maps*=op[...,None]
cache={}
for v in asset['variants']:
 i=v['id']; y0,y1=v['source_alpha_band']; x0=max(0,int(v['exact_uv_px'][0][0])-2); x1=min(1024,int(v['exact_uv_px'][-1][0])+2)
 a=op[y0:y1,x0:x1]; material=maps[y0:y1,x0:x1]
 for ti,squeeze in enumerate(TILTS):
  sz=(max(1,round(a.shape[1]*WIDTH*N/1024*squeeze)),max(1,round(a.shape[0]*WIDTH*N/1024)))
  # Project original source long axis towards ground; rotate normal frame
  # consistently with the same physical projection and source RGB.
  tilt=math.acos(squeeze)
  for ia in range(ANGLES):
   theta=ia*360/ANGLES;rad=math.radians(theta)
   A=bilinear_resize_rotate(a,sz,theta)
   M=np.stack([bilinear_resize_rotate(material[...,k],sz,theta) for k in range(10)],-1)
   # Rz(theta) @ Ry(tilt); normals are pre-multiplied by alpha.
   nx,ny,nz=[M[...,k].copy() for k in [3,4,5]]
   nx2=math.cos(tilt)*nx+math.sin(tilt)*nz
   nz2=-math.sin(tilt)*nx+math.cos(tilt)*nz
   M[...,3]=math.cos(rad)*nx2-math.sin(rad)*ny
   M[...,4]=math.sin(rad)*nx2+math.cos(rad)*ny
   M[...,5]=nz2
   y,x=np.where(A>1/255)
   rect=(slice(y.min(),y.max()+1),slice(x.min(),x.max()+1))
   cache[i,ti,ia]=(A[rect].copy(),M[rect].copy())
print('variants prepared',len(cache),flush=True)
rng=np.random.default_rng(SEED); A=np.zeros((N,N),np.float32); M=np.zeros((N,N,10),np.float32)
placements=[]; covered_area=0.; variant_counts=Counter()
for j in range(N_PER_M):
 k=(int(rng.integers(7)),int(rng.integers(len(TILTS))),int(rng.integers(ANGLES)))
 a,m=cache[k];variant_counts[str(k[0])]+=1
 cy,cx=map(int,rng.integers(N,size=2))
 y0=cy-a.shape[0]//2;x0=cx-a.shape[1]//2
 iy=(np.arange(a.shape[0])+y0)%N;ix=(np.arange(a.shape[1])+x0)%N
 ind=np.ix_(iy,ix)
 inv=1-a
 A[ind]=a+A[ind]*inv;M[ind]=m+M[ind]*inv[...,None]
 covered_area+=float(a.sum())/(N*N)
 placements.append([*k,cx,cy])
print('placed',len(placements),flush=True)
# Source-only overlay. No fabricated base colour in transparent pixels.
B=M/np.maximum(A[...,None],1e-8); diffuse=np.clip(B[...,:3],0,1)
nrm=norm(B[...,3:6]);nrm[A<1e-7]=[0,0,1]
sc=np.clip(B[...,7:10],0,1);r=np.clip(B[...,6],0,1)
def byte(f):return np.rint(np.clip(f,0,1)*255).astype(np.uint8)
color=np.dstack([byte(srgb(diffuse)),byte(A)])
Image.fromarray(color,'RGBA').save(OUT/'sward_overlay_color.png')
Image.fromarray(byte(nrm*.5+.5),'RGB').save(OUT/'sward_overlay_normal.png')
Image.fromarray(np.dstack([byte(srgb(sc)),byte(r)]),'RGBA').save(OUT/'sward_overlay_scattering_roughness.png')
# Material-layer storage must remain coverage-weighted through mips.
# RGB is premultiplied in *linear* colour before sRGB storage; alpha is
# linear coverage. Runtime decodes sRGB once, then base*(1-a)+sample.rgb.
# Normal uses DATA encoding .5+.5*preweighted xyz (no normal-map importer
# channel renormalization). Scalar roughness and RGB scattering also carry
# coverage weights and are blended with independent metric base.
Image.fromarray(np.dstack([byte(srgb(np.clip(M[...,:3],0,1))),byte(A)]),'RGBA').save(OUT/'sward_overlay_color_premultiplied.png')
# Native DATA colour uses a reversible bounded linear coding so Godot's
# ordinary mip generator averages physical premultiplied colour rather
# than averaging sRGB bytes. Maximum exact source value is below 0.6.
assert float(M[...,:3].max())<.6
linear_rgba=np.dstack([byte(M[...,:3]/.6),byte(A)])
Image.fromarray(linear_rgba,'RGBA').save(OUT/'sward_color_premul_linear.webp',lossless=True,quality=100,method=6,exact=True)
assert np.array_equal(np.array(Image.open(OUT/'sward_color_premul_linear.webp').convert('RGBA')),linear_rgba)
if float(np.max(np.abs(linear_rgba[...,:3].astype('float32')*.6/255-M[...,:3])))>.6/510+1e-7:raise ValueError('premult data quantization')

Image.fromarray(byte((nrm*A[...,None])*.5+.5),'RGB').save(OUT/'sward_overlay_normal_premultiplied.png')
Image.fromarray(np.dstack([byte(srgb(np.clip(sc*A[...,None],0,1))),byte(r*A)]),'RGBA').save(OUT/'sward_overlay_scattering_roughness_premultiplied.png')
packed=np.dstack([byte((nrm*A[...,None])*.5+.5),byte(r*A)])
Image.fromarray(packed,'RGBA').save(OUT/'sward_normal_rough_premul.webp',lossless=True,quality=100,method=6,exact=True)
assert np.array_equal(np.array(Image.open(OUT/'sward_normal_rough_premul.webp').convert('RGBA')),packed)

# Preview only: original 1.4m Grass001 sampled at unchanged physical scale,
# true identical 1m crop. Runtime must sample original separate metric PBR.
base=args.base_color
bb=np.array(Image.open(base).convert('RGB'),np.float32)/255
crop=Image.open(base).crop((0,0,Image.open(base).width/1.4,Image.open(base).height/1.4)).resize((N,N),Image.Resampling.BICUBIC)
bl=linear(np.array(crop,np.float32)/255)
final=byte(srgb(np.clip(M[...,:3]+bl*(1-A[...,None]),0,1)))
Image.fromarray(final,'RGB').save(OUT/'preview_composite_1m.png')
# 3x3 physical repeat review: overlay tiled exactly while metric base 1.4m
# remains continuous and independent. Build at 512px/m only for preview.
S=512;base_period=round(S*1.4)
base_small=np.array(Image.open(base).resize((base_period,base_period),Image.Resampling.LANCZOS),np.float32)/255
base_3=np.tile(base_small,(3,3,1))[:3*S,:3*S];base_3=linear(base_3)
def down(f):return np.asarray(Image.fromarray(f.astype('float32'),'F').resize((S,S),Image.Resampling.BOX))
al=down(A);cl=np.stack([down(M[...,k]) for k in range(3)],-1)
out=np.tile(cl,(3,3,1))+base_3*(1-np.tile(al,(3,3))[...,None])
repeat=Image.fromarray(byte(srgb(np.clip(out,0,1))),'RGB');repeat.thumbnail((900,900));repeat.save(OUT/'repeat_3m_source_preview.jpg',quality=94)
# No image generation, only actual source-data comparison.
cmp=Image.new('RGB',(960,520),'#222'); D=ImageDraw.Draw(cmp)
for i,(title,img) in enumerate([('Existing 1m metric Grass001 sample',crop),('Derived 1m photo leaf layer + same base',Image.fromarray(final))]):
 img=img.resize((480,480),Image.Resampling.LANCZOS);cmp.paste(img,(480*i,25));D.text((480*i+5,6),title,fill='white')
cmp.save(OUT/'source_only_material_comparison.jpg',quality=94)
# Toroidal wrap is unbroken: border differences are ordinary neighboring
# texels, not artificially forced equal. Compare to interior neighbors.
def seams(x):
 d=np.abs(x-np.roll(x,1,axis=0));e=np.abs(x-np.roll(x,1,axis=1));return {'vertical_border_mean':float(d[0].mean()),'vertical_interior_mean':float(d[1:].mean()),'horizontal_border_mean':float(e[:,0].mean()),'horizontal_interior_mean':float(e[:,1:].mean())}
mips=[]
alpha=A.copy()
for level in range(9):
 mips.append({'level':level,'side':alpha.shape[0],'mean':float(alpha.mean()),'gt50':float(np.mean(alpha>.5))})
 if alpha.shape[0]>1:alpha=alpha.reshape(alpha.shape[0]//2,2,alpha.shape[1]//2,2).mean((1,3))
luma_weights=np.array([.2126,.7152,.0722]);luma=(M[...,:3]+bl*(1-A[...,None]))@luma_weights;base_l=bl@luma_weights
receipt={'source_provenance':asset['source'],'source_map_sha256':asset['map_sha256'],'source_zip_sha256':asset['zip_sha256'],'source_area_m2':1,'resolution_px':N,'placements':len(placements),'placement_seed':SEED,'actual_placement_counts':dict(variant_counts),'placements_sha256':hashlib.sha256(np.array(placements,dtype='<u2').tobytes()).hexdigest(),'actual_alpha_mean':float(A.mean()),'actual_alpha_gt_50':float((A>.5).mean()),'actual_alpha_gt_90':float((A>.9).mean()),'projected_leaf_area_before_overlap':covered_area,'base_metric_m':1.4,'base_albedo_sha256':sha(base),'overlay_alpha_seams':seams(A),'combined_linear_rgb_seams_overlay_only':seams(M[...,:3]),'overlay_normal_vector_unit_max_abs':float(np.max(np.abs(np.linalg.norm(nrm,axis=-1)-1))),'mip_alpha':mips,'base_linear_luma_p10_50_90':np.percentile(base_l,[10,50,90]).tolist(),'preview_composite_linear_luma_p10_50_90':np.percentile(luma,[10,50,90]).tolist(),'asset_outputs':{p.name:sha(p) for p in OUT.glob('sward_overlay_*')},'actual_raster':False,'actual_physical_gpu_qualified':False,'source_only':True,'existing_runtime_assets_changed':False}
(OUT/'source-proof.json').write_text(json.dumps(receipt,indent=2))
print(json.dumps(receipt,indent=2))
