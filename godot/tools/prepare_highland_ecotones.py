#!/usr/bin/env python3
"""Visual-only measured-role ecotones. Keep original classes/placement and all DTM/collision unchanged."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image
P=argparse.ArgumentParser();P.add_argument('--observed',type=Path,required=True);P.add_argument('--project',type=Path,required=True);P.add_argument('--out',type=Path,required=True);a=P.parse_args();a.out.mkdir(parents=True,exist_ok=True)
sha=lambda b:hashlib.sha256(b).hexdigest(); src=json.loads((a.observed/'habitat_manifest.json').read_text()); records=[]
assert src['exact_float32_source_sha256']=='42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c'
def original(n):
 p=a.observed/(n+'.png');v=np.asarray(Image.open(p));row=next(r for r in src['maps'] if r['file']==p.name);assert sha(v.tobytes())==row['pixel_sha256'];return v,row

def role_mass(v,valid):return (v*valid[:,:,None]).sum((0,1))/valid.sum()
def variation(v,valid):
 return float(np.mean(np.abs(np.diff(v,axis=0))[valid[1:,:]*valid[:-1,:]>.5])+np.mean(np.abs(np.diff(v,axis=1))[valid[:,1:]*valid[:,:-1]>.5]))/2

def encode(weights,valid):
 x=np.clip(weights,0,1)*255.;q=np.floor(x).astype(np.int16);left=255-q.sum(-1);ix=np.argsort(-(x-q),axis=-1,kind='stable');
 for i in range(4):
  np.put_along_axis(q,ix[:,:,i:i+1],np.take_along_axis(q,ix[:,:,i:i+1],axis=2)+(left>i)[:,:,None],axis=2)
 q[valid<=0]=0;assert (q.sum(-1)[valid>0]==255).all();assert q.min()>=0 and q.max()<=255;return q.astype(np.uint8)
for name,sigma,spacing in [('habitat_weights',2.4,4.999972),('exterior_habitat_weights',.8,50.)]:
 raw,r=original(name);old=raw.astype(np.float64);old/=np.maximum(old.sum(-1,keepdims=True),1.)
 valid=np.ones(old.shape[:2],np.float64) if name=='habitat_weights' else original('exterior_validity')[0]/255.
 # Reflection conserves full local material role area; exterior convolution
 # is confidence-weighted, original NoData never becomes a known classification.
 numerator=gaussian_filter(old*valid[:,:,None],(sigma,sigma,0.),mode='reflect',truncate=3.0);denom=gaussian_filter(valid,sigma,mode='reflect',truncate=3.)
 smooth=numerator/np.maximum(denom[:,:,None],1e-12);smooth/=np.maximum(smooth.sum(-1,keepdims=True),1e-12)
 q=encode(smooth,valid);new=q.astype(np.float64)/255.;m0=role_mass(old,valid);m1=role_mass(new,valid)
 assert np.max(np.abs(m0-m1))<.001,(m0,m1)
 path=a.out/(name+'.png');Image.fromarray(q,'RGBA').save(path,optimize=True)
 records.append({'file':path.name,'size':[q.shape[1],q.shape[0]],'input_pixel_sha256':r['pixel_sha256'],'pixel_sha256':sha(q.tobytes()),'png_sha256':sha(path.read_bytes()),'source_spacing_m':spacing,'sigma_m':sigma*spacing,'kernel_truncate_sigma':3,'role_mass_before':m0.tolist(),'role_mass_after':m1.tolist(),'max_role_mass_absolute_delta':float(np.max(np.abs(m0-m1))),'mean_neighbor_role_gradient_before':variation(old,valid),'mean_neighbor_role_gradient_after':variation(new,valid),'valid_cells':int((valid>0).sum()),'NoData_retained_cells':int((valid==0).sum())})
# Actual original source leaf pixels, not artificially green dye or Scottish species.
atlases=[]
for i in [1,2]:
 n=f'grass_medium_0{i}_color.png';p=a.project/'assets/irish_surface'/n;im=np.asarray(Image.open(p).convert('RGBA'));v=im[im[:,:,3]>200,:3]/255.;lin=np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
 atlases.append({'file':str(p.relative_to(a.project)),'sha256':sha(p.read_bytes()),'opaque_pixels':len(v),'linear_rgb_median':np.median(lin,axis=0).tolist()})
leaf=np.mean([r['linear_rgb_median'] for r in atlases],axis=0);m={'schema':1,'origin':'NatureScot / Space Intelligence Habitat and Land Cover Map Scotland 2024 EUNIS level 2 (OGL v3), exact previous habitat-role derivatives; original measured classifications untouched','source_DTM_SHA256':src['exact_float32_source_sha256'],'source_local_class_sha256':src['local']['pixel_sha256'],'source_exterior_class_sha256':src['exterior']['pixel_sha256'],'maps':records,'leaf_source':'Actual original Poly Haven CC0 botanical atlas opaque pixels; median linear RGB of two equally weighted source maps as authored subpixel vegetation proxy, not a local survey of species or canopy fraction','leaf_atlases':atlases,'leaf_linear_rgb':leaf.tolist(),'physical_change':False,'placement_change':False,'method':'conservative reflect-boundary Gaussian visual role transitions; no new known NoData; per-cell mass exactly 255 using stable largest remainder; source categories/plant likelihood untouched'}
(a.out/'manifest.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps(m,indent=2))
