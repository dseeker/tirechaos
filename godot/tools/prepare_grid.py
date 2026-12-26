#!/usr/bin/env python3
import json,hashlib,math,zlib
from pathlib import Path
import numpy as np
from osgeo import gdal,osr
from PIL import Image,ImageDraw
root=Path(__file__).parent
p=root/'DTM01_PCR_047021_RDN2008_TM33.zip';digest=hashlib.sha256(p.read_bytes()).hexdigest();assert digest=='6c015aa53a5d3804603b63816351fe3b9044ea9045124e1cd5109c5dbe506e9e'
gdal.UseExceptions();osr.UseExceptions();s=osr.SpatialReference();s.ImportFromEPSG(6708);s.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER);w=s.ExportToWkt();paths=[];native=[]
for src in sorted((root/'dtm047021').glob('*.asc')):
 d=gdal.Open(str(src));v=f'/vsimem/{src.stem}.vrt';gdal.Translate(v,d,format='VRT',outputSRS=w);paths.append(v)
 a=d.ReadAsArray();m=a>-9000;native.append({'name':src.name,'sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'transform':d.GetGeoTransform(),'size':list(a.shape),'valid_fraction':float(m.mean()),'elev_min_max':[float(a[m].min()),float(a[m].max())]})
# Common integer-metre posts, actual bilinear source interpolation. All 4
# independent native gridded sheets retained in source; no gaps filled.
E0,E1,N0,N1=305000,307600,5138900,5141500
r=gdal.Warp('',paths,format='MEM',outputBounds=(E0-.5,N0-.5,E1+.5,N1+.5),xRes=1,yRes=1,srcNodata=-9999.9,dstNodata=-9999.9,srcSRS=w,dstSRS=w,resampleAlg='bilinear',outputType=gdal.GDT_Float32)
h=r.ReadAsArray().astype('<f4');assert h.shape==(2601,2601) and np.isfinite(h).all() and (h>-9000).all()

def sample(e,n):
 u=e-E0;v=N1-n;i=min(int(u),h.shape[1]-2);j=min(int(v),h.shape[0]-2);a=u-i;b=v-j
 return float(h[j,i]*(1-a)*(1-b)+h[j,i+1]*a*(1-b)+h[j+1,i]*(1-a)*b+h[j+1,i+1]*a*b)
# Launch location must be true terrain, no flattening. Audit local support
# at actual known tower crest plus candidate nearby sampled positions.
e0,n0=round(306359.4169),round(5141033.7233); dz,dx=np.gradient(h);slope=np.degrees(np.arctan(np.hypot(dx,dz)))
candidates=[]
for n in range(n0-15,n0+16):
 for e in range(e0-15,e0+16):
  y=h[N1-n,e-E0];ss=slope[N1-n,e-E0]
  if y>2150 and ss<40:candidates.append((float(y),float(ss),e,n))
candidates.sort(reverse=True);print('launch candidates highest legal slope<40:',candidates[:16]);assert candidates
launch_height,launch_slope,launch_e,launch_n=candidates[0]
# Four actual geographic bearings have no fabricated channels/next valley.
refuge_e,refuge_n=306897.453,5139317.1455;refuge_h=sample(refuge_e,refuge_n)
# Actual ground profile along source straight transect (illustration only,
# not gameplay path or forced route); robust measured maxima/drop.
steps=np.linspace(0,1,1000);es=launch_e+(refuge_e-launch_e)*steps;ns=launch_n+(refuge_n-launch_n)*steps;ys=np.array([sample(e,n) for e,n in zip(es,ns)])
print('source summit',launch_e,launch_n,launch_height,launch_slope,'refuge',refuge_h,'profile max',ys.max(),'distance',math.hypot(refuge_e-launch_e,refuge_n-launch_n))
raw=h.tobytes();pbin=root/'montanaia_1m_f32.deflate';pbin.write_bytes(zlib.compress(raw,9));assert zlib.decompress(pbin.read_bytes())==raw
# Geographic route candidate is a square extent not a single lane. Existing
# stage origin convention x=-12,z=0 at the measured launch post.
world_min=[E0-launch_e-12,launch_n-N1];world_max=[E1-launch_e-12,launch_n-N0];datum=1100.0
m={'schema':1,'name':'Val Montanaia, Friulian Dolomites actual measured terrain pilot','source_dataset':'DTM_01_PCRFVG first regional Civil Protection LiDAR 2006-2010, actual source tiles named 2007_09','source_url':'https://irdat.regione.fvg.it/cartogdownload/DTM_PCR/1M/6708/DTM01_PCR_047021_RDN2008_TM33.zip','source_sha256':digest,'source_bytes':p.stat().st_size,'source_native_tiles':native,'source_crs':'EPSG:6708 RDN2008/TM33','source_pixel_registration':'ASCII xllcenter/yllcenter original source, bilinear reprojection onto shared integer-metre output posts','grid_shape':[2601,2601],'spacing_m':1.0,'source_extent_e_n':[E0,N0,E1,N1],'game_world_bounds_xz':[world_min,world_max],'datum_m':datum,'launch_absolute_e_n':[launch_e,launch_n],'launch_absolute_elevation_m':launch_height,'launch_slope_deg':launch_slope,'launch_world_xz':[-12,0],'refuge_absolute_e_n':[refuge_e,refuge_n],'refuge_absolute_elevation_m':refuge_h,'refuge_world_xz':[refuge_e-launch_e-12,launch_n-refuge_n],'terrain_elevation_range_m':[float(h.min()),float(h.max())],'number_valid_posts':h.size,'nodata_count':0,'raw_float32_sha256':hashlib.sha256(raw).hexdigest(),'compressed_sha256':hashlib.sha256(pbin.read_bytes()).hexdigest(),'compressed_bytes':pbin.stat().st_size,'source_metrics':{'source_grid_slope_over_60_deg_fraction':float((slope>60).mean()),'source_grid_slope_over_75_deg_fraction':float((slope>75).mean()),'straight_transect_horizontal_m':math.hypot(refuge_e-launch_e,refuge_n-launch_n),'straight_transect_drop_m':launch_height-refuge_h,'straight_transect_min_max_m':[float(ys.min()),float(ys.max())]},'license':'Source region default IODL v2.0 per official regional policy Art.7 DGR2626/2014; public dataset (RND metadata). Preserve attribution, modification notice, no warranty and regional source ownership.'}
(root/'montanaia-manifest.json').write_text(json.dumps(m,indent=2)+'\n')
# Actual heightfield hillshade visualization only, not a game screenshot.
az,el=np.deg2rad(315),np.deg2rad(40);normal=np.stack((-dx,np.ones_like(h),-dz),axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True);sun=np.array([math.sin(az)*math.cos(el),math.sin(el),-math.cos(az)*math.cos(el)]);shade=np.clip(normal@sun,.05,.95);im=np.uint8(np.clip((.17+.77*shade)*255,0,255));rgb=np.repeat(im[:,:,None],3,axis=-1);Image.fromarray(rgb).resize((1000,1000)).save(root/'montanaia-real-lidar-hillshade.png')
print(json.dumps(m,indent=2));print('PASS exact recovered source ZIP, full 2601² finite measured-grid-derived posts, lossless encoded game resource')
