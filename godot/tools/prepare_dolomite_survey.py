#!/usr/bin/env python3
"""Encode original official South Tyrol Schlern LiDAR GeoTIFF losslessly.
Run with system Python containing GDAL and numpy:
  /usr/bin/python3 godot/tools/prepare_dolomite_survey.py <raw.tif> godot/assets/elevation/dolomite_survey
Integer-centimeter predictor + explicit float32 source bit exceptions;
full reconstruction is checked against every original measured bit.
"""
import argparse, hashlib, json, struct, zlib
from pathlib import Path
from urllib.parse import urlencode
from osgeo import gdal
import numpy as np
SOURCE='https://geoservices9.civis.bz.it/geoserver/wcs?'+urlencode({'service':'WCS','version':'2.0.1','request':'GetCoverage','coverageId':'p_bz-Elevation__DigitalTerrainModel-2.5m','format':'image/tiff'})+'&subset=E%28693326.25%2C701728.75%29&subset=N%285149943.75%2C5158346.25%29'
SOURCE_SHA='eb4204b722fef9f5bcb7f21fef1b1f79af898de6e1b4564a617e02bfa36d4f09'
META='https://geonetwork1.civis.bz.it/geonetwork/geonetwork/api/records/p_bz%3AElevation%3ADigitalTerrainModel-2.5m'
LICENSE='https://creativecommons.org/publicdomain/zero/1.0/'

def sha(x):return hashlib.sha256(x).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('out',type=Path);args=p.parse_args();args.out.mkdir(parents=True,exist_ok=True)
 gdal.UseExceptions();ds=gdal.Open(str(args.source));a=np.ascontiguousarray(ds.ReadAsArray().astype('<f4'));h,w=a.shape;t=ds.GetGeoTransform();nodata=ds.GetRasterBand(1).GetNoDataValue();assert sha(args.source.read_bytes())==SOURCE_SHA,'unexpected raw source bytes';assert (h,w)==(3361,3361);assert t[1]==2.5 and t[5]==-2.5;assert ds.GetSpatialRef().GetAuthorityCode(None)=='25832';assert np.isfinite(a).all() and not np.any(a==nodata)
 sx=sy=1680;launch_e=t[0]+(sx+.5)*t[1];launch_n=t[3]+(sy+.5)*t[5];launch=float(a[sy,sx]);assert abs(launch-2564.37)<.002
 # At centimeter precision almost all source float32s round-trip exactly;
 # encode rare non-centimeter floats as original uint32 bit patterns.
 q=np.rint(a.astype('float64')*100.0).astype('<i4');approx=(q.astype('float64')/100.0).astype('<f4');bad=np.flatnonzero(a.view('<u4').ravel()!=approx.view('<u4').ravel());exc=np.empty((bad.size,2),dtype='<u4');exc[:,0]=bad;exc[:,1]=a.view('<u4').ravel()[bad]
 pred=q.copy();pred[1:,1:]=q[1:,1:]-q[1:,:-1]-q[:-1,1:]+q[:-1,:-1];pred[0,1:]=q[0,1:]-q[0,:-1];pred[1:,0]=q[1:,0]-q[:-1,0]
 raw=pred.astype('<i4').tobytes()+exc.tobytes();compressed=zlib.compress(raw,9)
 # Independent complete decoding and exact bit comparison.
 raw_check=zlib.decompress(compressed);pred2=np.frombuffer(raw_check[:w*h*4],dtype='<i4').reshape(h,w);restored=np.cumsum(np.cumsum(pred2,dtype=np.int64,axis=1),dtype=np.int64,axis=0);restored=(restored.astype('float64')/100.0).astype('<f4');exceptions=np.frombuffer(raw_check[w*h*4:],dtype='<u4').reshape(-1,2);restored.view('<u4').ravel()[exceptions[:,0]]=exceptions[:,1];assert np.array_equal(restored.view('<u4'),a.view('<u4'))
 (args.out/'schlern_lossless.bin').write_bytes(compressed)
 y,x=np.ogrid[:h,:w];xr=(x-sx)*2.5;zr=(y-sy)*2.5;play=(xr>=-2548)&(xr<=2572)&(zr>=-2560)&(zr<=2560);xmin=float(a[play].min());xmax=float(a[play].max());datum=900.0;assert xmin>=datum and xmax==launch
 radius=np.sqrt(xr*xr+zr*zr);theta=np.arctan2(xr,-zr);gy,gx=np.gradient(a,2.5);slope=np.sqrt(gx*gx+gy*gy);basins=[]
 for b in range(8):
  ang=b*np.pi/4;diff=np.arctan2(np.sin(theta-ang),np.cos(theta-ang));cand=play &(radius>=1400)&(radius<=2450)&(np.abs(diff)<np.pi/8)&(slope<.52)
  score=np.where(cand,a+120*slope+np.abs(radius-2050)*.025,np.inf);jj,ii=np.unravel_index(score.argmin(),a.shape);assert cand[jj,ii]
  basins.append({'sector':b,'source_index':[int(ii),int(jj)],'world_xz':[-12.0+float((ii-sx)*2.5),float((jj-sy)*2.5)],'radius_m':float(radius[jj,ii]),'absolute_elevation_m':float(a[jj,ii]),'actual_slope_m_per_m':float(slope[jj,ii]),'drop_m':launch-float(a[jj,ii])})
 drops={}
 for r in [5,10,25,50,100,200,500,1000,1800,2500]:
  vals=[]
  for b in range(8):
   ang=b*np.pi/4;jj=int(round(sy-np.cos(ang)*r/2.5));ii=int(round(sx+np.sin(ang)*r/2.5));vals.append(round(launch-float(a[jj,ii]),4))
  drops[str(r)]=vals
 manifest={'schema':1,'name':'Schlern/Petz South Tyrol real survey terrain','license':'CC0 1.0 Universal','license_url':LICENSE,'metadata_url':META,'source_url':SOURCE,'source_sha256':SOURCE_SHA,'source_filename':args.source.name,'source_bytes':args.source.stat().st_size,'access_date':'2026-12-25','source_crs':'EPSG:25832 ETRS89 / UTM zone 32N','source_vert_datum':'South Tyrol regional orthometric height (official source metadata)','axes':'world +x east, +z south; 1 world unit=1m','geo_transform':list(t),'width':w,'height':h,'spacing_m':2.5,'source_valid_count':w*h,'nodata':nodata,'launch_source_index':[sx,sy],'launch_source_e_n_m':[launch_e,launch_n],'launch_absolute_elevation_m':launch,'launch_world_xz':[-12.0,0.0],'source_world_origin_xz':[-12.0-sx*2.5,-sy*2.5],'datum_offset_m':datum,'actual_source_elevation_range_m':[float(a.min()),float(a.max())],'actual_playable_elevation_range_m':[xmin,xmax],'playable_world_bounds_m':[-2560,2560,-2560,2560],'scenic_apron_extent_m':1600,'eight_bearing_drops_m':drops,'survey_basin_candidates':basins,'basin_selection':'Within independent 45deg sector, radial1400..2450m actual source samples, local measured slope<0.52; minimize actual elevation+120*slope+0.025*abs(radius-2050). Optional geographic milestones, no guaranteed paths.','encoding':'zlib-deflate, little-endian signed int32 centimeter 2D prediction raster then [uint32 row-major index,uint32 original float32 bits] exception pairs','float32_exceptions':int(bad.size),'uncompressed_bytes':len(raw),'compressed_bytes':len(compressed),'compressed_sha256':sha(compressed),'original_float32_le_sha256':sha(a.tobytes()),'exact_float32_reconstruction':True,'interpolation':'Bilinear between actual 2.5m measured posts; existing runtime 1m collision/near mesh sample grid is interpolation, not new surveyed detail. No synthetic relief or height compression.'}
 (args.out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
 print('SCHLERN LOSSLESS',w,h,'pixels',w*h,'exceptions',bad.size,'raw predictor bytes',len(raw),'compressed bytes',len(compressed),'full original bits exact',sha(a.tobytes()),'compressed',sha(compressed));print('BASINS',json.dumps(basins));print('PLAYABLE actual elevation',xmin,xmax,'datum',datum)
if __name__=='__main__':main()
