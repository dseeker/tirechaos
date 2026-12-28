#!/usr/bin/env python3
"""Bounded public C1 Sentinel-2 SCL-first AOI for dated macro chroma only.
No whole tiles, no restricted sources, no runtime shader, no absolute terrain claim.
Contains modified Copernicus Sentinel data [2024] if derived chroma is used.
"""
import argparse,hashlib,json,math,os,re,struct,tempfile,zlib
from pathlib import Path
import numpy as np
import requests
from osgeo import gdal
from pyproj import Transformer
from PIL import Image
META_SHA='84699535b2b442ee8259b7c5ab8d1c40743208d30883d9dd4012a8f8bca747ef'
STAGE_SHA='81c669ff3c2556dcb4329b5ac5e0be9d8ba995956e5a26189e5ac1b0b9270c8f'
ARRAY_SHA='5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab'
CAP=24*1024*1024
VALID=(5,11) # strict clear nonvegetated / snow-ice; no cloud/shadow or dark classes
THRESHOLD=.70

def digest(b):return hashlib.sha256(b).hexdigest()
def file_sha(p):return digest(p.read_bytes())
def write_json(p,j):p.write_text(json.dumps(j,indent=2,allow_nan=False)+'\n')
class Budget:
 def __init__(self,path):
  self.path=path;self.records=json.loads(path.read_text()) if path.exists() else [];self.cache=path.parent/'range-cache';self.cache.mkdir(exist_ok=True)
  self.used=sum(r['requested_bytes'] for r in self.records)
 def reserve(self,url,start,end):
  n=end-start+1
  if self.used+n>CAP:raise RuntimeError('24 MiB cumulative public COG requested-range cap; stop before request')
  self.used+=n;r={'url':url,'start':start,'end':end,'requested_bytes':n,'status':'reserved'};self.records.append(r);write_json(self.path,self.records);return r
 def persist(self):write_json(self.path,self.records)

class COG:
 def __init__(self,asset,budget,tempdir):
  self.asset=asset;self.url=asset['href'];self.budget=budget;self.tempdir=tempdir;self.parts={};self.total=None;self.header=self.request(0,16383);self.ranges=[]
  assert self.header[:4]==b'II*\0','only pinned little-endian classic COG supported'
  offset=struct.unpack_from('<I',self.header,4)[0];n=struct.unpack('<H',self.read(offset,2))[0];raw=self.read(offset+2,n*12);self.tags={}
  for i in range(n):
   t,ty,c=struct.unpack_from('<HHI',raw,i*12);field=raw[i*12+8:i*12+12];sz={1:1,2:1,3:2,4:4,12:8}[ty]*c if ty in [1,2,3,4,12] else 0
   if not sz:continue
   v=field[:sz] if sz<=4 else self.read(struct.unpack('<I',field)[0],sz)
   fmt={1:'B',3:'H',4:'I',12:'d'}.get(ty);self.tags[t]=list(struct.unpack('<'+fmt*c,v)) if fmt else v.strip(b'\0').decode('ascii','replace')
  def scalar(t):return self.tags[t][0]
  self.width=scalar(256);self.height=scalar(257);self.bits=scalar(258);self.tw=scalar(322);self.th=scalar(323);self.offsets=self.tags[324];self.counts=self.tags[325];self.nx=math.ceil(self.width/self.tw);self.ny=math.ceil(self.height/self.th)
  assert scalar(259)==8 and scalar(317)==2 and scalar(277)==1 and scalar(339)==1 and self.bits in [8,16] and self.tw==self.th==(512 if self.bits==8 else 1024) and len(self.offsets)==len(self.counts)==self.nx*self.ny,'unexpected native COG layout; do not ingest'
  assert [self.height,self.width]==asset['proj:shape'];assert self.tags[42113]=='0';self.dtype=np.dtype('u1' if self.bits==8 else '<u2')
  scale=self.tags[33550];tie=self.tags[33922];tf=[scale[0],0,tie[3],0,-scale[1],tie[4]];assert tf==asset['proj:transform'],'actual TIFF geolocation mismatch with pinned STAC'
 def request(self,start,end):
  # Reuse only independently hashed prior exact range bytes, no repeated transfer.
  for old in self.budget.records:
   cached=self.budget.cache/(old.get('sha256','')+'.bin')
   if old.get('url')==self.url and old.get('start')==start and old.get('end')==end and old.get('status')=='verified' and cached.is_file():
    b=cached.read_bytes();assert digest(b)==old['sha256'] and len(b)==end-start+1;total=int(old['remote_total_bytes']);assert self.total in [None,total];self.total=total;self.parts[start]=b;return b
  rec=self.budget.reserve(self.url,start,end)
  with requests.get(self.url,headers={'Range':f'bytes={start}-{end}','Accept-Encoding':'identity','User-Agent':'TireChaosOpenDataAOI/1.0'},stream=True,timeout=35) as r:
   rec['http_status']=r.status_code;rec['content_range']=r.headers.get('Content-Range');rec['etag']=r.headers.get('ETag');self.budget.persist()
   if r.status_code!=206:raise RuntimeError('Non-206 response; close without reading full source body')
   m=re.fullmatch(r'bytes (\d+)-(\d+)/(\d+)',r.headers.get('Content-Range',''));assert m and (int(m[1]),int(m[2]))==(start,end)
   total=int(m[3]);assert self.total in [None,total];self.total=total;expected=end-start+1;data=bytearray()
   for chunk in r.iter_content(16384):
    if len(data)+len(chunk)>expected:raise RuntimeError('range exceeded requested bytes; stop')
    data.extend(chunk)
   assert len(data)==expected;b=bytes(data);rec.update(status='verified',actual_bytes=len(b),sha256=digest(b),remote_total_bytes=total);self.budget.persist();(self.budget.cache/(rec['sha256']+'.bin')).write_bytes(b);self.parts[start]=b;return b
 def read(self,off,n):
  for a,b in self.parts.items():
   if a<=off and off+n<=a+len(b):return b[off-a:off-a+n]
  return self.request(off,off+n-1)
 def window(self):
  x,y,w,h=self.asset['planned_window_pixels'];out=np.zeros((h,w),self.dtype);filled=np.zeros((h,w),bool);tile_ids=[]
  for ty in range(y//self.th,(y+h-1)//self.th+1):
   for tx in range(x//self.tw,(x+w-1)//self.tw+1):
    i=ty*self.nx+tx;off,count=self.offsets[i],self.counts[i];assert off>0 and 0<count<2*1024*1024+65536,'unexpected tile range size';payload=self.read(off,count);data=zlib.decompress(payload);assert len(data)==self.tw*self.th*self.dtype.itemsize,'unexpected deflate tile decoded size';tile=np.frombuffer(data,self.dtype).reshape(self.th,self.tw);tile=np.cumsum(tile,axis=1,dtype=np.uint64).astype(self.dtype);tx0,ty0=tx*self.tw,ty*self.th;x0=max(x,tx0);x1=min(x+w,tx0+self.tw);y0=max(y,ty0);y1=min(y+h,ty0+self.th);out[y0-y:y1-y,x0-x:x1-x]=tile[y0-ty0:y1-ty0,x0-tx0:x1-tx0];filled[y0-y:y1-y,x0-x:x1-x]=True;tile_ids.append({'tx':tx,'ty':ty,'offset':off,'bytes':count,'sha256':digest(payload)})
  assert filled.all()
  # Independent GDAL read of exact same remote byte ranges staged in a sparse
  # local TIFF. Never read or claim pixels outside the requested AOI window.
  fd,p=tempfile.mkstemp(suffix='.tif',dir=self.tempdir);os.close(fd)
  try:
   with open(p,'wb') as f:
    f.truncate(self.total)
    for off,data in self.parts.items():f.seek(off);f.write(data)
   ds=gdal.Open(p);assert ds is not None and ds.GetSpatialRef().GetAuthorityCode(None)=='32645';g=ds.GetGeoTransform();t=self.asset['proj:transform'];assert list(g)==[t[2],t[0],t[1],t[5],t[3],t[4]];band=ds.GetRasterBand(1);actual_scale=band.GetScale();actual_offset=band.GetOffset();check=band.ReadAsArray(x,y,w,h);assert check.shape==out.shape and np.array_equal(check,out),'independent GDAL window differs';
   if self.bits==16:
    assert math.isclose(actual_scale,self.asset['raster:bands'][0]['scale'],rel_tol=0,abs_tol=1e-12) and math.isclose(actual_offset,self.asset['raster:bands'][0]['offset'],rel_tol=0,abs_tol=1e-12),'actual TIFF scale/offset does not match STAC'
   ds=None
  finally:os.unlink(p)
  report={'window_pixels':[x,y,w,h],'decoded_native_dtype':str(out.dtype),'array_sha256':digest(out.tobytes()),'independent_GDAL_window_identical':True,'actual_tile_ranges':tile_ids,'actual_remote_total_bytes':self.total,'native_shape':[self.height,self.width],'actual_tiff_transform':t,'native_block_shape':[self.th,self.tw],'actual_GDAL_scale':actual_scale,'actual_GDAL_offset':actual_offset,'compression':'Deflate predictor horizontal','range_parts_count':len(self.parts)}
  return out,report

def coords(asset):
 x,y,w,h=asset['planned_window_pixels'];t=asset['proj:transform'];E,N=np.meshgrid(t[2]+(np.arange(x,x+w)+.5)*t[0],t[5]+(np.arange(y,y+h)+.5)*t[4]);return E,N

def stage_and_source(asset,m,relative):
 e,n=coords(asset);lo,la=Transformer.from_crs(32645,4326,always_xy=True).transform(e,n);lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];X=(lo-lon)*mx;Z=(lat-la)*mz;stage=(X>=-3840)&(X<=3840)&(Z>=-1920)&(Z<=5760);ix=np.clip(np.rint((X+3840)/5).astype(int),0,1536);iz=np.clip(np.rint((Z+1920)/5).astype(int),0,1536);measured=stage&(relative['weight'][iz,ix]>0);return stage,measured,e,n

def counts_on(a,mask):return {str(int(k)):int(v) for k,v in zip(*np.unique(a[mask],return_counts=True))}

def scl_phase(items,m,rel,out,budget):
 result={'threshold_fraction':THRESHOLD,'allowed_scl_classes':list(VALID),'date_status':{},'note':'Only source native 20m SCL windows; full tile cloud is not local validity.'}
 for item in items:
  a=item['assets']['scl'];arr,r=COG(a,budget,out).window();stage,meas,e,n=stage_and_source(a,m,rel);ok=np.isin(arr,VALID);stage_fraction=float(ok[stage].mean());meas_fraction=float(ok[meas].mean());qual=stage_fraction>=THRESHOLD and meas_fraction>=THRESHOLD
  np.savez_compressed(out/(item['id']+'-scl.npz'),scl=arr,stage=stage,measured=meas,east_m=e,north_m=n)
  result['date_status'][item['id']]={'stage_posts':int(stage.sum()),'measured_overlap_posts':int(meas.sum()),'stage_class_histogram':counts_on(arr,stage),'measured_overlap_class_histogram':counts_on(arr,meas),'valid_stage_fraction':stage_fraction,'valid_measured_overlap_fraction':meas_fraction,'qualified_for_RGB':qual,'source_window':r,'scl_npz_sha256':file_sha(out/(item['id']+'-scl.npz'))}
  print('SCL',item['id'],'stage',stage_fraction,'measured',meas_fraction,'qualified',qual,flush=True)
 result['range_requested_bytes']=budget.used;write_json(out/'scl-evidence.json',result)

def rgb_phase(items,m,rel,out,budget):
 evidence=json.loads((out/'scl-evidence.json').read_text());result={'attribution':'Contains modified Copernicus Sentinel data [2024]','dates':{},'note':'Dated valid-only macro chroma; no orthoimage, class inference, geometry, runtime or absolute source claim. RGB calibrated using exact STAC native scale/offset; invalid zero with explicit mask.'};obs=[]
 for item in items:
  id=item['id'];q=evidence['date_status'][id]
  if not q['qualified_for_RGB']:continue
  sclfile=out/(id+'-scl.npz');assert file_sha(sclfile)==q['scl_npz_sha256'];scl=np.load(sclfile)['scl'];bands=[];reports={}
  for k in ['red','green','blue']:
   asset=item['assets'][k];assert asset['raster:bands'][0]['scale']==.0001 and asset['raster:bands'][0]['offset']==-.1 and asset['raster:bands'][0]['nodata']==0
   bp=out/(id+'-'+k+'-window.npy');rp=out/(id+'-'+k+'-window.json')
   if bp.exists() and rp.exists():
    arr=np.load(bp,allow_pickle=False);r=json.loads(rp.read_text());assert digest(arr.tobytes())==r['array_sha256'] and r['independent_GDAL_window_identical']
   else:
    arr,r=COG(asset,budget,out).window();np.save(bp,arr,allow_pickle=False);write_json(rp,r)
   bands.append(arr);reports[k]=r
  asset=item['assets']['red'];stage,meas,E,N=stage_and_source(asset,m,rel);t=item['assets']['scl']['proj:transform'];x0,y0,sw,sh=item['assets']['scl']['planned_window_pixels'];ix=np.floor((E-t[2])/t[0]).astype(int)-x0;iy=np.floor((t[5]-N)/(-t[4])).astype(int)-y0;assert (ix>=0).all() and (ix<sw).all() and (iy>=0).all() and (iy<sh).all();classes=scl[iy,ix];DN=np.stack(bands,axis=-1);rho=DN.astype('f4')*.0001-.1;valid=stage&np.isin(classes,VALID)&np.all(DN>0,axis=2)&np.all(rho>0,axis=2)&np.all(rho<=1.2,axis=2);assert valid.any();chroma=np.zeros_like(rho);chroma[valid]=rho[valid]/rho[valid].sum(1,keepdims=True)
  # Store only source-derived reflectance/chroma and explicit validity; no baked luma/shade inference.
  np.savez_compressed(out/(id+'-rgb-aoi.npz'),reflectance=np.where(valid[...,None],rho,0),chroma=chroma,valid=valid,stage=stage,measured=meas,scene_class=classes,east_m=E,north_m=N)
  row={'source_windows':reports,'stage_posts':int(stage.sum()),'valid_stage_posts':int(valid.sum()),'valid_stage_fraction':float(valid[stage].mean()),'valid_measured_overlap_fraction':float(valid[meas].mean()),'valid_rgb_npz_sha256':file_sha(out/(id+'-rgb-aoi.npz')),'calibrated_reflectance_rgb_p01_p50_p99':np.percentile(rho[valid],[1,50,99],axis=0).tolist(),'source_chroma_rgb_median':np.median(chroma[valid],axis=0).tolist(),'valid_class_histogram':counts_on(classes,valid),'date':item['datetime']};result['dates'][id]=row;obs.append((id,chroma,valid,classes,stage,meas));print('RGB',id,row['valid_stage_fraction'],row['valid_measured_overlap_fraction'],flush=True)
 # Preserve date-specific observations. Never average distinct snow states.
 if obs:
  count=np.zeros(obs[0][2].shape,np.uint8);stage=obs[0][4];meas=obs[0][5]
  for id,ch,v,cl,s,m in obs:assert np.array_equal(s,stage) and np.array_equal(m,meas);count+=v.astype('u1')
  good=count>0;result['cross_date_coverage_diagnostic']={'dates':[x[0] for x in obs],'union_valid_stage_fraction':float(good[stage].mean()),'union_valid_measured_overlap_fraction':float(good[meas].mean()),'date_count_histogram':counts_on(count,stage),'no_dates_blended':True}
  if len(obs)==2:
   both=obs[0][2]&obs[1][2];different=both&(obs[0][3]!=obs[1][3]);result['cross_date_coverage_diagnostic'].update(shared_valid_pixels=int(both.sum()),conflicting_class_pixels=int(different.sum()),conflicting_class_fraction=float(different[both].mean()) if both.any() else 0.)
 result['range_requested_bytes']=budget.used;write_json(out/'rgb-evidence.json',result)

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('metadata',type=Path);p.add_argument('stage_manifest',type=Path);p.add_argument('relative_npz',type=Path);p.add_argument('output',type=Path);p.add_argument('--phase',required=True,choices=['scl','rgb']);a=p.parse_args();assert file_sha(a.metadata)==META_SHA and file_sha(a.stage_manifest)==STAGE_SHA and file_sha(a.relative_npz)==ARRAY_SHA;a.output.mkdir(parents=True,exist_ok=True);j=json.loads(a.metadata.read_text());m=json.loads(a.stage_manifest.read_text());rel=np.load(a.relative_npz,allow_pickle=False);items=[i for i in j['items'] if i['grid_square']=='VL'];assert len(items)==2 and all(i['raster_geometric_full_padded_stage_bounds'] for i in items);budget=Budget(a.output/'range-ledger.json')
 if a.phase=='scl':
  assert not (a.output/'scl-evidence.json').exists(),'do not duplicate source acquisition';scl_phase(items,m,rel,a.output,budget)
 else:
  assert (a.output/'scl-evidence.json').exists() and not (a.output/'rgb-evidence.json').exists(),'SCL must qualify first, no duplicate acquisition';rgb_phase(items,m,rel,a.output,budget)
 print('TOTAL REQUESTED RANGE BYTES',budget.used,'CAP',CAP)
if __name__=='__main__':main()
