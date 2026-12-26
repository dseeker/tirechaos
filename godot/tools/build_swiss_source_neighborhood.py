#!/usr/bin/env python3
"""Build a bounded native source neighborhood crossing a real STAC file seam.
Official COGs fetched only for requested microtiles. Raw source SHA verified,
DTM uses aligned exact bilinear source pixel-center values, photo is native
pixel-area crop/mosaic. Outputs are inputs for a detached Jolt fixture, not a
runtime downloader or whole-map asset bake.
"""
from pathlib import Path
import argparse,hashlib,json,math,shutil,urllib.request,time
import numpy as np
from osgeo import gdal
from PIL import Image
gdal.UseExceptions()
from prepare_swiss_source_coverage import rect_for_micro,deps,DTM_KEYS,PHOTO_KEYS
KEYS=((55,38),(56,38),(57,38))
DATUM=1000.;ANCHOR=(2780960,1190720);SIZE=160;STEP=.5;N=321
def sha(x):return hashlib.sha256(x).hexdigest()
def file_sha(p):
 with p.open('rb') as f:
  h=hashlib.sha256()
  while b:=f.read(1024*1024):h.update(b)
 return h.hexdigest()
def source_file(row,cache,known,kind):
 a=row['native'];name=a['url'].rsplit('/',1)[1]
 path=cache/name
 # Reuse the previously verified existing tile, if provided; download only
 # actual adjacent tile(s) required by requested microtile dependencies.
 reuse=known/('swissalti.tif' if kind=='dtm' else 'swissimage.tif') if known else None
 if not path.exists() and reuse and reuse.exists() and file_sha(reuse)==a['sha256']:
  shutil.copyfile(reuse,path)
 if not path.exists():
  for i in range(3):
   try:
    with urllib.request.urlopen(urllib.request.Request(a['url'],headers={'User-Agent':'Tire Chaos open source geography fixture (swisstopo attribution)'}),timeout=120) as r,path.open('wb') as f:shutil.copyfileobj(r,f,1024*1024)
    if file_sha(path)!=a['sha256']:raise ValueError('published raw SHA mismatch')
    break
   except (OSError,ValueError):
    path.unlink(missing_ok=True)
    if i==2:raise
    time.sleep(2**i)
 assert file_sha(path)==a['sha256'],row['item_id']
 ds=gdal.Open(str(path));g=a['gsd_m'];e0,n0,e1,n1=row['bounds_lv95']
 assert ds.GetSpatialRef().GetAuthorityCode(None)=='2056'
 assert ds.GetGeoTransform()==(float(e0),g,0.,float(n1),0.,-g)
 expected=round(1000/g)
 assert ds.RasterXSize==expected and ds.RasterYSize==expected
 assert ds.RasterCount==(1 if kind=='dtm' else 3)
 return path,ds,{'kind':kind,'item_id':row['item_id'],'tile':row['tile'],'native_gsd_m':g,'sha256':a['sha256'],'bytes':path.stat().st_size,'geotransform':ds.GetGeoTransform(),'size':[ds.RasterXSize,ds.RasterYSize],'source_url':a['url']}
def read_dtm_patch(rect,datasets):
 e0,n0,e1,n1=rect
 e,n=np.meshgrid(e0+np.arange(N)*STEP,n1-np.arange(N)*STEP)
 values=[]
 # Every aligned half-metre vertex is exactly centered among four
 # actual native source pixels; across a file edge sample the appropriate
 # two adjacent files, never clamp a missing neighbor.
 for de,dn in [(-.25,-.25),(-.25,.25),(.25,-.25),(.25,.25)]:
  x=e+de;y=n+dn
  tx=np.floor(x/1000).astype(int);ty=np.floor(y/1000).astype(int)
  out=np.full(x.shape,np.nan,dtype=np.float64)
  for key,ds in datasets.items():
   select=(tx==key[0])&(ty==key[1])
   if not select.any():continue
   ix=np.rint((x[select]-key[0]*1000)/STEP-.5).astype(int)
   iz=np.rint(((key[1]+1)*1000-y[select])/STEP-.5).astype(int)
   minx,maxx=int(ix.min()),int(ix.max());minz,maxz=int(iz.min()),int(iz.max())
   block=ds.ReadAsArray(minx,minz,maxx-minx+1,maxz-minz+1)
   z=block[iz-minz,ix-minx]
   assert np.all(np.isfinite(z)) and np.all(z!=-9999)
   mask=ds.GetRasterBand(1).GetMaskBand().ReadAsArray(minx,minz,maxx-minx+1,maxz-minz+1)
   assert np.all(mask[iz-minz,ix-minx]==255)
   out[select]=z
  assert np.all(np.isfinite(out))
  values.append(out)
 result=(sum(values)/4-DATUM).astype('<f4')
 assert result.shape==(N,N) and np.all(np.isfinite(result))
 return result
def read_photo_patch(rect,datasets,rows):
 e0,n0,e1,n1=rect;gsd=max(rows[k]['native']['gsd_m'] for k in datasets)
 dim=round(SIZE/gsd)
 assert dim*gsd==SIZE or abs(dim*gsd-SIZE)<.00001
 # All selected neighboring source photo tiles have same native GSD in
 # this review. Read original pixels without resampling or invented detail.
 if all(rows[k]['native']['gsd_m']==gsd for k in datasets):
  out=np.empty((dim,dim,3),dtype=np.uint8);covered=np.zeros((dim,dim),dtype=bool)
  for (x,y),ds in datasets.items():
   west=max(e0,x*1000);east=min(e1,(x+1)*1000)
   south=max(n0,y*1000);north=min(n1,(y+1)*1000)
   if west>=east or south>=north:continue
   ox=round((west-e0)/gsd);oz=round((n1-north)/gsd);w=round((east-west)/gsd);h=round((north-south)/gsd)
   sx=round((west-x*1000)/gsd);sz=round(((y+1)*1000-north)/gsd)
   block=ds.ReadAsArray(sx,sz,w,h).transpose(1,2,0)
   assert block.dtype==np.uint8 and block.shape==(h,w,3) and not covered[oz:oz+h,ox:ox+w].any()
   for b in (1,2,3):assert np.all(ds.GetRasterBand(b).GetMaskBand().ReadAsArray(sx,sz,w,h)==255)
   out[oz:oz+h,ox:ox+w]=block;covered[oz:oz+h,ox:ox+w]=True
  assert covered.all()
  return out,gsd,"native exact original pixels, no resampling"
 # Future mixed-resolution source tile sets deliberately use coarsest native
 # resolution and exact area averages (not fake high-resolution upsampling).
 vrt=gdal.BuildVRT('',[ds.GetDescription() for ds in datasets.values()])
 warped=gdal.Warp('',vrt,format='MEM',outputBounds=rect,xRes=gsd,yRes=gsd,resampleAlg=gdal.GRA_Average,dstSRS='EPSG:2056',outputType=gdal.GDT_Byte)
 assert warped.GetGeoTransform()==(float(e0),gsd,0.,float(n1),0.,-gsd)
 out=warped.ReadAsArray().transpose(1,2,0);assert out.shape==(dim,dim,3)
 for b in (1,2,3):assert np.all(warped.GetRasterBand(b).GetMaskBand().ReadAsArray()==255)
 return out,gsd,"coarsest genuine native resolution; average on exact pixel area"
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--catalog',type=Path,required=True);ap.add_argument('--cache',type=Path,required=True);ap.add_argument('--known',type=Path);ap.add_argument('--out',type=Path,required=True);ap.add_argument('--keys',nargs='+',default=['55,38','56,38','57,38']);a=ap.parse_args()
 a.cache.mkdir(parents=True,exist_ok=True);a.out.mkdir(parents=True,exist_ok=True)
 manifest=json.loads(a.catalog.read_text());keys=[tuple(map(int,k.split(','))) for k in a.keys]
 assert len(keys)<=4 and len(set(keys))==len(keys),"bounded review: <=4 explicit microtiles, no blind full-map downloads"
 dtm_rows=manifest['dtm_tiles'];photo_rows=manifest['photo_tiles'];di={tuple(r["tile"]):i for i,r in enumerate(dtm_rows)};pi={tuple(r["tile"]):i for i,r in enumerate(photo_rows)}
 dd=sorted({i for k in keys for i in deps(k,di,pi)['dtm_indices']});pp=sorted({i for k in keys for i in deps(k,di,pi)['photo_indices']})
 assert len(dd)<=8 and len(pp)<=8,"bounded source neighborhoods only"
 sources=[];dtm={};photo={};photo_meta={}
 for i in dd:
  row=dtm_rows[i];path,ds,s=source_file(row,a.cache,a.known,'dtm');sources.append(s);dtm[tuple(row['tile'])]=ds
 for i in pp:
  row=photo_rows[i];path,ds,s=source_file(row,a.cache,a.known,'photo');sources.append(s);photo[tuple(row['tile'])]=ds;photo_meta[tuple(row['tile'])]=row
 fields={};images={};results=[]
 for key in keys:
  row=deps(key,di,pi);rect=rect_for_micro(key)
  dset={tuple(dtm_rows[i]['tile']):dtm[tuple(dtm_rows[i]['tile'])] for i in row['dtm_indices']}
  pset={tuple(photo_rows[i]['tile']):photo[tuple(photo_rows[i]['tile'])] for i in row['photo_indices']}
  grid=read_dtm_patch(rect,dset);im,gsd,method=read_photo_patch(rect,pset,photo_meta);fields[key]=grid;images[key]=im
  base=f'micro_{key[0]:02}_{key[1]:02}'
  raw=a.out/(base+'_dtm_50cm.bin');raw.write_bytes(grid.tobytes())
  png=a.out/(base+'_photo.png');Image.fromarray(im).save(png,compress_level=6)
  result={**row,'world_origin_m':[rect[0]-ANCHOR[0],ANCHOR[1]-rect[3]],'dtm_file':raw.name,'dtm_sha256':file_sha(raw),'grid_shape':[N,N],'native_dtm_gsd_m':.5,'photo_file':png.name,'photo_sha256':file_sha(png),'photo_decoded_sha256':sha(im.tobytes()),'photo_shape':list(im.shape),'photo_native_gsd_m':gsd,'photo_method':method,'altitude_minmax_m':[float(grid.min()+DATUM),float(grid.max()+DATUM)],'altitude_quantiles_m':[float(v+DATUM) for v in np.quantile(grid,[0,.1,.5,.9,1])]}
  results.append(result);print('REAL_SOURCE_MICRO',json.dumps(result,sort_keys=True),flush=True)
 seams=[]
 for k in keys:
  for axis,delta in [('x',(1,0)),('z',(0,1))]:
   q=(k[0]+delta[0],k[1]+delta[1])
   if q not in fields:continue
   a1=fields[k][:,-1] if axis=='x' else fields[k][-1,:];b1=fields[q][:,0] if axis=='x' else fields[q][0,:]
   assert np.array_equal(a1,b1)
   seams.append({'a':list(k),'b':list(q),'axis':axis,'matching_native_grid_posts':len(a1),'max_error_m':float(np.max(np.abs(a1-b1))),'byte_equal':a1.tobytes()==b1.tobytes()})
 result={'source_catalog_sha256':file_sha(a.catalog),'source_inputs':sources,'microtile_results':results,'shared_source_edges':seams,'total_raw_source_bytes':sum(s['bytes'] for s in sources),'runtime_download':False,'dtm_registration':'native .5m source pixel-centers average four values to exact aligned world .5m vertices; no datum or scale change beyond subtracting same established 1000m datum','photo_registration':'pixel-area source exact native crop (or coarsest native exact area averaging when mixed resolution)','footprint_world_area_m2':len(keys)*SIZE*SIZE}
 (a.out/'neighborhood_manifest.json').write_text(json.dumps(result,indent=2)+'\n')
 print('NEIGHBORHOOD_MEASURED',json.dumps({k:v for k,v in result.items() if k!='source_inputs' and k!='microtile_results'}),flush=True)
if __name__=='__main__':main()
