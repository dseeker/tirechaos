#!/usr/bin/env python3
"""Derive a bounded field-colour signal from exact aligned Sentinel-2 L2A crop.
Input crops are EPSG:2157 10 m nearest for B04/B03/B02 and 20 m nearest for SCL.
All cloud/nonvalid/mostly non-grass cells are excluded; no imagery invented.
"""
import argparse,json,hashlib,zlib,pathlib
from osgeo import gdal,osr
import numpy as np
P=argparse.ArgumentParser()
P.add_argument('source',type=pathlib.Path);P.add_argument('classes',type=pathlib.Path);P.add_argument('output',type=pathlib.Path)
a=P.parse_args();a.output.mkdir(parents=True,exist_ok=True)
gdal.UseExceptions()
ID='S2A_29UPU_20240918_0_L2A'; sha=lambda b:hashlib.sha256(b).hexdigest()
f=json.loads((a.source/(ID+'.json')).read_text())
assert f['id']==ID and f['properties']['earthsearch:boa_offset_applied'] is True
expected=osr.SpatialReference();expected.ImportFromEPSG(2157)
files={}; arrays={}
for band in ('red','green','blue','SCL'):
 p=a.source/(ID+'-'+band+'.tif');d=gdal.Open(str(p))
 step=20 if band=='SCL' else 10
 assert d.GetGeoTransform()==(722040.,float(step),0.,710600.,0.,-float(step))
 assert d.GetSpatialRef().IsSame(expected)
 v=d.ReadAsArray();assert v.shape==(960//step,1440//step)
 assert np.all(v>0); arrays[band]=v
 files[band]={'file':p.name,'sha256':sha(p.read_bytes()),'raw_sha256':sha(v.tobytes()),'shape':list(v.shape),'min':int(v.min()),'max':int(v.max()),'href':f['assets']['scl' if band=='SCL' else band]['href']}
scl=np.repeat(np.repeat(arrays['SCL'],2,0),2,1); assert np.all(np.isin(scl,[4,5]))
# COG pre-applies offset per item flag: apply only measured 0.0001 scale.
rgb=np.stack([arrays[k].astype(np.float64)*.0001 for k in ('red','green','blue')],axis=-1)
raw=zlib.decompress(a.classes.read_bytes());assert sha(raw)=='75982de1d07662b43898741adf34f34e400dde45f135969ea7ac619cfd9d73bc'
cl=np.frombuffer(raw,np.uint8).reshape(480,720)
grass=np.isin(cl,[1,2,3,4]).reshape(96,5,144,5).mean(axis=(1,3))
eligible=(grass>=.80)&(scl==4)
assert eligible.sum()>7000
luma=rgb@np.array([.2126,.7152,.0722]); gch=(rgb[:,:,1]-rgb[:,:,0])/(rgb[:,:,1]+rgb[:,:,0]); bch=rgb[:,:,2]/np.maximum(.00001,rgb.sum(axis=-1))
median=float(np.median(luma[eligible])); gmed=float(np.median(gch[eligible])); bmed=float(np.median(bch[eligible]))
l=np.clip(np.log2(np.maximum(luma,.0001)/median),-1,1)
g=np.clip((gch-gmed)/.16,-1,1)
b=np.clip((bch-bmed)/.10,-1,1)
value=np.stack([l,g,b],axis=-1)
# Neutral inactive cells; retain true source class fraction as coverage.
rgba=np.empty((96,144,4),np.uint8);rgba[:,:,:3]=128;rgba[:,:,3]=0
rgba[:,:,:3][eligible]=np.rint((value[eligible]*.5+.5)*255).astype(np.uint8)
rgba[:,:,3][eligible]=np.rint(grass[eligible]*255).astype(np.uint8)
packed=zlib.compress(rgba.tobytes(),9)
(a.output/'macro_rgba.bin').write_bytes(packed)
manifest={'attribution':'Contains modified Copernicus Sentinel data 2024','license':'https://ewds.climate.copernicus.eu/licences/ec-sentinel','source_catalog':'https://earth-search.aws.element84.com/v1/collections/sentinel-2-l2a/items/'+ID,'source_date':f['properties']['datetime'],'source_id':ID,'processing_baseline':f['properties']['s2:processing_baseline'],'offset_already_applied':True,'scale':.0001,'crs':'EPSG:2157','affine':[722040,10,0,710600,0,-10],'clip_bounds':[722040,709640,723480,710600],'game_min':[-160,-480],'game_span':[1440,960],'size':[144,96],'source':files,'class_raw_sha256':sha(raw),'eligible_cells':int(eligible.sum()),'total_cells':int(eligible.size),'cloud_or_invalid_cells':int((~np.isin(scl,[4,5])).sum()),'scl_20m_counts':{str(int(k)):int(v) for k,v in zip(*np.unique(arrays['SCL'],return_counts=True))},'grass_coverage_min':.80,'ref_luma':median,'ref_green_difference':gmed,'ref_blue_fraction':bmed,'signal_percentiles':{str(q):np.quantile(value[eligible],q,axis=0).tolist() for q in [.05,.25,.5,.75,.95]},'raw_sha256':sha(rgba.tobytes()),'compressed_sha256':sha(packed),'compressed_bytes':len(packed)}
(a.output/'SOURCE-MANIFEST.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps({k:manifest[k] for k in ['eligible_cells','total_cells','cloud_or_invalid_cells','scl_20m_counts','ref_luma','ref_green_difference','ref_blue_fraction','signal_percentiles','raw_sha256','compressed_sha256','compressed_bytes']},indent=2))
