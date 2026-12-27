#!/usr/bin/env python3
"""Actual swisstopo classified LiDAR + independent 0.5m DSM. Derive a
bounded canopy-height/peak evidence map for the verified 49-tile region.
2020 survey, 2023 exact DTM, differing vintages; not individual trunk/species.
"""
import argparse,hashlib,json,math,shutil,tempfile,urllib.request,zipfile
from pathlib import Path
import numpy as np
from scipy import ndimage
import laspy
import rasterio
from rasterio.windows import from_bounds
from PIL import Image,ImageDraw
TERRAIN_SHA="983c197ac0c83e5408de9cc50f2475fcd401eb1dfcca7bfa222e584b099e349e"
MANIFEST_SHA="329d4c2fa14aa0b7a3aa603e4ad47f3d047795ae5560c67be0d44608cbee9f6a"
TILES={
 "2784-1189":("43d64280ede86d66470353ebd6e24b355f3593571b38481db6ffe53c000a10a4","e2ff5219a0c586a2b33a9a1e23c0b5ba90cba9156c1e8a7d598b6657676c57d7"),
 "2784-1190":("73e79af2ee342399115531e37b7f6a420b13563dcd1ddb7877edd781e653a8a9","e8e0b940bb69865fdfd9e967dd614d913dbab1b33db025df5fa1f8890219eef0"),
 "2785-1189":("448114ba9d489a521ae282f43e22f3f090f905ab434e940af2a24f302c6e971a","ccd5f55b61041192710705a2993d4d4330902c2f0387178c9f0c22ec691b3dd0"),
 "2785-1190":("e02e976e156fab9f7b03bfae8f0b360bec6a54f0d8d23de34640769a925968dc","97248f87fc7ad11a33e0a49c47ca239b118f2bb25a34ee3f7db334ea724551b6"),
}
E0,N0,E1,N1=2784320.,1189280.,2785440.,1190400.
WX,WZ=3360.,320.
N=1120
def sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  while b:=f.read(1024*1024):h.update(b)
 return h.hexdigest()
def get(url,path,expected):
 if not path.exists():
  print('FETCH',url,flush=True)
  req=urllib.request.Request(url,headers={'User-Agent':'Tire Chaos open source canopy review'})
  with urllib.request.urlopen(req,timeout=240) as r,path.open('wb') as f:shutil.copyfileobj(r,f,1024*1024)
 assert sha(path)==expected,(path,sha(path),expected)
 return {'url':url,'sha256':expected,'bytes':path.stat().st_size}
def provider(tile,kind):
 c='ch.swisstopo.swisssurface3d'+('-raster' if kind=='dsm' else '')
 base=('swisssurface3d-raster' if kind=='dsm' else 'swisssurface3d')+'_2020_'+tile
 return 'https://data.geo.admin.ch/'+c+'/'+base+'/'+base+('_0.5_2056_5728.tif' if kind=='dsm' else '_2056_5728.las.zip')
def save_json(path,v):path.write_text(json.dumps(v,indent=2,sort_keys=True)+'\n')
def load_dtm(path):
 assert sha(path)==TERRAIN_SHA
 d=np.zeros((N*2+1,N*2+1),np.float32);mask=np.zeros(d.shape,bool)
 with zipfile.ZipFile(path) as z:
  m=z.read('regional_source_manifest.json');assert hashlib.sha256(m).hexdigest()==MANIFEST_SHA
  for r in json.loads(m)['microtile_results']:
   b=z.read(r['dtm_file']);assert hashlib.sha256(b).hexdigest()==r['dtm_sha256']
   x=(r['micro'][0]-52)*320; y=(r['micro'][1]-35)*320
   v=np.frombuffer(b,dtype='<f4').reshape(321,321)
   keep=mask[y:y+321,x:x+321]
   assert np.array_equal(d[y:y+321,x:x+321][keep],v[keep])
   d[y:y+321,x:x+321]=v;mask[y:y+321,x:x+321]=True
 assert mask.all() and np.isfinite(d).all()
 return d+1000.
def terrain(d,x,z):
 # area-appropriate bilinear normalization; measured DTM, not a trunk survey.
 fx=(x-E0)*2.;fz=(N1-z)*2.
 ix=np.floor(fx).astype(np.int32);iz=np.floor(fz).astype(np.int32)
 ix=np.clip(ix,0,N*2-1);iz=np.clip(iz,0,N*2-1)
 u=fx-ix;v=fz-iz
 return (d[iz,ix]*(1-u)*(1-v)+d[iz,ix+1]*u*(1-v)+d[iz+1,ix]*(1-u)*v+d[iz+1,ix+1]*u*v)
def main():
 a=argparse.ArgumentParser();a.add_argument('--terrain',type=Path,required=True);a.add_argument('--cache',type=Path,required=True);a.add_argument('--out',type=Path,required=True);a=a.parse_args()
 a.cache.mkdir(parents=True,exist_ok=True);a.out.mkdir(parents=True,exist_ok=True)
 d=load_dtm(a.terrain)
 high=np.zeros((N,N),np.float32);cnt=np.zeros((N,N),np.uint32);highcnt=np.zeros((N,N),np.uint32)
 dsm=np.full((N*2,N*2),np.nan,np.float32)
 inputs=[];total_class={};total_inside=0;veg_inside=0;above2=0;reject_extreme=0
 for tile,(las_sha,dsm_sha) in TILES.items():
  las_url=provider(tile,'las');path=a.cache/las_url.split('/')[-1]
  input_las=get(las_url,path,las_sha);input_las.update({'tile':tile,'role':'classified 2020 airborne LiDAR','source_epsg':2056})
  with zipfile.ZipFile(path) as zz,tempfile.TemporaryDirectory(dir=a.cache) as td:
   members=[x for x in zz.infolist() if x.filename.lower().endswith('.las') and not x.is_dir()]
   assert len(members)==1
   member=members[0];lp=Path(td)/'source.las'
   with zz.open(member) as f,lp.open('wb') as o:shutil.copyfileobj(f,o,1024*1024)
   input_las['las_sha256']=sha(lp);input_las['las_bytes']=lp.stat().st_size
   tile_inside=0;tile_veg=0;tile_above=0;classes={}
   with laspy.open(lp) as reader:
    input_las['point_count']=reader.header.point_count
    crs=reader.header.parse_crs()
    input_las['las_header_crs']=str(crs)
    # Official asset declares 2056. Independently assert header spatial range.
    te,tn=map(int,tile.split('-'))
    assert reader.header.mins[0]>=te*1000-2 and reader.header.maxs[0]<=(te+1)*1000+2
    assert reader.header.mins[1]>=tn*1000-2 and reader.header.maxs[1]<=(tn+1)*1000+2
    for pts in reader.chunk_iterator(1_000_000):
     xx=np.asarray(pts.x);zz=np.asarray(pts.y);yy=np.asarray(pts.z);cl=np.asarray(pts.classification)
     valid=(xx>=E0)&(xx<E1)&(zz>N0)&(zz<=N1)&~np.asarray(pts.withheld,dtype=bool)
     n=int(valid.sum());tile_inside+=n
     if n==0:continue
     labels,counts=np.unique(cl[valid],return_counts=True)
     for label,count in zip(labels,counts):classes[int(label)]=classes.get(int(label),0)+int(count)
     veg=valid&(cl==3)
     if not veg.any():continue
     xx=xx[veg];zz=zz[veg];yy=yy[veg];tile_veg+=len(xx)
     h=yy-terrain(d,xx,zz);row=np.floor(N1-zz).astype(np.int32);col=np.floor(xx-E0).astype(np.int32)
     np.add.at(cnt,(row,col),1)
     good=(h>=2.)&(h<=60.)
     reject_extreme+=int((h>60.).sum())
     tile_above+=int(good.sum())
     np.maximum.at(high,(row[good],col[good]),h[good].astype(np.float32));np.add.at(highcnt,(row[good],col[good]),1)
   input_las.update({'inside_unwithheld_pts':tile_inside,'inside_class_counts':classes,'inside_vegetation_class3':tile_veg,'inside_vegetation_2_60m_above_2023_dtm':tile_above})
   for label,count in classes.items():total_class[label]=total_class.get(label,0)+count
   total_inside+=tile_inside;veg_inside+=tile_veg;above2+=tile_above
  inputs.append(input_las);print('CLASSIFIED TILE',tile,input_las['inside_class_counts'],tile_above,flush=True)
  # Independent exact DSM registration; also 2020 source. Do not equate
  # all DSM objects with trees (buildings etc). Validate vegetation peaks.
  dsm_url=provider(tile,'dsm');dp=a.cache/dsm_url.split('/')[-1]
  input_dsm=get(dsm_url,dp,dsm_sha);input_dsm.update({'tile':tile,'role':'independent official raster surface heights 2020'})
  with rasterio.open(dp) as ds:
   assert ds.crs.to_epsg()==2056 and ds.res==(.5,.5)
   e0=max(E0,ds.bounds.left);e1=min(E1,ds.bounds.right);n0=max(N0,ds.bounds.bottom);n1=min(N1,ds.bounds.top)
   window=from_bounds(e0,n0,e1,n1,ds.transform)
   assert all(abs(q-round(q))<1e-6 for q in (window.col_off,window.row_off,window.width,window.height))
   vals=ds.read(1,window=window,masked=True)
   assert not np.ma.getmaskarray(vals).any() and np.isfinite(vals.data).all()
   x0=int(round((e0-E0)*2));x1=int(round((e1-E0)*2));y0=int(round((N1-n1)*2));y1=int(round((N1-n0)*2))
   assert vals.shape==(y1-y0,x1-x0) and np.isnan(dsm[y0:y1,x0:x1]).all()
   dsm[y0:y1,x0:x1]=vals.data
   input_dsm['epsg']=ds.crs.to_epsg();input_dsm['transform']=list(ds.transform)[:6];input_dsm['crop_pixels']=int(vals.size)
  inputs.append(input_dsm)
 assert np.isfinite(dsm).all() and total_inside>0 and above2>0
 # 0.5m DSM pixels are area-centres offset by a true 0.25m from DTM posts.
 dtm_center=(d[:-1,:-1]+d[1:,:-1]+d[:-1,1:]+d[1:,1:])*.25
 delta=dsm-dtm_center
 dsm_max=delta.reshape(N,2,N,2).max(axis=(1,3))
 # True vegetation class, >=4m above independently registered terrain;
 # source peak neighbourhood must contain enough high classified returns
 # and a corresponding elevated DSM area. This is crown evidence, not
 # botanical species/individual trunk detection.
 support=ndimage.convolve(highcnt.astype(np.float32),np.ones((3,3),np.float32),mode='constant')
 near_dsm=ndimage.maximum_filter(dsm_max,size=3)
 peaks=(high>=4.)&(high==ndimage.maximum_filter(high,size=7))&(support>=6)&(near_dsm>=3)&(abs(high-near_dsm)<=8)
 points=np.argwhere(peaks);points=sorted(points,key=lambda q:(-float(high[tuple(q)]),int(q[0]),int(q[1])))
 # Deterministic 7m minimum spacing, representative measured canopy peaks,
 # not exact trunk coordinates or count of individual trees.
 occupied=np.zeros_like(peaks);seats=[]
 yy,xx=np.mgrid[-7:8,-7:8];circle=xx*xx+yy*yy<49
 for row,col in points:
  if occupied[row,col]:continue
  real_h=float(high[row,col])
  if real_h>42.:continue # conservative alpine representative size limit; raw grid preserved
  if (col//160+52,row//160+35) in [(58,35),(58,36)]:continue
  a0=max(0,row-7);a1=min(N,row+8);b0=max(0,col-7);b1=min(N,col+8)
  occupied[a0:a1,b0:b1]|=circle[a0-row+7:a1-row+7,b0-col+7:b1-col+7]
  seats.append({'world_x':WX+float(col)+.5,'world_z':WZ+float(row)+.5,'measured_height_above_dtm_m':round(real_h,3),'dsm_neighborhood_height_m':round(float(near_dsm[row,col]),3),'classified_high_returns_in_3m':int(support[row,col]),'cell':[int(col),int(row)]})
 assert seats
 canopy_mask=high>=2
 residual=abs(high-dsm_max)[canopy_mask]
 manifest={'source':'swisstopo swissSURFACE3D classified LiDAR class 3, 2020; independent swissSURFACE3D raster DSM 0.5m 2020; existing official swissALTI3D DTM 2023','attribution':'© swisstopo, open government data','source_region_terrain_sha256':TERRAIN_SHA,'source_region_manifest_sha256':MANIFEST_SHA,'source_inputs':inputs,'region_lv95_bounds':[E0,N0,E1,N1],'region_world_bounds':[WX,WZ,WX+N,WZ+N],'native_vegetation_cell_m':1,'original_classified_point_count_inside':total_inside,'inside_class_counts':total_class,'vegetation_class3_inside':veg_inside,'class3_returns_2_60m_above_dtm':above2,'class3_rejected_above_60m':reject_extreme,'actual_canopy_support_cells':int(canopy_mask.sum()),'canopy_support_area_m2':int(canopy_mask.sum()),'canopy_grid_height_quantiles_m':np.quantile(high[canopy_mask],[.05,.5,.95,.99]).tolist(),'same_cell_dsm_abs_residual_quantiles_m':np.quantile(residual,[.05,.5,.95,.99]).tolist(),'raw_peak_candidates':len(points),'representative_peak_count':len(seats),'representative_spacing_m':7.,'protected_authored_pond_cells':[[58,35],[58,36]],'source_note':'Individual classified vegetation returns at actual geographic coordinates; bilinear DTM normalization, 2020 vs 2023 vintages. Representative nonmax-suppressed crown peaks, 1m cell centres, no exact trunk/species/age assertion. Runtime collision and near LOD seats are later illustrative game proxies and candidate acceptance separate. No runtime source downloads.','seats':seats}
 np.savez_compressed(a.out/'swiss_regional_canopy_measurements.npz',highest_class3_m=high,class3_count=cnt,class3_above2_count=highcnt,dsm_minus_2023_dtm_m=delta)
 save_json(a.out/'swiss_regional_canopy_manifest.json',manifest)
 # Source-only board: actual measured classified canopy, DSM height and
 # derived representative peak dots. Never label this as a game render.
 shape=(N,N)
 rgb=np.zeros(shape+(3,),np.uint8);v=np.clip(high/30,0,1)
 rgb[:,:,0]=(v*64).astype(np.uint8);rgb[:,:,1]=(v*245).astype(np.uint8);rgb[:,:,2]=(v*95).astype(np.uint8)
 dsm_img=(np.clip(dsm_max/30.,0,1)*255).astype(np.uint8)
 peak_img=Image.fromarray(rgb.copy());draw=ImageDraw.Draw(peak_img)
 for s in seats:
  x,z=s['cell'];draw.point((x,z),fill=(255,220,80))
 board=Image.new('RGB',(N*3, N+48),(18,24,28));board.paste(Image.fromarray(rgb),(0,48));board.paste(Image.fromarray(dsm_img).convert('RGB'),(N,48));board.paste(peak_img,(N*2,48));dr=ImageDraw.Draw(board)
 for i,label in enumerate(['Class 3 canopy height >2m, measured','Official DSM minus 2023 ground, all objects','Representative canopy peaks, not trunk survey']):dr.text((i*N+10,12),label,fill='white')
 board.save(a.out/'swiss_regional_canopy_source_board.png')
 print('REGIONAL CANOPY SOURCE',json.dumps({k:v for k,v in manifest.items() if k not in ('seats','source_inputs')},sort_keys=True),flush=True)
 print('REGIONAL CANOPY HASH',sha(a.out/'swiss_regional_canopy_manifest.json'),sha(a.out/'swiss_regional_canopy_measurements.npz'),flush=True)
if __name__=='__main__':main()
