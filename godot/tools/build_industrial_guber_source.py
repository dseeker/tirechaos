#!/usr/bin/env python3
"""Build a real source-derived, native-only Guber quarry exterior review pack.
No physical tutorial corridor edits: original authored gameplay height retained.
Raw provider SHA and actual extent/resolution are checked before derivation.
"""
import argparse,hashlib,json,math,shutil,urllib.request,zipfile
from pathlib import Path
import numpy as np
from scipy import ndimage
from osgeo import gdal
import laspy
E0=2660000.;N1=1199000.;A=math.radians(-20.);C=math.cos(A);S=math.sin(A)
ORIGIN=(2660350.,1197850.);DATUM=865.8300170898438
OUTER=(-220.,-350.,550.,350.,2.);NEAR=(-100.,-180.,420.,180.,1.)
PHOTO_STEP=.5
# Exact physical corridor is not a survey; all source proxies stay beyond a
# documented narrow transition so they cannot occlude or obstruct gameplay.
COURSE=(-20.,-38.,320.,38.);TRANSITION=36.
def sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  while b:=f.read(1024*1024):h.update(b)
 return h.hexdigest()
def get(row,cache,key='asset'):
 name=row[key]; path=cache/name
 url=row.get('href',row.get('url')); expected=row['sha256']
 if not path.exists():
  print('FETCH',name,flush=True)
  req=urllib.request.Request(url,headers={'User-Agent':'Tire Chaos Guber OGD review'})
  with urllib.request.urlopen(req,timeout=240) as r,path.open('wb') as f:shutil.copyfileobj(r,f,1024*1024)
 size=row.get('bytes',row.get('size'));assert path.stat().st_size==size and sha(path)==expected,(name,path.stat().st_size,sha(path));return path
def world_to_source(x,z):return ORIGIN[0]+C*x+S*z,ORIGIN[1]+S*x-C*z
def source_to_world(e,n):
 q=e-ORIGIN[0];r=n-ORIGIN[1];return C*q+S*r,S*q-C*r
def dist(x,z):return np.hypot(np.maximum(np.maximum(COURSE[0]-x,x-COURSE[2]),0.),np.maximum(np.maximum(COURSE[1]-z,z-COURSE[3]),0.))
def sample(a,e,n,step=.5):
 # Pixel-centred source, deterministic explicit bilinear interpolation.
 fx=(e-E0)/step-.5;fy=(N1-n)/step-.5
 i=np.floor(fx).astype(np.int32);j=np.floor(fy).astype(np.int32);u=fx-i;v=fy-j
 assert np.all((i>=0)&(i<a.shape[1]-1)&(j>=0)&(j<a.shape[0]-1))
 if a.ndim==3:u=u[...,None];v=v[...,None]
 return (a[j,i]*(1-u)*(1-v)+a[j,i+1]*u*(1-v)+a[j+1,i]*(1-u)*v+a[j+1,i+1]*u*v)
def raster(path,step,tile):
 ds=gdal.Open(str(path));assert ds is not None
 g=ds.GetGeoTransform();assert g==(2660000.,step,0.,float(tile+1)*1000.,0.,-step),(str(path),g)
 assert ds.GetSpatialRef().GetAuthorityCode(None)=='2056'
 assert ds.RasterXSize==ds.RasterYSize==round(1000/step)
 return ds
def read_dtm(paths,kind):
 rows=[]
 for tile in [1198,1197]:
  p=next(p for p in paths if kind in p.name and f'2660-{tile}' in p.name)
  ds=raster(p,.5,tile);a=ds.ReadAsArray().astype(np.float32);assert a.shape==(2000,2000) and np.isfinite(a).all() and (a!=-9999).all();rows.append(a)
 return np.vstack(rows)
def photo_average(paths):
 rows=[]
 for tile in [1198,1197]:
  p=next(p for p in paths if 'swissimage' in p.name and f'2660-{tile}' in p.name)
  ds=raster(p,.1,tile);assert ds.RasterCount==3
  arr=np.empty((2000,2000,3),np.uint8)
  for y in range(0,10000,500):
   # Exact original 10cm 5×5 area averages, deterministic integer mean.
   a=ds.ReadAsArray(0,y,10000,500);a=np.moveaxis(a,0,-1).reshape(100,5,2000,5,3)
   arr[y//5:y//5+100]=((a.sum((1,3),dtype=np.uint32)+12)//25).astype(np.uint8)
  rows.append(arr)
 return np.vstack(rows)
def save(path,arr):
 arr=np.ascontiguousarray(arr);path.write_bytes(arr.tobytes());return {'file':path.name,'sha256':sha(path),'bytes':path.stat().st_size,'shape':list(arr.shape),'dtype':str(arr.dtype)}
def save_json(path,val):
 path.write_text(json.dumps(val,indent=2,sort_keys=True,allow_nan=False)+'\n');return {'file':path.name,'sha256':sha(path),'bytes':path.stat().st_size}
def build_height(d,grid,out,name):
 x0,z0,x1,z1,k=grid;x,z=np.meshgrid(np.arange(x0,x1+k*.5,k),np.arange(z0,z1+k*.5,k));e,n=world_to_source(x,z)
 y=(sample(d,e,n)-DATUM).astype('<f4');res=save(out/(name+'.f32'),y);res.update({'grid':list(grid),'source_height_min_m':round(float(y.min()+DATUM),3),'source_height_max_m':round(float(y.max()+DATUM),3)});return res

def main():
 p=argparse.ArgumentParser();p.add_argument('--inputs',type=Path,required=True);p.add_argument('--cache',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();a.cache.mkdir(parents=True,exist_ok=True);a.out.mkdir(parents=True,exist_ok=True)
 config=json.loads(a.inputs.read_text());paths=[get(r,a.cache) for r in config['source_assets']];tex=[]
 for r in config['pbr']['assets']:
  t=get(r,a.cache,'file');shutil.copyfile(t,a.out/t.name);tex.append({k:r[k] for k in ['file','sha256','size','role']})
 d=read_dtm(paths,'swissalti3d');dsm=read_dtm(paths,'swisssurface3d-raster');photo=photo_average(paths)
 # Actual independent LAS classification + DSM triangulated source heights.
 veg=np.zeros((2000,1000),np.float32);vegcnt=np.zeros(veg.shape,np.uint32);bld=np.zeros(veg.shape,np.float32);bldcnt=np.zeros(veg.shape,np.uint32);las_stats=[]
 for path in [p for p in paths if p.name.endswith('.las.zip')]:
  with zipfile.ZipFile(path) as z:
   m=[m for m in z.infolist() if m.filename.lower().endswith('.las')];assert len(m)==1
   tile=int(path.name.split('-')[1].split('_')[0]);stats={'file':path.name,'class_counts':{},'inside_unwithheld':0,'raw_member_bytes':m[0].file_size}
   # Streaming the exact ZIP member avoids redundant 600MB raw extraction.
   with z.open(m[0]) as f,laspy.open(f) as reader:
    h=reader.header;stats['point_count']=h.point_count;stats['header_crs']=str(h.parse_crs());stats['header_bounds']=[h.mins.tolist(),h.maxs.tolist()];assert h.mins[0]>=E0-2 and h.maxs[0]<=E0+1002 and h.mins[1]>=tile*1000-2 and h.maxs[1]<=(tile+1)*1000+2
    for pts in reader.chunk_iterator(1000000):
     e=np.asarray(pts.x);n=np.asarray(pts.y);y=np.asarray(pts.z);cl=np.asarray(pts.classification)
     valid=(e>E0+.25)&(e<E0+999.75)&(n>N1-1999.75)&(n<N1-.25)&~np.asarray(pts.withheld,dtype=bool);stats['inside_unwithheld']+=int(valid.sum());labs,counts=np.unique(cl[valid],return_counts=True)
     for code,count in zip(labs,counts):stats['class_counts'][str(int(code))]=stats['class_counts'].get(str(int(code)),0)+int(count)
     for code,dst,cnt in [(3,veg,vegcnt),(6,bld,bldcnt)]:
      pick=valid&(cl==code)
      if not np.any(pick):continue
      ee=e[pick];nn=n[pick];hh=y[pick]-sample(d,ee,nn);row=np.floor(N1-nn).astype(np.int32);col=np.floor(ee-E0).astype(np.int32)
      good=(hh>=1.8)&(hh<=60.);np.maximum.at(dst,(row[good],col[good]),hh[good].astype(np.float32));np.add.at(cnt,(row[good],col[good]),1)
   print('LAS',stats,flush=True);las_stats.append(stats)
 # 1m independent DSM raster max to allow genuine crowns. Temporal differences
 # in active quarry must not create inferred trees on excavated/bare rock.
 dh=(dsm-d).reshape(2000,2,1000,2).max((1,3));rgb1=photo.reshape(2000,2,1000,2,3).mean((1,3));green=rgb1[:,:,1]>np.maximum(rgb1[:,:,0]*.91,rgb1[:,:,2]*1.03)
 veg_ok=(vegcnt>=2)&(veg>=3)&(dh>=2)&(abs(veg-dh)<=5)&green
 # Deterministic representative peak in every 7m source world cell, never
 # claim exact individual trunk/species. All near-course seats excluded.
 yy,xx=np.nonzero(veg_ok);ee=E0+xx+.5;nn=N1-yy-.5;wx,wz=source_to_world(ee,nn);hh=veg[yy,xx]
 allowed=(wx>=OUTER[0]+8)&(wx<=OUTER[2]-8)&(wz>=OUTER[1]+8)&(wz<=OUTER[3]-8)&(dist(wx,wz)>TRANSITION+4)
 rows={}
 for i in np.flatnonzero(allowed):
  key=(math.floor(wx[i]/7),math.floor(wz[i]/7));prev=rows.get(key)
  if prev is None or hh[i]>hh[prev]:rows[key]=i
 trees=[]
 for key,i in sorted(rows.items()):
  trees.append({'x':round(float(wx[i]),4),'z':round(float(wz[i]),4),'height_m':round(float(hh[i]),3),'source_e':float(ee[i]),'source_n':float(nn[i]),'source_lidar_class':3,'height_check_dsm_m':round(float(dh[yy[i],xx[i]]),3)})
 # Building footprints from class6 returns, independent DSM height. These
 # are bounded representative massing footprints, not exact facade surveys.
 b_ok=(bldcnt>=2)&(bld>=2)&(dh>=1.5)&(abs(bld-dh)<=4)
 labels,count=ndimage.label(ndimage.binary_closing(b_ok,iterations=1));buildings=[]
 for i,window in enumerate(ndimage.find_objects(labels),1):
  if window is None:continue
  rr,cc=np.nonzero((labels[window]==i)&b_ok[window]);rr=rr+window[0].start;cc=cc+window[1].start
  if len(rr)<14:continue
  coords=np.stack([cc+.5,2000-rr-.5],1);center=coords.mean(0);cov=np.cov(coords-center,rowvar=False);vals,vs=np.linalg.eigh(cov);u=vs[:,1];u=u if u[0]>=0 else -u;v=np.array([-u[1],u[0]]);p=(coords-center)@np.stack([u,v],1);lo=p.min(0);hi=p.max(0);widths=hi-lo+1.;center=center+np.stack([u,v],1)@((lo+hi)*.5)
  if min(widths)<3 or max(widths)>95 or len(rr)/np.prod(widths)<.42:continue
  wx,wz=source_to_world(E0+center[0],N1-2000+center[1]);radius=float(np.linalg.norm(widths)*.5)
  if wx<OUTER[0]+radius+3 or wx>OUTER[2]-radius-3 or wz<OUTER[1]+radius+3 or wz>OUTER[3]-radius-3 or dist(wx,wz)<TRANSITION+radius:continue
  height=float(np.percentile(bld[rr,cc],90));axisx,axisz=source_to_world(ORIGIN[0]+u[0],ORIGIN[1]+u[1]);buildings.append({'x':round(float(wx),4),'z':round(float(wz),4),'length_m':round(float(widths[0]),3),'width_m':round(float(widths[1]),3),'height_m':round(height,3),'yaw_rad':round(math.atan2(-axisz,axisx),5),'class6_supported_area_m2':int(len(rr)),'source_e':round(float(E0+center[0]),3),'source_n':round(float(N1-2000+center[1]),3)})
 x0,z0,x1,z1,_=OUTER;x,z=np.meshgrid(np.arange(x0+PHOTO_STEP*.5,x1,PHOTO_STEP),np.arange(z0+PHOTO_STEP*.5,z1,PHOTO_STEP));e,n=world_to_source(x,z);srgb=sample(photo,e,n)/255.;rgb=np.where(srgb<=.04045,srgb/12.92,((srgb+.055)/1.055)**2.4);lum=rgb@np.array([.2126,.7152,.0722]);conf=np.clip((lum-.035)/.15,0,1);conf=conf*conf*(3-2*conf);ratio=np.clip(rgb/np.maximum(lum[...,None],.0001),.35,1.8);ratio=1+(ratio-1)*conf[...,None]
 # Relative source chroma only, preserving intrinsic PBR luminance in shader.
 excess=rgb[:,:,1]-np.maximum(rgb[:,:,0]*.95,rgb[:,:,2]*1.02);role=np.clip((excess+.003)/.035,0,1);ri=np.floor(N1-n).astype(np.int32);ci=np.floor(e-E0).astype(np.int32);role=np.maximum(role,veg_ok[ri,ci].astype(np.float64)*.9)
 raw=np.empty((*lum.shape,4),np.uint8);raw[:,:,:3]=np.rint((ratio-.35)/1.45*255).clip(0,255).astype(np.uint8);raw[:,:,3]=np.rint(role*255).astype(np.uint8)
 files={'outer':build_height(d,OUTER,a.out,'guber_outer_dtm'),'near':build_height(d,NEAR,a.out,'guber_near_dtm'),'macro':save(a.out/'guber_photo_chroma.rgba',raw),'trees':save_json(a.out/'guber_canopy.json',trees),'buildings':save_json(a.out/'guber_building_massing.json',buildings)}
 manifest={'schema':1,'attribution':config['official_source'],'license':config['license'],'source_assets':config['source_assets'],'geology_atlas':config['geology_atlas'],'geological_type_locality_lv95':config['geological_type_locality_lv95'],'source_origin_lv95':list(ORIGIN),'source_angle_degrees_from_east':-20,'source_vertical_datum_m':DATUM,'scale_m_per_game_unit':1.,'source_dtm_lattice_m':.5,'source_photo_original_m':.1,'macro_derived_world_step_m':PHOTO_STEP,'course_bounds_preserved':COURSE,'transition_m':TRANSITION,'source_las_stats':las_stats,'source_vegetation_supported_cells':int(veg_ok.sum()),'source_building_supported_cells':int(b_ok.sum()),'representative_canopies':len(trees),'representative_building_massings':len(buildings),'files':files,'pbr':{'source':config['pbr']['source'],'author':config['pbr']['author'],'license':config['pbr']['license'],'physical_width_m':1.8,'representative_only':True,'assets':tex},'interpretation':'Actual measured exterior DTM and source photo chroma without baked brightness. Color and canopy/massing classification are derived; representative art, not exact species or facade. Gameplay corridor remains authored and unchanged.'}
 save_json(a.out/'guber_source_manifest.json',manifest);(a.out/'.gdignore').touch();print(json.dumps({k:manifest[k] for k in ['representative_canopies','representative_building_massings','source_vegetation_supported_cells','source_building_supported_cells','files']},indent=2),flush=True)
if __name__=='__main__':main()
