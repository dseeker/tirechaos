#!/usr/bin/env python3
"""Observed NatureScot HLCM 2024 habitat roles; no invented class coverage or height edits.
Renders source-informed PBR proxies, not individual surveyed plants or aerial textures.
Requires GDAL + NumPy + Pillow + SciPy; input official WCS bound to exact bytes.
"""
import argparse, hashlib, json, shutil, urllib.request, re
from pathlib import Path
import numpy as np
from osgeo import gdal
from PIL import Image
from scipy.ndimage import gaussian_filter
p=argparse.ArgumentParser();p.add_argument('--project',type=Path,required=True);p.add_argument('--cache',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
a.cache.mkdir(parents=True,exist_ok=True);a.out.mkdir(parents=True,exist_ok=True);gdal.UseExceptions()
sha=lambda x: hashlib.sha256(x).hexdigest()
base='https://ogc.nature.scot/geoserver/habitatsandspecies/wcs?service=WCS&version=2.0.1&request=GetCoverage&coverageId=habitatsandspecies__HLCM_2024_EUNIS_LEVEL2&subset=E({},{})&subset=N({},{})&format=image/tiff'
local_spec=('eunis2024_level2.tif',(213470,216480,755010,758010),'d4d76f2bf319346c73b91485d64242c0787ab0c1dccc2d35cde9b7d2f29c096a','04e8ab14cf21f235e8b80df283268e80c993832ca625559f44db4e42482ba10e')
far_spec=('eunis2024_exterior_30km.tif',(200000,230000,740000,770000),'b1034a241cdb1f81a5d9ef54ea0ab99d1e5f45b79fda8cbf4e5be01bfd83bdfc','b0f37e3e83828d3a89e6f47a112f93c3675afb6dd909d2133132d69c051d1757')
def source(spec):
 name,bounds,digest,raw=spec;path=a.cache/name;url=base.format(*bounds)
 if not path.exists():
  with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'TireChaos/observed-licensed-data'}),timeout=120) as r:path.write_bytes(r.read())
 actual_file_sha=sha(path.read_bytes())
 # A container re-encoding is permitted only with exact pinned decoded pixels, CRS and bounds.
 if actual_file_sha!=digest: print(f'WCS container re-encoded: {name} {actual_file_sha}')
 d=gdal.Open(str(path));x0,x1,y0,y1=bounds;arr=d.ReadAsArray()
 assert d.GetGeoTransform()==(x0,10.,0.,y1,0.,-10.) and arr.shape==((y1-y0)//10,(x1-x0)//10)
 assert arr.dtype==np.uint8 and sha(arr.tobytes())==raw and d.GetRasterBand(1).GetNoDataValue()==0
 assert d.GetSpatialRef().GetAuthorityCode(None)=='27700'
 return arr, {'url':url,'file_sha256':actual_file_sha,'reference_file_sha256':digest,'pixel_sha256':raw,'bounds_bng':bounds,'native_spacing_m':10,'valid':int((arr!=0).sum()),'total':arr.size}
local,ls=source(local_spec);far,fs=source(far_spec)
# Semantic material-role mixtures, not surveyed species. grass/heath/wet/rock;
# source water/built cells deliberately have no plants; materials are substrate proxies only.
roles={1:(0,0,1,0),2:(.10,.25,.65,0),3:(.16,.14,.70,0),4:(.33,.07,.60,0),5:(.86,.10,.01,.03),6:(.82,.05,.10,.03),7:(.35,.04,.56,.05),8:(.61,.12,.02,.25),9:(.66,.25,.04,.05),10:(.23,.57,.03,.17),11:(.37,.54,.04,.05),12:(.19,.74,.03,.04),13:(.25,.25,.46,.04),14:(.54,.28,.08,.10),15:(.35,.45,.08,.12),16:(.40,.41,.06,.13),17:(.30,.50,.06,.14),18:(.57,.29,.05,.09),19:(.07,.05,.02,.86),20:(.015,.015,0,.97),21:(.87,.01,.10,.02),22:(.06,.02,.05,.87),24:(.25,.48,.06,.21),25:(.06,.02,.62,.30),26:(.35,.05,.04,.56),27:(.03,0,.05,.92),28:(.01,.01,.01,.97),29:(.7,.02,.2,.08)}
assert set(np.unique(local))<=set(roles) and set(np.unique(far))<=set(roles)|{0}
lut=np.zeros((256,4),np.float32)
for i,r in roles.items():lut[i]=r
src=a.project/'assets/elevation/highland_survey';old=a.project/'assets/elevation/highland_survey_art';original=json.loads((src/'manifest.json').read_text());prev=json.loads((old/'habitat_manifest.json').read_text())
assert original['original_float32_le_sha256']==prev['exact_float32_source_sha256']=='42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c'
assert sha((src/'glencoe_lossless.bin').read_bytes())==original['compressed_sha256']
gt=original['crop_geotransform_pixel_edges'];e=gt[0]+(np.arange(0,2981,5)+.5)*gt[1];n=gt[3]+(np.arange(0,2981,5)+.5)*gt[5];ix=np.floor((e-213470)/10).astype(int);iy=np.floor((758010-n)/10).astype(int);assert ix.min()>=0 and ix.max()<local.shape[1] and iy.min()>=0 and iy.max()<local.shape[0]
classes=local[iy[:,None],ix[None,:]];w=lut[classes];w=gaussian_filter(w,(.55,.55,0),mode='nearest');w/=w.sum(-1,keepdims=True)
geom=np.asarray(Image.open(old/'geom_exposure.png').convert('RGBA'),dtype=np.float32)/255
cliff=geom[:,:,0];scree=geom[:,:,1];plants=np.stack([lut[classes][:,:,1]*(1-.8*cliff),lut[classes][:,:,0]*(1-.82*cliff)+.35*lut[classes][:,:,2],.55*lut[classes][:,:,3]*(1-.7*cliff)+.3*scree,lut[classes][:,:,2]],axis=-1)
plants[np.isin(classes,[1,21,22,25,26,27,28,29]),:3]=0
far_roles=lut[far].reshape(600,5,600,5,4).sum(axis=(1,3));valid=(far!=0).reshape(600,5,600,5).sum(axis=(1,3));far_roles/=np.maximum(valid[:,:,None],1)
records=[]
def write(name,img,mode,byte=False):
 q=img.astype(np.uint8) if byte else np.rint(np.clip(img,0,1)*255).astype(np.uint8);path=a.out/name;Image.fromarray(q,mode).save(path,optimize=True);records.append({'file':name,'mode':mode,'size':[q.shape[1],q.shape[0]],'pixel_sha256':sha(q.tobytes()),'png_sha256':sha(path.read_bytes())})
write('habitat_weights.png',w,'RGBA');write('plant_likelihood.png',plants,'RGBA')
for name in ['geom_exposure.png','survey_light_normals.png']:
 row=next(x for x in prev['maps'] if x['file']==name);assert sha((old/name).read_bytes())==row['png_sha256'];shutil.copyfile(old/name,a.out/name);records.append(row)
write('eunis_classes.png',local,'L',True);write('exterior_habitat_weights.png',far_roles,'RGBA');write('exterior_validity.png',valid/25.,'L')
m={**{k:prev[k] for k in ['exact_float32_source_sha256','source_crop_sha256','source_stride_posts','source_sample_spacing_m','source_world_min_xz','source_world_max_xz','source_grid']},'schema':2,'source':'NatureScot / Space Intelligence Habitat and Land Cover Map Scotland 2024 EUNIS level 2, satellite classification','license':'Open Government Licence v3','license_url':'https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/','catalog':'https://www.data.gov.uk/dataset/eaabf688-e1b1-40ac-aee3-1e6b4fe7adc6/naturescot-habitats-and-species-wcs','local':ls,'exterior':fs,'source_limit':'Real satellite-classified categorical habitats at 10m, not a surveyed species, water physics, soil/material or individual object map. Material roles are semantic visual proxies; actual original 1m terrain and gameplay unaffected. NoData retains explicit fallback.','launch_easting_northing':original['launch_easting_northing'],'material_role_lookup':roles,'maps':records,'reference_only':{'source':'Copernicus Sentinel-2 L2A, Element84 COG','scene':'S2B_30VUH_20240906_0_L2A','datetime':'2024-09-06T11:45:43.906Z','sun_azimuth_deg':169.097588039388,'sun_elevation_deg':39.3720005848907,'tci_native_crop_raw_sha256':'76f235bfe0a4208a7d38b94194ef45865ac9719df92af01d0257cc3b5d89200b','scl_full_sha256':'3c09a4aebf1d751d93896a7cebb482e690da61b02cf0f5e625a288da65957388','native_resolution_m':10,'attribution':'Contains modified Copernicus Sentinel data (2024). Reference only; no baked image shadow projected on terrain.'}}
# Native data maps are RGBA channel data, not art sprites. Godot's default
# alpha-border repair modifies RGB where alpha is zero; use the existing
# lossless survey data import recipe explicitly, no VRAM/detection conversion.
template=(old/'habitat_weights.png.import').read_text()
original_res='res://assets/elevation/highland_survey_art/habitat_weights.png'
original_dest='res://.godot/imported/habitat_weights.png-'+hashlib.md5(original_res.encode()).hexdigest()+'.ctex'
for row in records:
 name=row['file'];dest='res://assets/elevation/highland_observed_art/'+name
 new_dest='res://.godot/imported/'+name+'-'+hashlib.md5(dest.encode()).hexdigest()+'.ctex'
 recipe=template.replace(original_res,dest).replace(original_dest,new_dest)
 recipe=re.sub(r'^uid=.*\n','',recipe,flags=re.M)
 assert 'process/fix_alpha_border=false' in recipe and 'detect_3d/compress_to=0' in recipe
 (a.out/(name+'.import')).write_text(recipe)
(a.out/'habitat_manifest.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps({'local':ls,'exterior':fs,'maps':records},indent=2))
