#!/usr/bin/env python3
"""Observed aerial roles, not direct or colour-graded aerial game albedo."""
import argparse,json,hashlib,os
from pathlib import Path
from osgeo import gdal
import numpy as np
from PIL import Image
BASE='https://s3.eu-west-1.amazonaws.com/catalogue.floodinfo.opw/coastal_aerial_lidar_survey_2021_sw_coast/ortho_datasets/tiles/itm/100/'
EXPECTED={'430000_598000':'9def76ca88ac44d8887ae4737ec5c963f091c37b4973fd70758d9ea061db7a36','431000_597000':'f9d6e4aad1d71aeaf093e11148cada8e62fc713406078385d3ec85de7559fd33','431000_598000':'908520704d0bc71b5f0258c762c513e6327bb12da66b1ca87e6f421703101682','431000_599000':'69a8b8bf54222f6ea91c5940323950737e83fa0e5d17d6a87b0bd211b405c263'}
def linear(rgb):
 a=rgb.astype(np.float32)/255.;return np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def lum(rgb):return rgb@np.array([.2126,.7152,.0722],dtype=np.float32)
def main():
 p=argparse.ArgumentParser();p.add_argument('--cache',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();rgb=gdal.Open(str(a.cache/'ortho-crop.tif')).ReadAsArray()[:3].transpose(1,2,0);lin=linear(rgb);luma=lum(lin);role=Image.open(a.out/'roles.png');m=np.array(role.resize((3200,3200),Image.Resampling.NEAREST));stats={}
 field_masks={'north_open':(m[:,:,0]<110),'central_mown':(m[:,:,0]>170),'south_pasture':((m[:,:,0]>120)&(m[:,:,0]<155))}
 for k,mm in field_masks.items():
  x=mm&(m[:,:,1]<10)&(m[:,:,2]<10);stats[k]={'pixels':int(x.sum()),'median_srgb':np.median(rgb[x],0).tolist(),'median_linear_green_red':float(np.median(lin[x,1]/np.maximum(.0001,lin[x,0]))),'median_linear_luma':float(np.median(luma[x]))}
 # Two metre actual photographed brightness variation relative to observed
 # independent field medians. A scalar reflectance proxy only; no RGB image
 # and no direct photographic shadow/contrast detail used in close shader.
 ll=luma.reshape(160,20,160,20).mean(axis=(1,3));r=np.array(role.resize((160,160),Image.Resampling.NEAREST));base=np.full((160,160),stats['north_open']['median_linear_luma'],np.float32);base[r[:,:,0]>170]=stats['central_mown']['median_linear_luma'];base[(r[:,:,0]>120)&(r[:,:,0]<155)]=stats['south_pasture']['median_linear_luma'];ratio=np.clip(ll/np.maximum(base,.001),.85,1.15);ratio[(r[:,:,1]>10)|(r[:,:,2]>10)]=1.;Image.fromarray(np.uint8(np.rint((ratio-.85)/.30*255))).save(a.out/'near_field_variation.png')
 # Medium distant mapped role atlas: exact ITM 2 x 3km bounds, 10m
 # observation of official aerial average and actual DTM valid sample masks.
 # No Sentinel RGB or clouds in this runtime art candidate.
 medium=np.zeros((300,200,3),np.uint8);med_digests={};valid_count=0;os.environ['GDAL_DISABLE_READDIR_ON_OPEN']='EMPTY_DIR';os.environ['CPL_VSIL_CURL_ALLOWED_EXTENSIONS']='.tif'
 for key,expected in EXPECTED.items():
  path=a.cache/('far-ortho-'+key+'.tif')
  if not path.exists():
   d=gdal.Translate(str(path),'/vsicurl/'+BASE+key+'.tif',width=1000,height=1000,bandList=[1,2,3],resampleAlg='average',creationOptions=['COMPRESS=DEFLATE']);assert d is not None;d=None
  z=gdal.Open(str(path));arr=z.ReadAsArray();dig=hashlib.sha256(arr.tobytes()).hexdigest();assert dig==expected,(key,dig,expected);med_digests[key]=dig
  dt=gdal.Open(str(a.cache/(key+'.tif'))).ReadAsArray();valid=(dt[::2,::2]>-9999)&np.any(arr>0,axis=0);weighted=linear(arr.transpose(1,2,0))*valid[...,None];sums=weighted.reshape(100,10,100,10,3).sum(axis=(1,3));counts=valid.reshape(100,10,100,10).sum(axis=(1,3));actual=sums/np.maximum(counts[...,None],1)
  # Chroma and luminance are local source ROLE proxies, not absolute albedo.
  # A brighter/browner observed field maps to the existing green+drier PBR mix.
  gr=actual[:,:,1]/np.maximum(actual[:,:,0],.001);g=np.clip((1.68-gr)/.70,0,1);bright=np.clip(lum(actual)/stats['north_open']['median_linear_luma'],.65,1.35);v=counts/100.;valid_count+=int(np.sum(v>.95))
  x,n=map(int,key.split('_'));i=(x-430000)//10;j=(600000-n-1000)//10
  medium[j:j+100,i:i+100,:]=np.uint8(np.rint(np.stack([g,(bright-.65)/.70,v],axis=-1)*255.))
 Image.fromarray(medium).save(a.out/'medium_field_roles.png')
 info={'scope':'real source chroma/relative brightness role maps; not direct aerial RGB, no post-filter, no changes to geometry or colliders','near_source_roles_stats':stats,'near_source_relative_field_luma_factor_clamp':[.85,1.15],'near_mask_m_per_pixel':2,'medium_source_actual_opw_ortho_rgb_decoded_sha256':med_digests,'medium_role_mask_bounds_e_n':[430000,597000,432000,600000],'medium_role_mask_m_per_pixel':10,'medium_cells_over95percent_source_valid':valid_count,'medium_unknown_policy':'green PBR proxy fallback; no invented source image','source_art_candidate_base':'existing ambientCG Grass005 CC0 procedural with bitmap elements (not photographic scan) plus photo-derived Poly Haven Leafy Grass for measured drier field mix, original full 3D Grass Medium02/01','palette_source_license':'Contains Irish Public Sector Data (Office of Public Works) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.'}
 (a.out/'art-palette-manifest.json').write_text(json.dumps(info,indent=2));print(json.dumps(info,indent=2))
if __name__=='__main__':main()
