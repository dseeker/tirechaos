#!/usr/bin/env python3
"""Actual Sentinel-2 L2A crop exactly aligned to real Dingle DEM posts.
No cloud/shadow/water fill; relative BOA spectral macro signal only.
"""
import json,pathlib,hashlib,zlib
import numpy as np
from osgeo import gdal,osr
gdal.UseExceptions()
P=pathlib.Path(__file__).parent
ID='S2B_29UMT_20240519_0_L2A'
f=json.loads((P/(ID+'.json')).read_text());assert f['id']==ID and f['properties']['earthsearch:boa_offset_applied'] is True
sha=lambda v:hashlib.sha256(v).hexdigest()
expected_aff=(-10.283541666666667,1./7200.,0.,52.225972222222223,0.,-1./10800.)
srs=osr.SpatialReference();srs.ImportFromEPSG(4326);srs.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
src={};weights={}
for band in ('red','green','blue','SCL'):
 p=P/(ID+'-'+band+'.tif');d=gdal.Open(str(p))
 assert d.RasterXSize==699 and d.RasterYSize==681 and d.GetSpatialRef().IsSame(srs)
 assert np.max(np.abs(np.asarray(d.GetGeoTransform())-np.asarray(expected_aff)))<1e-12
 a=d.ReadAsArray();src[band]=a
 weights[band]={'file':p.name,'sha256':sha(p.read_bytes()),'raw_sha256':sha(a.tobytes()),'shape':list(a.shape),'href':f['assets']['scl' if band=='SCL' else band]['href']}
nodata=(src["red"]==0)|(src["green"]==0)|(src["blue"]==0);valid=np.isin(src["SCL"],[4,5])&~nodata;vegetation=(src["SCL"]==4)&~nodata
rgb=np.stack([src[k].astype(float)*.0001 for k in ('red','green','blue')],axis=-1)
# Same source grid as DEM: each geographic post cell is 3x3 actual
# nearest target subcells (~9.5×10.3m), no invented source resolution.
count=valid.reshape(227,3,233,3).sum((1,3))
sumrgb=(rgb*valid[:,:,None]).reshape(227,3,233,3,3).sum((1,3))
meanrgb=sumrgb/np.maximum(count[:,:,None],1)
luma=rgb@np.array([.2126,.7152,.0722]);gch=(rgb[:,:,1]-rgb[:,:,0])/np.maximum(.00001,rgb[:,:,1]+rgb[:,:,0]);bch=rgb[:,:,2]/np.maximum(.00001,rgb.sum(-1))
ref_l=float(np.median(luma[vegetation]));ref_g=float(np.median(gch[vegetation]));ref_b=float(np.median(bch[vegetation]))
l=meanrgb@np.array([.2126,.7152,.0722]);g=(meanrgb[:,:,1]-meanrgb[:,:,0])/np.maximum(.00001,meanrgb[:,:,1]+meanrgb[:,:,0]);b=meanrgb[:,:,2]/np.maximum(.00001,meanrgb.sum(-1))
signal=np.stack([np.clip(np.log2(np.maximum(l,.0001)/ref_l),-1,1),np.clip((g-ref_g)/.16,-1,1),np.clip((b-ref_b)/.10,-1,1)],axis=-1)
eligible=count>=5
rgba=np.empty((227,233,4),np.uint8);rgba[:,:,:3]=128;rgba[:,:,3]=0
rgba[:,:,:3][eligible]=np.rint((signal[eligible]*.5+.5)*255).astype(np.uint8)
rgba[:,:,3][eligible]=np.rint(count[eligible]/9*255).astype(np.uint8)
packed=zlib.compress(rgba.tobytes(),9)
(P/'dingle_macro_rgba.bin').write_bytes(packed)
# Actual source preview (diagnostic only), clear BOA RGB converted to sRGB
# after fixed 1.8 display gain. Invalid source positions shown neutral gray.
linear=np.clip(rgb*1.8,0,1);srgb=np.where(linear<=.0031308,12.92*linear,1.055*linear**(1/2.4)-.055)
view=np.rint(srgb*255).astype(np.uint8);view[~valid]=[72,76,80]
(P/'source-preview.ppm').write_bytes(b'P6\n699 681\n255\n'+view.tobytes())
manifest={'attribution':'Contains modified Copernicus Sentinel data 2024','license':'https://ewds.climate.copernicus.eu/licences/ec-sentinel','source_catalog':'https://earth-search.aws.element84.com/v1/collections/sentinel-2-l2a/items/'+ID,'source_date':f['properties']['datetime'],'source_id':ID,'source_crs':'EPSG:4326','source_subcell_affine':list(expected_aff),'source_subcell_size':[699,681],'source_native_sensor_rgb_m':10,'source_native_sensor_scl_m':20,'target_size':[233,227],'target_post_affine':[-10.283541666666667,1/2400.,0.,52.225972222222223,0.,-1/3600.],'target_native_local_spacing_m':[28.504120847805527,30.908521075428528],'terrain_exact_raw_sha256':'0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64','game_transform':'u=116-world_z/28.504120847805527;v=113-(world_x-560)/30.908521075428528','source_files':weights,'source_clear_45_pixels':int(valid.sum()),'source_rgb_nodata_pixels':int(nodata.sum()),'source_clear_rgb_nodata_excluded':int((np.isin(src["SCL"],[4,5])&nodata).sum()),'source_total':int(valid.size),'source_scl_counts':{str(int(k)):int(v) for k,v in zip(*np.unique(src['SCL'],return_counts=True))},'target_eligible_at_least_5_of_9':int(eligible.sum()),'target_total':int(eligible.size),'target_no_clear':int((count==0).sum()),'target_masked':int((~eligible).sum()),'target_valid_coverage_mean':float((rgba[:,:,3].astype(float)/255).mean()),'source_reference':[ref_l,ref_g,ref_b],'signal_quantiles':{str(q):np.quantile(signal[eligible],q,axis=0).tolist() for q in [.05,.25,.5,.75,.95]},'raw_sha256':sha(rgba.tobytes()),'compressed_sha256':sha(packed),'compressed_bytes':len(packed)}
(P/'SOURCE-MANIFEST.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps({k:v for k,v in manifest.items() if k not in ('source_files',)},indent=2))
