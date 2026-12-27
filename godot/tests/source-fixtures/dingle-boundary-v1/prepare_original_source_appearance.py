#!/usr/bin/env python3
"""Exact geographic OPW source local reflectance proxy, not direct photo diffuse.
Original actual 10cm crops area-average to .2m; full verified 1m source support.
Broad local illumination is divided out; bounded residual + shadow confidence.
"""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import gaussian_filter
PHOTOS={"430000_598000":"9def76ca88ac44d8887ae4737ec5c963f091c37b4973fd70758d9ea061db7a36","431000_597000":"f9d6e4aad1d71aeaf093e11148cada8e62fc713406078385d3ec85de7559fd33","431000_598000":"908520704d0bc71b5f0258c762c513e6327bb12da66b1ca87e6f421703101682","431000_599000":"69a8b8bf54222f6ea91c5940323950737e83fa0e5d17d6a87b0bd211b405c263"}
DTMS={"430000_598000":"8eb3d845e538036f63ff380c361e9688dd0fdc366d2e38b508f21e9cdf0d3d65","431000_597000":"8f39b021822a760766ab153331482c2be73268cfa0f7d345a1d7459de9c4e852","431000_598000":"f11b3efd48965445dc3ff9f5817bdd5af836d14abf3c41eb3b592f55fc0bde7e","431000_599000":"edc12fc416658c959be7ca4881ca7ad63a8b1ea967916c541c0ef412f274264f"}
DSMS={"430000_598000":"067407f44f75e262a16e49f5a098068599dd1f8c5902c236fcfd5d2a2731dac3","431000_597000":"ccca10c29a49881d3dbc9af5e58c0b8940ed148c9a3277653781319184746105","431000_598000":"68ea2499b58ad7a46a0c3cd3a3be852980bbfa93198cdc089aab3d0d4519250a","431000_599000":"0075042c28ca1d29627ead33488c5292017a18e889ac5abe3cce8f3e68ddcb54"}
# Exact 12 previously validated same-owner actual .5m DSM scene cells.
FINE={(37,21),(37,22),(38,21),(38,22),(39,22),(40,22),(40,23),(41,22),(41,23),(42,23),(43,23),(44,23)}
PATCHES={'physical-pilot':(431000,598600,320,320,'431000_598000','6bb20bbca2b95a0173d4db14d77fe6254ddb8c0405fba28a2b242a7a3e91bcf7'),'remote-field':(430840,598520,120,320,'430000_598000','8ea996a6fd790519d87b2afd698bec05b0684bd8f2a0d859f9917b4b6d58e755')}
Y=np.array([.2126,.7152,.0722],np.float32)
def sha(f):return hashlib.sha256(Path(f).read_bytes()).hexdigest()
def rgb(p,e,n,step,digest):
 im=Image.open(p);a=np.asarray(im.convert('RGB'));assert im.tag_v2[33550][:2]==(step,step) and im.tag_v2[33922][3:5]==(float(e),float(n))
 assert hashlib.sha256(np.ascontiguousarray(a.transpose(2,0,1)).tobytes()).hexdigest()==digest
 return a
def lin(a):
 x=a.astype(np.float32)/255.;return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def read_dtm(p,key):
 assert sha(p)==DTMS[key];im=Image.open(p);assert im.size==(2000,2000);return np.asarray(im).copy()
def matched_surface_mask(e,n,step,w,h):
 # Only interior of exact remote actual DSM cells; 3m source transition is
 # not claimed to be true raised geometry. Coordinates of texel centers.
 xx=e+(np.arange(w)+.5)*step; yy=n-(np.arange(h)+.5)*step
 ii=np.floor((xx-430000)/40).astype(int);jj=np.floor((600000-yy)/40).astype(int)
 edge_x=np.minimum((xx-430000)%40,40-(xx-430000)%40);edge_y=np.minimum((600000-yy)%40,40-(600000-yy)%40)
 mask=np.zeros((h,w),bool)
 for j,i in FINE:mask|=(jj[:,None]==j)&(ii[None,:]==i)
 return mask&(edge_y[:,None]>=3.)&(edge_x[None,:]>=3.)
def dsm_ground_eligible(dtm,dsm,match):
 return (dtm>-9999.)&(dsm>-9999.)&((np.abs(dsm-dtm)<.35)|match)
def encode(luma,valid,scale,stem,out):
 # Local weighted mean after dividing broad scene illumination. Dark source
 # shadow confidence tapered to zero; source direct exposure is not albedo.
 v=valid.astype(np.float32);conf=smooth((luma-.045)/.065)*v
 sigma=4./scale
 weight=gaussian_filter(conf,sigma,mode='constant',cval=0.,truncate=3.)
 local=gaussian_filter(luma*conf,sigma,mode='constant',cval=0.,truncate=3.)/np.maximum(weight,.0001)
 confidence=conf*smooth((weight-.2)/.5)
 residual=np.clip(np.log(np.maximum(luma,.005)/np.maximum(local,.005))/.45,-1,1)
 packed=np.empty((*luma.shape,2),np.uint8);packed[...,0]=np.rint((.5+.5*residual)*confidence*255).astype(np.uint8);packed[...,1]=np.rint(confidence*255).astype(np.uint8)
 f=out/f'{stem}.png';Image.fromarray(packed,'LA').save(f,optimize=True)
 ok=confidence>.25;report={'size_xy_px':[luma.shape[1],luma.shape[0]],'m_per_pixel':scale,'actual_supported_source_cells':int(valid.sum()),'actual_confidence_gt_025_cells':int(ok.sum()),'actual_local_log_luma_ratio_quantiles':np.quantile(residual[ok]*.45,[.01,.1,.5,.9,.99]).tolist(),'actual_derived_file_sha256':sha(f),'actual_derived_raw_LA_sha256':hashlib.sha256(packed.tobytes()).hexdigest(),'bytes':f.stat().st_size}
 return report,packed

def main():
 p=argparse.ArgumentParser();p.add_argument('--ortho',type=Path,required=True);p.add_argument('--ortho10cm',type=Path,required=True);p.add_argument('--dtm',type=Path,required=True);p.add_argument('--dsm',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 full=np.zeros((3000,2000),np.float32);valid=np.zeros(full.shape,bool);sources={};raw_supported=0
 for key,digest in PHOTOS.items():
  e,n=map(int,key.split('_'));x=e-430000;y=600000-n-1000;f=a.ortho/(key+'.tif');raw=rgb(f,e,n+1000,1.,digest);assert raw.shape==(1000,1000,3)
  terrain=read_dtm(a.dtm/(key+'.tif'),key);dsm_path=a.dsm/(key+'.tif');assert sha(dsm_path)==DSMS[key];dsm=np.asarray(Image.open(dsm_path));assert dsm.shape==terrain.shape
  support=(terrain>-9999.).reshape(1000,2,1000,2).all((1,3))&np.any(raw>0,axis=2);raw_supported+=int(support.sum())
  match=matched_surface_mask(e,n+1000,.5,2000,2000);eligible=dsm_ground_eligible(terrain,dsm,match).reshape(1000,2,1000,2).all((1,3));ok=support&eligible
  full[y:y+1000,x:x+1000]=lin(raw)@Y;valid[y:y+1000,x:x+1000]=ok;sources[key]={'actual_decoded_rgb_sha256':digest,'actual_original_dtm_sha256':DTMS[key],'actual_original_dsm_sha256':DSMS[key],'actual_source_supported_cells':int(support.sum()),'actual_appearance_eligible_cells':int(ok.sum())}
 m={'license':'Contains Irish Public Sector Data (Office of Public Works) licensed CC BY 4.0','source_capture':'2021-08-27 to 2021-11-24','crs':'EPSG:2157 OSGM15','full_original_1m_sources':sources,'scope':'Bounded local contrast proxy derived from true source. No raw image as diffuse, no absolute photo luminance, no direct shadows, no displacement, material/geometry/collision classification or invented source; actual supported pixels only. High-res patches from original actual 10cm area-averaged to 20cm.'}
 m['full'],_=encode(full,valid,1.,'observed_surface_detail_1m',a.out);m['full']['runtime_origin_xz']=[-1230,-1470];m['full']['runtime_size_m']=[2000,3000];m['full']['actual_raw_source_supported_cells']=raw_supported;m['full']['actual_removed_unmatched_surface_cells']=raw_supported-int(valid.sum());m['actual_matching_DSM_rule']='Remove above/below-bare-earth residual >=0.35m unless within pure interior of exact previously validated .5m distant DSM cells; no painted raised buildings/vehicles/trees on bare earth.'
 for name,(e,n,w,h,key,digest) in PATCHES.items():
  f=a.ortho10cm/(name+'.tif');raw=rgb(f,e,n,.1,digest);assert raw.shape==(h*10,w*10,3);linear=lin(raw).reshape(h*5,2,w*5,2,3).mean((1,3));del raw
  te,tn=map(int,key.split('_'));terrain=read_dtm(a.dtm/(key+'.tif'),key);dsm_path=a.dsm/(key+'.tif');assert sha(dsm_path)==DSMS[key];dsm=np.asarray(Image.open(dsm_path))
  xx=np.floor((e-te+(np.arange(w*5)+.5)*.2)*2).astype(int);yy=np.floor((tn+1000-n+(np.arange(h*5)+.5)*.2)*2).astype(int)
  bare=terrain[yy[:,None],xx[None,:]];surface=dsm[yy[:,None],xx[None,:]];support=(bare>-9999.)&np.any(linear>0,axis=2);match=matched_surface_mask(e,n,.2,w*5,h*5);ok=support&dsm_ground_eligible(bare,surface,match)
  label='near20cm' if name=='physical-pilot' else 'remote20cm';m[label],_=encode(linear@Y,ok,.2,'observed_surface_detail_'+label,a.out);m[label].update({'runtime_origin_xz':[e-431230,598530-n],'runtime_size_m':[w,h],'actual_original_10cm_decoded_rgb_sha256':digest,'actual_original_crop_file_sha256':sha(f),'actual_original_DTM_sha256':DTMS[key],'actual_original_DSM_sha256':DSMS[key],'actual_raw_source_supported_cells':int(support.sum()),'actual_removed_unmatched_surface_cells':int(support.sum()-ok.sum())})
 (a.out/'observed-surface-detail-manifest.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps(m,indent=2))
if __name__=='__main__':main()
