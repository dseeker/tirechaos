#!/usr/bin/env python3
"""Retrievable official ESA WorldCover 2021 v200 -> compact exact UTM class fractions.
Requires GDAL Python, numpy, gdalbuildvrt/gdalwarp, curl. No invented geography.
"""
import argparse, hashlib, json, pathlib, subprocess, zlib
from osgeo import gdal
import numpy as np
ANCHOR=(697539.5000008999,5154144.999878633)
R=40000; SAMPLE=20; CELL=80; N=1000
SOURCES={"N45E009":("88702b9b5641a9d72d0f53cbc19afe1ae52786355b23757ef0f7fcc59276b552",106906572),"N45E012":("80f665ce258f470e3d18facf5842f3451c5d66e7010d130bc2d3b1e387f8b7b4",85040674)}
GROUPS=[("forest",(10,95)),("grass_shrub_moss",(20,30,100)),("cropland",(40,)),("built",(50,)),("bare_sparse",(60,)),("snow_ice",(70,)),("water",(80,)),("wetland",(90,))]
BASE="https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/ESA_WorldCover_10m_2021_v200_{}_Map.tif"
def sha(p):return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('--raw-dir',type=pathlib.Path,required=True);p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--fetch',action='store_true'); a=p.parse_args();a.raw_dir.mkdir(parents=True,exist_ok=True);a.output.mkdir(parents=True,exist_ok=True)
 src=[]
 for name,(expected,size) in SOURCES.items():
  file=a.raw_dir/(name+'.tif')
  if a.fetch and not file.exists():subprocess.run(['curl','-L','--fail','--max-time','180','-o',str(file),BASE.format(name)],check=True)
  assert file.stat().st_size==size and sha(file)==expected, f'bad source {name}'
  src.append(str(file))
 vrt=a.raw_dir/'source.vrt';crop=a.raw_dir/'schlern20m.tif'
 subprocess.run(['gdalbuildvrt','-q','-overwrite',str(vrt),*src],check=True)
 x,y=ANCHOR; bbox=[x-R,y-R,x+R,y+R]
 subprocess.run(['gdalwarp','-q','-overwrite','-wm','64','-ovr','NONE','-r','near','-t_srs','EPSG:25832','-te',*map(str,bbox),'-ts','4000','4000','-dstnodata','0','-ot','Byte','-co','COMPRESS=DEFLATE',str(vrt),str(crop)],check=True)
 ds=gdal.Open(str(crop)); z=ds.ReadAsArray();gt=ds.GetGeoTransform();assert z.shape==(4000,4000) and max(abs(gt[i]-v) for i,v in enumerate((bbox[0],20,0,bbox[3],0,-20)))<1e-8
 uniq,counts=np.unique(z,return_counts=True); hist={str(int(k)):int(v) for k,v in zip(uniq,counts)};known={c for _,classes in GROUPS for c in classes};assert set(map(int,uniq))<=known|{0}
 fr=[];group_totals={}
 for name,classes in GROUPS:
  m=np.isin(z,classes).reshape(N,4,N,4).sum(axis=(1,3));group_totals[name]=int(m.sum());fr.append(np.rint(m*(255.0/16.0)).astype(np.uint8))
 # Unclassified/missing samples remain zero; shader fallback weight follows total valid fraction.
 output=[]
 for i in range(2):
  image=np.stack(fr[i*4:i*4+4],axis=-1);raw=image.tobytes();enc=zlib.compress(raw,9);name=f'worldcover_2021_{i}_rgba.bin';(a.output/name).write_bytes(enc)
  output.append({'file':name,'channels':[g[0] for g in GROUPS[i*4:i*4+4]],'encoded_sha256':hashlib.sha256(enc).hexdigest(),'raw_sha256':hashlib.sha256(raw).hexdigest(),'encoded_bytes':len(enc),'raw_bytes':len(raw)})
 assert sum(group_totals.values())==z.size-hist.get('0',0)
 valid=int(z.size-hist.get('0',0)); sums=np.stack(fr).astype(np.int32).sum(0);assert sums.max()<=259
 man={'title':'ESA WorldCover 2021 v200 Schlern geographic horizon fractional classification','license':'CC BY 4.0','attribution':'© ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium','source_page':'https://esa-worldcover.org/en/data-access','dataset_doi':'https://doi.org/10.5281/zenodo.7254221','original_source':[{"tile":name,"url":BASE.format(name),"sha256":v[0],"bytes":v[1]} for name,v in SOURCES.items()],'native_grid':'EPSG:4326, 0.000083333333333 deg, nominal 10m','grid':{'crs':'EPSG:25832','world_origin_e_n':ANCHOR,'bounds_e_s_n_w_order':'minE,minN,maxE,maxN','bounds_e_n':bbox,'size':[N,N],'cell_m':CELL,'sample_m':SAMPLE,'sample_size':[4000,4000],'pixel_centers_world_xz_first':[-39960,-39960],'pixel_centers_world_xz_last':[39960,39960],'axes':'+x east,+z south, row0 north'},'resampling':'GDAL nearest from full native source (-ovr NONE), 4x4 20m categorical sample counts per 80m cell rounded independently to byte fractions; not exact 10m area aggregation','crop_sha256':sha(crop),'class_histogram_20m':hist,'group_samples':group_totals,'valid_sample_fraction':valid/z.size,'quantized_sum_range':[int(sums.min()),int(sums.max())],'output':output,'limitation':'2021 satellite-derived classified surface types, not photographic texture, current seasonal snow, individual buildings, trees, water geometry or exact ground truth; ESA validates 76.7% global overall accuracy; palette authored.'}
 (a.output/'worldcover_2021.json').write_text(json.dumps(man,indent=2)+'\n');print(json.dumps(man,indent=2))
if __name__=='__main__':main()
