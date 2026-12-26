#!/usr/bin/env python3
"""Pinned genuine OPW terrain & RGB source; small native isolated pilot only."""
import argparse,hashlib,json,os,subprocess,urllib.request
from pathlib import Path
from osgeo import gdal
import numpy as np
from scipy.ndimage import map_coordinates
from PIL import Image,ImageDraw
BASE='https://s3.eu-west-1.amazonaws.com/catalogue.floodinfo.opw/coastal_aerial_lidar_survey_2021_sw_coast/'
COP='https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N52_00_W011_00_DEM/Copernicus_DSM_COG_10_N52_00_W011_00_DEM.tif'
SKY='https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/1k/kloppenheim_03_puresky_1k.hdr'
TILES={'431000_598000':'f11b3efd48965445dc3ff9f5817bdd5af836d14abf3c41eb3b592f55fc0bde7e','430000_598000':'8eb3d845e538036f63ff380c361e9688dd0fdc366d2e38b508f21e9cdf0d3d65','431000_597000':'8f39b021822a760766ab153331482c2be73268cfa0f7d345a1d7459de9c4e852','431000_599000':'edc12fc416658c959be7ca4881ca7ad63a8b1ea967916c541c0ef412f274264f'}
COP_HASH='7437dfedda4c3d1cfa39f628316daba2449bff69781fe2fe3cdf122ee209e3ec'; SKY_HASH='9806bc452fc8e1564418e7b45b50683732c0b37584423fa026ff0e2edf4eb1ce'; ORTHO_RGB='6bb20bbca2b95a0173d4db14d77fe6254ddb8c0405fba28a2b242a7a3e91bcf7'
ANCHOR=np.array([431230.,598530.]); HEIGHT=42.395573

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def fetch(url,p,digest):
 if not p.exists() or sha(p)!=digest:subprocess.run(['curl','-fsSL','--retry','2','--max-time','180',url,'-o',str(p)],check=True)
 assert sha(p)==digest,(p,sha(p),digest)
def sample(arr,gt,X,Y):
 return map_coordinates(arr,[(gt[3]-Y)/(-gt[5])-.5,(X-gt[0])/gt[1]-.5],order=1,mode='nearest')
def run():
 p=argparse.ArgumentParser();p.add_argument('--cache',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();a.cache.mkdir(parents=True,exist_ok=True); a.out.mkdir(parents=True,exist_ok=True)
 datasets={};coverage={}
 for key,digest in TILES.items():
  path=a.cache/(key+'.tif');fetch(BASE+'elevation_datasets/dtm_tiff/itm/osgm15/500/'+key+'.tif',path,digest);d=gdal.Open(str(path));z=d.ReadAsArray();gt=d.GetGeoTransform();datasets[key]=(z,gt);coverage[key]=float(np.mean(z>-9999));assert z.shape==(2000,2000) and gt[1]==.5 and gt[5]==-.5
 z,gt=datasets['431000_598000']; near_z=z[800:1440,:640];assert np.min(near_z)>-9999
 # Exact vertex coordinates, pixel center offset. At west limit, nearest-edge
 # clamp affects only the outer quarter-metre; route is >=30m from this edge.
 nx=np.arange(431000,431320.001,.5); ny=np.arange(598600,598279.999,-.5);X,Y=np.meshgrid(nx,ny);near=sample(z,gt,X,Y).astype('<f4');assert near.min()>-100
 (near-HEIGHT).astype('<f4').tofile(a.out/'near.bin')
 ortho=a.cache/'ortho-crop.tif'
 if not ortho.exists():
  os.environ['GDAL_DISABLE_READDIR_ON_OPEN']='EMPTY_DIR';os.environ['CPL_VSIL_CURL_ALLOWED_EXTENSIONS']='.tif'
  source='/vsicurl/'+BASE+'ortho_datasets/tiles/itm/100/431000_598000.tif'
  assert gdal.Translate(str(ortho),source,projWin=[431000,598600,431320,598280],creationOptions=['COMPRESS=DEFLATE']) is not None
 rgb=gdal.Open(str(ortho)).ReadAsArray()[:3];assert rgb.shape==(3,3200,3200);assert hashlib.sha256(rgb.tobytes()).hexdigest()==ORTHO_RGB
 # Aerial interpreted feature masks authored on the genuine source crop. No
 # RGB image at runtime: masks are role weights only (different meadow cuts, road, walls).
 # Pixel coordinates are in the 1000x1000 display resampling of the real crop.
 roles=Image.new('L',(1000,1000),96); rd=ImageDraw.Draw(roles);rd.polygon([(82,396),(185,365),(560,257),(625,235),(787,204),(767,492),(525,562),(130,640)],fill=200);rd.polygon([(130,640),(525,562),(767,492),(711,811),(170,961),(0,912),(0,707),(90,675)],fill=139)
 road=Image.new('L',(1000,1000),0);w=ImageDraw.Draw(road);w.line([(827,0),(807,202),(800,345),(797,412),(782,510),(753,625),(723,757),(702,863),(658,1000)],fill=255,width=20,joint='curve')
 wall_lines=[[(82,396),(185,365),(560,257),(625,235),(787,204)],[(82,396),(130,640)],[(130,640),(525,562),(767,492)],[(130,640),(90,675),(0,707)],[(170,961),(711,811)],[(800,345),(1000,382)]]
 wall=Image.new('L',(1000,1000),0);w=ImageDraw.Draw(wall)
 for line in wall_lines:w.line(line,fill=255,width=3,joint='curve')
 Image.merge('RGB',(roles,road,wall)).resize((640,640),Image.Resampling.BILINEAR).save(a.out/'roles.png')
 # A single surveyed source boundary segment near the launch is sampled for
 # low stone-model placement. These are interpreted image features, not surveyed stone heights.
 stone_line=np.array(wall_lines[0],float); stone_world=[[float(431000+x*.32-431230),float(598530-(598600-y*.32))] for x,y in stone_line]
 # Wider source coverage: measured 4 tiles (no data holes stay holes in the
 # measured-only metadata). Distant real Copernicus GLO30 DSM only, not LiDAR.
 cop=a.cache/'copernicus.tif';fetch(COP,cop,COP_HASH);c=gdal.Warp('',str(cop),format='MEM',dstSRS='EPSG:2157',outputBounds=[425000,592000,438000,607000],xRes=30,yRes=30,resampleAlg='bilinear');co=c.ReadAsArray();cg=c.GetGeoTransform()
 xp,yp=np.meshgrid(np.arange(431020,431301,30),np.arange(598300,598581,30));offset=float(np.median(sample(co,cg,xp,yp)-sample(z,gt,xp,yp)));assert abs(offset-.305)<.15
 # Source 40m display grid: genuine lower-resolution 30m DSM distant, where
 # overlapping source 0.5m actual bare-earth values exist use OPW. Near hole
 # aligns grid exactly. Offset is observed local DSM/DTM median, not a datum conversion.
 fx=np.arange(425000,438001,40);fy=np.arange(607000,591999,-40);XX,YY=np.meshgrid(fx,fy);far=sample(co,cg,XX,YY)-offset;far[:, :]=np.maximum(far,-2.)
 measured=np.zeros(far.shape,bool)
 for zz,gg in datasets.values():
  inside=(XX>=gg[0])&(XX<=gg[0]+1000)&(YY<=gg[3])&(YY>=gg[3]-1000)
  ss=sample(zz,gg,XX,YY); use=inside&(ss>-100)&(~measured);far[use]=ss[use];measured|=use
 # OPW near border samples explicitly override matching far-grid vertices.
 edge=(XX>=431000)&(XX<=431320)&(YY<=598600)&(YY>=598280);far[edge]=sample(z,gt,XX,YY)[edge]
 (far-HEIGHT).astype('<f4').tofile(a.out/'far.bin')
 hdr=a.out/'kloppenheim_03_puresky_1k.hdr'; fetch(SKY,hdr,SKY_HASH)
 report={'license':'CC BY 4.0: Contains Irish Public Sector Data (Office of Public Works) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.','source_feature':'floodmaps_coastalsurvey2021southtowestcoast.51','source_uuid':'3deeb826-8e48-44f9-a5a6-15ef603feb30','source_capture':'2021-08-27 to 2021-11-24','crs':'EPSG:2157','vertical':'OSGM15','anchor_e_n_m':ANCHOR.tolist(),'anchor_y_m':HEIGHT,'near_bounds_e_n':[431000,598280,431320,598600],'near_dims':list(near.shape),'near_step_m':.5,'near_sha256':sha(a.out/'near.bin'),'overlap_actual_crop_valid_fraction':float(np.mean(near_z>-9999)),'ortho_rgb_native_sha256':ORTHO_RGB,'dtm_sha256':TILES,'dtm_valid_fraction':coverage,'far_dims':list(far.shape),'far_step_m':40,'far_origin_xz':[float(fx[0]-ANCHOR[0]),float(ANCHOR[1]-fy[0])],'far_sha256':sha(a.out/'far.bin'),'far_measured_vertex_count':int(np.sum(measured)),'coarse_source_sha256':COP_HASH,'coarse_source':'Copernicus GLO30 DSM 30m EGM2008; distant only. Local observed median DSM-DTM offset applied (not official datum transform).','coarse_observed_offset_m':offset,'interpreted_stone_path_local_xz':stone_world,'sky_sha256':SKY_HASH,'sky_source':'Kloppenheim 03 Pure Sky / Poly Haven CC0, not photographed Ireland','route':[[431230,598530,42.395573],[431030,598555,24.856392]],'route_drop_m':17.53918,'route_length_m':201.55644,'role_mask_sha256':sha(a.out/'roles.png'),'claim':'bounded 320m prototype; not complete stage, aerial roles only, no raw close albedo'}
 (a.out/'manifest.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=='__main__':run()
