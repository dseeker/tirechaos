#!/usr/bin/env python3
"""Derive conservative flat loch cells from pinned OS polygon and bit-exact DTM.
No terrain edits or bathymetry. NatureScot observed raster cross-check only.
"""
import argparse, hashlib, json, struct, zipfile, zlib
from pathlib import Path
import numpy as np
from matplotlib.path import Path as MPath
from scipy.ndimage import label
from PIL import Image
P=argparse.ArgumentParser(); P.add_argument('--project',type=Path,required=True);P.add_argument('--os-zip',type=Path,required=True);P.add_argument('--eunis',type=Path,required=True);P.add_argument('--out',type=Path,required=True);a=P.parse_args()
sha=lambda b:hashlib.sha256(b).hexdigest()
raw_zip=a.os_zip.read_bytes();assert sha(raw_zip)=='12eb7d810af6edd125d582fa30c142e11baa4c1a2e16c14e430c7aab552377b1' and hashlib.md5(raw_zip).hexdigest()=='1fb46bce2764a0d00f24b8ba8d6b97ed'
S=a.project/'assets/elevation/highland_survey';m=json.loads((S/'manifest.json').read_text()); w,h=m['width'],m['height'];gt=m['crop_geotransform_pixel_edges']; E=gt[0]+(np.arange(w)+.5)*gt[1];N=gt[3]+(np.arange(h)+.5)*gt[5]
raw_compressed=(S/'glencoe_lossless.bin').read_bytes();assert sha(raw_compressed)==m['compressed_sha256'];raw=zlib.decompress(raw_compressed); dem=(np.cumsum(np.cumsum(np.frombuffer(raw,'<i4').reshape(h,w),axis=0),axis=1)/100).astype('<f4'); assert sha(dem.tobytes())==m['original_float32_le_sha256']
z=zipfile.ZipFile(a.os_zip); db=z.read(next(x for x in z.namelist() if x.endswith('NN_SurfaceWater_Area.dbf'))); shp=z.read(next(x for x in z.namelist() if x.endswith('NN_SurfaceWater_Area.shp')));prj=z.read(next(x for x in z.namelist() if x.endswith('NN_SurfaceWater_Area.prj')));assert b'British_National_Grid' in prj or b'British National Grid' in prj
n,dh,dr=struct.unpack_from('<IHH',db,4); ident='85C49003-6F5F-4588-8925-CDC92ED6EA17';rec=next(i for i in range(n) if ident.encode() in db[dh+i*dr:dh+(i+1)*dr]);offset=100
for i in range(rec+1):
 no,l=struct.unpack_from('>2i',shp,offset);data=shp[offset+8:offset+8+l*2];offset+=8+l*2
shape,*bbox=struct.unpack_from('<i4d',data);p,c=struct.unpack_from('<2i',data,36);starts=np.frombuffer(data,'<i4',p,44);pts=np.frombuffer(data,'<f8',c*2,44+4*p).reshape(-1,2);assert shape==5
rings=[MPath(pts[i:j]) for i,j in zip(starts,list(starts[1:])+[c])]
def inside(X,Y):
 xy=np.column_stack([X.ravel(),Y.ravel()]);mask=np.zeros(len(xy),bool)
 for ring in rings:mask^=ring.contains_points(xy)
 return mask.reshape(X.shape)
x0=max(0,np.searchsorted(E,bbox[0])-1);x1=min(w,np.searchsorted(E,bbox[2])+1);y0=max(0,np.searchsorted(-N,-bbox[3])-1);y1=min(h,np.searchsorted(-N,-bbox[1])+1)
X,Y=np.meshgrid(E[x0:x1],N[y0:y1]);mask=inside(X,Y);d=dem[y0:y1,x0:x1]
classes=np.asarray(Image.open(a.eunis)); assert sha(classes.tobytes())=='04e8ab14cf21f235e8b80df283268e80c993832ca625559f44db4e42482ba10e'; C=classes[np.floor((758010-Y)/10).astype(int),np.floor((X-213470)/10).astype(int)]
# Name point from official OS Open Names cross-audit; raster nearest sample is a seed only.
seed_e,seed_n=214192.,756734.;iy,ix=np.unravel_index(((X-seed_e)**2+(Y-seed_n)**2).argmin(),X.shape); assert mask[iy,ix] and int(C[iy,ix])==1
center=float(np.round(np.median(d[mask]),2));assert abs(center-86.66)<.00001
# Exclude rising connected river and irregular shore. Four-neighbour connected component;
# source elevations are water-like surface observations, not underlying ground depth.
L,n=label(mask&(abs(d-center)<=.20));assert L[iy,ix]>0; comp=L==L[iy,ix];assert comp.sum()==144753
cells=comp[:-1,:-1]&comp[1:,:-1]&comp[:-1,1:]&comp[1:,1:]
# Four source corners alone are insufficient at a concave edge. Reject any cell
# where independent subcell witnesses (quarter/eighth positions) leave the official polygon.
r,c=np.where(cells)
for v in [0.,.25,.5,.75,1.]:
 for u in [0.,.25,.5,.75,1.]:
  mx=X[r,c]+u*gt[1];my=Y[r,c]+v*gt[5];cells[r,c]&=inside(mx,my)
r,c=np.where(cells);rr0,rr1=int(r.min()),int(r.max()+1);cc0,cc1=int(c.min()),int(c.max()+1);cropped=cells[rr0:rr1,cc0:cc1].astype(np.uint8)
# Actual maximum DTM in selected component, rounded to the source centimetre
# resolution. This upper representative water skin covers source sampling jitter;
# it is not a gauge reading or bathymetry. No physical terrain is removed.
level=round(float(d[comp].max()),2);assert level==86.86
orig_e=float(X[rr0,cc0]);orig_n=float(Y[rr0,cc0]); launch_e,launch_n=m['launch_easting_northing'];out=a.out;out.mkdir(parents=True,exist_ok=True);data=cropped.tobytes();(out/'loch_cells.bin').write_bytes(data)
cc=np.unique(C[comp],return_counts=True);run_count=int(np.count_nonzero(np.diff(np.pad(cropped.astype(bool),((0,0),(1,1))),axis=1))//2)
manifest={'schema':1,'name':'Loch Achtriochtan (conservative source-derived flat component)','map_source':'Ordnance Survey OS OpenMap Local, NN_SurfaceWater_Area, file October 2026','source_url':'https://api.os.uk/downloads/v1/products/OpenMapLocal/downloads?area=NN&format=ESRI%C2%AE+Shapefile&redirect','source_archive_md5':hashlib.md5(raw_zip).hexdigest(),'source_archive_sha256':sha(raw_zip),'source_shp_sha256':sha(shp),'source_dbf_sha256':sha(db),'source_prj_sha256':sha(prj),'polygon_id':ident,'license':'Open Government Licence v3','attribution':'Contains OS data © Crown copyright and database right 2026; Scottish Public Sector LiDAR © Scottish Government/SEPA/Scottish Water; NatureScot / Space Intelligence Habitat and Land Cover Map Scotland 2024','crs':'EPSG:27700','dtm_float32_sha256':m['original_float32_le_sha256'],'nature_scot_pixel_sha256':sha(classes.tobytes()),'source_polygon_posts_in_full_DTM':int(mask.sum()),'source_polygon_elevation_quantiles_m':np.quantile(d[mask],[0,.25,.5,.75,.9,1]).tolist(),'flat_component_center_m':center,'flat_component_tolerance_m':.20,'flat_connected_posts':int(comp.sum()),'flat_component_class_counts':{str(int(k)):int(v) for k,v in zip(*cc)},'flat_component_elevation_quantiles_m':np.quantile(d[comp],[0,.01,.25,.5,.75,.9,.95,.99,1]).tolist(),'name_seed_bng':[seed_e,seed_n],'surface_level_absolute_m':level,'datum_offset_m':m['datum_offset_m'],'width':int(cropped.shape[1]),'height':int(cropped.shape[0]),'spacing_m':gt[1],'world_origin_xz':[orig_e-launch_e-12.,launch_n-orig_n],'raster_cell_index_origin_rc':[int(y0+rr0),int(x0+cc0)],'mask_sha256':sha(data),'cell_count':int(cropped.sum()),'row_runs':run_count,'covered_area_m2':float(cropped.sum()*gt[1]**2),'source_cell_policy':'all four original measured posts in the named connected ±0.20m component; all 25 quarter-step subcell witnesses inside original OS polygon; no interpolation of water presence','physical_limit':'No bathymetry in LiDAR; preserve all source terrain/collision. Surface level is upper representative skin across measured flat observations, not surveyed depth or water level gauge. Existing shallow-water interaction is game approximation. Rising river and other mapped waters remain excluded.'}
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print(json.dumps(manifest,indent=2))
