#!/usr/bin/env python3
import argparse,hashlib,json,pathlib,subprocess,zlib,math
import numpy as np
from osgeo import gdal,osr
P=argparse.ArgumentParser();P.add_argument('--regional',type=pathlib.Path,required=True);P.add_argument('--out',type=pathlib.Path,required=True);P.add_argument('--source-dir',type=pathlib.Path,required=True,help='directory containing raw/ and derived/');a=P.parse_args();R=a.source_dir;OUT=a.out;OUT.mkdir(parents=True,exist_ok=True);(R/'derived').mkdir(exist_ok=True)
E,N=697539.5000008999,5154144.999878633; STEP=80; EXT=40000; M=1001
raws=sorted((R/'raw').glob('Copernicus*.tif'));assert len(raws)==2
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
expected=['eaf59e0a1c97c8be53ff38c7ebca4ed1cfd3ba491c4c6dea3302ffe2a5ccb5bb','46b61212f5850f75b5878ea1e14daaa53d3f734820adcb73f2f4f345c1130f33'];assert [sha(p) for p in raws]==expected
vrt=R/'mosaic.vrt';gdal.BuildVRT(str(vrt),[str(p) for p in raws])
# Horizontal only. Do not equate EGM2008 datum to unknown local geoid or
# request a potentially implicit vertical transformation. Pixel centers are
# exact agreed world meter posts including both ±40000 endpoints.
tif=R/'derived'/'schlern_far_80m.tif';bounds=(E-EXT-STEP/2,N-EXT-STEP/2,E+EXT+STEP/2,N+EXT+STEP/2)
subprocess.run(['gdalwarp','-overwrite','-s_srs','EPSG:4326','-t_srs','EPSG:25832','-novshift','-r','bilinear','-te',*[str(x) for x in bounds],'-ts',str(M),str(M),'-dstnodata','-9999','-of','GTiff','-co','COMPRESS=DEFLATE',str(vrt),str(tif)],check=True)
d=gdal.Open(str(tif));height=d.ReadAsArray().astype(np.float32);assert height.shape==(M,M) and np.isfinite(height).all() and height.min()>0 and height.max()<6553.0
geo=d.GetGeoTransform();assert abs(geo[0]-(E-EXT-STEP/2))<1e-6 and abs(geo[3]-(N+EXT+STEP/2))<1e-6 and abs(geo[1]-STEP)<1e-8 and abs(geo[5]+STEP)<1e-8
# Independently official Italian bare-ground TINITALY1.1 national tiles.
# GeoServer bounded WCS rendered numeric DEM samples; exact source output
# 80m and 20m, not original native10m. Independent source checksums pinned.
national=[R/'raw'/'tinitaly_far_80m_wcs.tif',R/'raw'/'tinitaly_near_20m_wcs.tif']
assert [sha(x) for x in national]==['aa1c2ea72db573e1f7997b414a5299f1c5c6ebe9762cef6842518aef78e62490','4f6be6c670767f25b671480cf16f0dd89c2eb311e6ef606e511d619835cb005a']
def reproject(src,extent,step):
 size=extent*2//step+1;cb=(E-extent-step/2,N-extent-step/2,E+extent+step/2,N+extent+step/2)
 output=R/'derived'/f'{src.stem}_registered.tif';out=gdal.Warp(str(output),str(src),srcSRS='EPSG:32632',dstSRS='EPSG:25832',outputBounds=cb,width=size,height=size,resampleAlg='bilinear',srcNodata=-9999,dstNodata=-9999,format='GTiff',creationOptions=['COMPRESS=DEFLATE']);v=out.ReadAsArray().astype(np.float32);out=None;return v,sha(output)
far_nat,far_nat_warp=reproject(national[0],EXT,STEP)
near_nat,near_nat_warp=reproject(national[1],6400,20)
valid=np.isfinite(far_nat)&(far_nat>-1000);near_valid=np.isfinite(near_nat)&(near_nat>-1000)
# Blend only where national coverage ends (8 grid posts ~640m); original
# source values retained elsewhere. Never extrapolate nonexistent national
# data; Copernicus supplies measured actual worldwide fallback.
dist=np.zeros(valid.shape,np.uint8);front=valid.copy()
for i in range(1,9):
 dist[front]=i
 q=np.pad(front,1,constant_values=True);front=front&q[:-2,1:-1]&q[2:,1:-1]&q[1:-1,:-2]&q[1:-1,2:]
weight=np.minimum(dist.astype(np.float32)/8,1);weight=weight*weight*(3-2*weight)
far_fused=np.where(valid,far_nat,0)*weight+height*(1-weight)
# The near WCS bounding edges can have narrow reprojection NoData; near
# surface used only inside 6080m then smoothly blends to far. Fill any
# missing near samples with actual GLO30 data, not synthesized terrain.
near_glo_tif=R/'derived'/'schlern_near_20m.tif';near_bounds=(E-6410,N-6410,E+6410,N+6410)
subprocess.run(['gdalwarp','-overwrite','-s_srs','EPSG:4326','-t_srs','EPSG:25832','-novshift','-r','bilinear','-te',*[str(x) for x in near_bounds],'-ts','641','641','-dstnodata','-9999','-of','GTiff','-co','COMPRESS=DEFLATE',str(vrt),str(near_glo_tif)],check=True)
near_glo=gdal.Open(str(near_glo_tif)).ReadAsArray().astype(np.float32)
near_fused=np.where(near_valid,near_nat,near_glo)
def encode(v,name):
 assert np.isfinite(v).all() and v.min()>0 and v.max()<6553
 q=np.rint(v*10).astype('<u2');r=q.astype(np.float32)/10;err=float(np.max(np.abs(r-v)));assert err<.051
 path=OUT/name;path.write_bytes(zlib.compress(q.tobytes(),9));return r,{'encoded_file':path.name,'encoded_sha256':sha(path),'encoded_bytes':path.stat().st_size,'uncompressed_sha256':hashlib.sha256(q.tobytes()).hexdigest(),'max_quantization_error_m':err,'actual_height_range_m':[float(v.min()),float(v.max())]}
recon,far_meta=encode(far_fused,'schlern_far_80m_u16.bin');near_recon,near_meta=encode(near_fused,'schlern_near_20m_u16.bin')
# Independent original exact native source, original source float32 SHA.
m=json.loads((a.regional/'manifest.json').read_text());W=m['width'];raw=zlib.decompress((a.regional/'schlern_lossless.bin').read_bytes());pred=np.frombuffer(raw[:W*W*4],'<i4').reshape(W,W)
actual=(np.cumsum(np.cumsum(pred,axis=0,dtype=np.int32),axis=1,dtype=np.int32)*.01).astype('<f4');exceptions=np.frombuffer(raw[W*W*4:],'<u4').reshape(-1,2);actual.view('<u4').ravel()[exceptions[:,0]]=exceptions[:,1];assert hashlib.sha256(actual.tobytes()).hexdigest()==m['original_float32_le_sha256']
def sample(arr,x,z,origin_x,origin_z,step):
 u=np.clip((x-origin_x)/step,0,arr.shape[1]-1);v=np.clip((z-origin_z)/step,0,arr.shape[0]-1);ix=np.minimum(np.floor(u).astype(np.int32),arr.shape[1]-2);iz=np.minimum(np.floor(v).astype(np.int32),arr.shape[0]-2);fx=u-ix;fz=v-iz;return (arr[iz,ix]*(1-fx)+arr[iz,ix+1]*fx)*(1-fz)+(arr[iz+1,ix]*(1-fx)+arr[iz+1,ix+1]*fx)*fz
old=lambda x,z:sample(actual,x,z,-4212,-4200,2.5)
far=lambda x,z:sample(recon,x,z,-EXT,-EXT,STEP)
near=lambda x,z:sample(near_recon,x,z,-6400,-6400,20)
coords=np.arange(-4160,4160.1,80);xx,zz=np.meshgrid(coords,coords);diff=old(xx,zz)-far(xx,zz);diff_near=old(xx,zz)-near(xx,zz);ex=np.concatenate([diff[0,:],diff[-1,:],diff[1:-1,0],diff[1:-1,-1]]);ex_near=np.concatenate([diff_near[0,:],diff_near[-1,:],diff_near[1:-1,0],diff_near[1:-1,-1]])
def stats(x):return {'n':x.size,'mean':float(np.mean(x)),'median':float(np.median(x)),'min':float(np.min(x)),'max':float(np.max(x)),'rmse':float(np.sqrt(np.mean(x*x))),'p95_abs':float(np.percentile(np.abs(x),95))}
# Real summit geographic bearing audit. Compare horizon angular envelopes,
# not visibility guarantee through intervening ridge/forest/atmosphere.
eye=2564.3701171875+4;north=[]
for b in range(360):
 ang=np.deg2rad(b);ux=np.sin(ang);uz=-np.cos(ang);edge=4160/max(abs(ux),abs(uz));limit=EXT/max(abs(ux),abs(uz));near_r=np.arange(20,edge+1,20);far_r=np.arange(edge+20,limit-80,80);nheight=old(near_r*ux-12,near_r*uz);fx=far_r*ux-12;fz=far_r*uz;fheight=far(fx,fz);rad=np.maximum(np.abs(fx),np.abs(fz));fheight=np.where(rad<6400,near(fx,fz),fheight);near_a=np.rad2deg(np.arctan2(nheight-eye,near_r));far_a=np.rad2deg(np.arctan2(fheight-eye,far_r));i=int(np.argmax(far_a));north.append(dict(bearing_deg=b,far_horizon_angle_deg=float(far_a[i]),far_peak_distance_m=float(far_r[i]),far_peak_elevation_m=float(fheight[i]),near_max_angle_deg=float(near_a.max()),far_exceeds_near=bool(far_a[i]>near_a.max()+.01),min_far_elevation_m=float(fheight.min()),max_far_elevation_m=float(fheight.max())))
manifest={'schema':1,'name':'Schlern geographical far Alpine extension','source':'INGV TINITALY1.1 national bare-ground DTM, actual native10m data sampled via WCS at 80m and 20m output. Copernicus GLO30 DSM only genuine worldwide data fallback near national NoData edges.','source_access':'https://registry.opendata.aws/copernicus-dem/','official_metadata':'https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM','license':'Copernicus WorldDEM-30 free worldwide license, source acknowledgement required; derived resampling','license_url':'https://docs.sentinel-hub.com/api/latest/static/files/data/dem/resources/license/License-COPDEM-30.pdf','notice':'produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.','source_vertical_datum':'TINITALY public metadata supplies orthometric ground elevations in meters; no formal national geoid transformation specified therein. GLO30 EGM2008 orthometric (EPSG:3855). Provincial inside source uses South Tyrol regional orthometric geoid (exact transformation unavailable). No worldwide/global arbitrary vertical shift, no claim identical datum. Rendered edge residual only including resolution/DSM differences.','source_horizontal':'TINITALY EPSG32632 WGS84/UTM32N numeric WCS source; GLO30 WGS84 geographic EPSG4326 actual 1arcsec posts; horizontal-only reprojected to EPSG25832 ETRS89/UTM32N with GDAL -novshift for GLO30. Local UTM planar approximation, no curvature simulation; preserve published numeric elevations.','world_axes':'world +x East +z South in metres; origin at E697539.5000008999,N5154144.999878633 (Petz located x=-12,z=0). world y=orthometric height -900m, matching existing survey constant; EGM2008 vs regional geoid difference explicitly documented.','source_tiles':[{'filename':p.name,'sha256':sha(p),'bytes':p.stat().st_size,'url':'https://copernicus-dem-30m.s3.amazonaws.com/'+p.stem+'/'+p.name} for p in raws], 'source_derived_warp_sha256':sha(tif),'reprojection':'Official TINITALY WCS server numeric resampling from native 10m to 80m/20m; register output on exact world posts with bilinear horizontal-only transform. GLO30 actual 1arcsec source resampled 80m/20m for fallback. 1001² far and 641² near posts, no NoData, not original native data precision.','gdal_version':gdal.VersionInfo(),'grid_geometry':{'origin_world_xz':[-EXT,-EXT],'world_outer_max_xz':[EXT,EXT],'sample_spacing_m':STEP,'width':M,'height':M,'crs':'EPSG:25832','pixel_edges_geotransform':geo,'world_axis_origin_e_n':[E,N]},'encoding':'zlib deflate row-major little-endian uint16 absolute decimetres; scale .1m','far_grid':far_meta,'near_grid':dict(near_meta,origin_world_xz=[-6400,-6400],world_outer_max_xz=[6400,6400],sample_spacing_m=20,width=641,height=641),'tinitaly_license':'CC BY 4.0','tinitaly_license_url':'https://creativecommons.org/licenses/by/4.0/','tinitaly_attribution':'Tarquini S., I. Isola, M. Favalli, A. Battistini, G. Dotta (2023). TINITALY, a digital elevation model of Italy with a 10 meters cell size (Version 1.1). Istituto Nazionale di Geofisica e Vulcanologia (INGV). https://doi.org/10.13127/tinitaly/1.1. Modified via WCS sampling, horizontal reprojection, fusion at NoData boundary and quantization.','tinitaly_source_metadata':'https://tinitaly.pi.ingv.it/','tinitaly_wcs_metadata':'https://data.ingv.it/en/dataset/807','tinitaly_sources':[{'filename':x.name,'url':x.with_suffix('.url').read_text(),'sha256':sha(x),'bytes':x.stat().st_size,'registered_sha256':w} for x,w in zip(national,[far_nat_warp,near_nat_warp])],'tinitaly_far_valid_fraction':float(valid.mean()),'tinitaly_near_valid_fraction':float(near_valid.mean()),'far_blended_fraction':float(np.mean(weight<1)),'source_conflict_audit':{'world_xz':[3520,4160],'regional_2p5m_elevation_m':2722.62,'glo30_resampled_20m_elevation_m':2323.7825,'independent_native_tinitaly10m_cell_elevation_m':2706.592,'native_tinitaly_small_crop_sha256':'5588c6c04d4a9ec819f2bbebfc8753f865c305c1ebff3661c233e033763325b2','interpretation':'Large source disagreement in a steep crest is not a datum shift; prefer independently crosschecked national DTM.'},'original_regional_float32_sha256':m['original_float32_le_sha256'],'overlap_80m_regional_minus_fused':stats(diff),'inner_edge_80m_regional_minus_fused':stats(ex),'inner_edge_20m_regional_minus_tinitaly':stats(ex_near),'overlap_80m_regional_minus_near20m':stats(diff_near),'horizon_audit_360_bearings':north,'horizon_summary':{'far_exceeds_near_count':sum(x['far_exceeds_near'] for x in north),'all_360_coverage':True,'far_peak_angle_range_deg':[min(x['far_horizon_angle_deg'] for x in north),max(x['far_horizon_angle_deg'] for x in north)]},'limits':'Far scenery only, geographic shape measured by GLO30 DSM (includes vegetation/buildings); no gameplay changes; no new authentic landcover, exact visual palette inferred; terrain lowland/plains only where actual source heights represent those. 80km square does not extend to entire Po plain. Near exact source remains unchanged.'}
(OUT/'schlern_far_80m.json').write_text(json.dumps(manifest,indent=2)+'\n');print({k:manifest[k] for k in ['far_grid','near_grid','tinitaly_far_valid_fraction','tinitaly_near_valid_fraction','far_blended_fraction','inner_edge_80m_regional_minus_fused','inner_edge_20m_regional_minus_tinitaly','horizon_summary']})
