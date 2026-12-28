#!/usr/bin/env python3
"""Select one actual dated Sentinel native AOI, preserve strict validity and source class.
No cross-date snow blending; no orthoimage, physical geometry, runtime or lighting claim.
Contains modified Copernicus Sentinel data [2024].
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from pyproj import Transformer
from PIL import Image,ImageDraw,ImageFont
from acquire_everest_sentinel_aoi import META_SHA,STAGE_SHA,ARRAY_SHA
APR='S2A_T45RVL_20240401T045819_L2A';MAR='S2B_T45RVL_20240317T045840_L2A'
APR_SHA='5874f1b263184a068a01935df0b325622c6ae777c08bc1fe3f91b0a555baba84'
MAR_SHA='966d14045e15267ce8dda7b731525ef2541d1d7ef07ad3f880b278da7dde707f'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('metadata',type=Path);p.add_argument('stage_manifest',type=Path);p.add_argument('relative_npz',type=Path);p.add_argument('aoi_folder',type=Path);p.add_argument('output',type=Path);p.add_argument('--native-review',type=Path);a=p.parse_args();assert sha(a.metadata)==META_SHA and sha(a.stage_manifest)==STAGE_SHA and sha(a.relative_npz)==ARRAY_SHA;a.output.mkdir(parents=True,exist_ok=True)
 ap=a.aoi_folder/(APR+'-rgb-aoi.npz');mp=a.aoi_folder/(MAR+'-rgb-aoi.npz');assert sha(ap)==APR_SHA and sha(mp)==MAR_SHA;A=np.load(ap,allow_pickle=False);M=np.load(mp,allow_pickle=False);ev=json.loads((a.aoi_folder/'rgb-evidence.json').read_text());m=json.loads(a.stage_manifest.read_text());meta=json.loads(a.metadata.read_text());rel=np.load(a.relative_npz,allow_pickle=False);item=next(i for i in meta['items'] if i['id']==APR);asset=item['assets']['red'];t=asset['proj:transform'];x0,y0,w,h=asset['planned_window_pixels'];lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];tr=Transformer.from_crs(4326,32645,always_xy=True)
 xs=np.arange(-3840,3840+1,10.);zs=np.arange(-1920,5760+1,10.);X,Z=np.meshgrid(xs,zs);E,N=tr.transform(lon+X/mx,lat-Z/mz);c=np.floor((E-t[2])/t[0]).astype(int)-x0;r=np.floor((t[5]-N)/(-t[4])).astype(int)-y0;assert (c>=0).all() and (c<w).all() and (r>=0).all() and (r<h).all()
 valid=A['valid'][r,c];classif=A['scene_class'][r,c];chroma=A['chroma'][r,c];reflectance=A['reflectance'][r,c];assert np.all(np.isin(classif[valid],[5,11])) and np.all(chroma[~valid]==0) and np.all(reflectance[~valid]==0)
 # Preserve date-specific normalized reflectance ratios, not image luminance.
 rgba=np.zeros(valid.shape+(4,),np.uint8);rgba[:,:,:3]=np.rint(chroma*255.).astype('u1');rgba[:,:,3]=valid.astype('u1')*255;source_class=np.where(valid,np.where(classif==11,255,128),0).astype('u1')
 Image.fromarray(rgba,'RGBA').save(a.output/'april1-local-chroma.png');Image.fromarray(source_class,'L').save(a.output/'april1-local-class.png')
 # Actual calibrated source values and strict mask kept separately, with native data untouched.
 np.savez_compressed(a.output/'april1-local-data.npz',rgb_chroma=chroma,reflectance=reflectance,valid=valid,scene_class=classif,source_row=r,source_column=c,x_m=xs,z_m=zs)
 both=A['valid']&M['valid'];conflict=both&(A['scene_class']!=M['scene_class']);assert int(conflict.sum())==40419
 # Never average different source snow states. The independent March source is preserved only as cross-check.
 stable=np.where(conflict,0,np.where(A['valid'],A['scene_class'],np.where(M['valid'],M['scene_class'],0))).astype('u1');np.savez_compressed(a.output/'date-class-conflict.npz',both_valid=both,class_conflict=conflict,stable_or_single_class=stable)
 measured=rel['weight'][::2,::2]>0;assert measured.shape==valid.shape
 info={'schema':'tire-chaos-everest-dated-macro-reference-v1','selected_item':APR,'source_date':'2024-04-01','independent_crosscheck_item':MAR,'crosscheck_date':'2024-03-17','source_date_not_2017_DEM':True,'attribution':'Contains modified Copernicus Sentinel data [2024]','source_metadata_sha256':META_SHA,'relative_geometry_source_sha256':ARRAY_SHA,'source_april_rgb_npz_sha256':APR_SHA,'source_march_rgb_npz_sha256':MAR_SHA,'source_native_rgb_spacing_m':10,'source_native_SCL_spacing_m':20,'source_local_sampling':'nearest source pixel center mapping, no interpolation across invalid or class boundaries','local_origin_x_z_m':[-3840,-1920],'local_spacing_m':10,'dimensions':[769,769],'local_valid_posts':int(valid.sum()),'local_valid_fraction':float(valid.mean()),'local_valid_measured_relative_overlap_fraction':float(valid[measured].mean()),'class_valid_counts':{str(k):int(np.count_nonzero(valid&(classif==k))) for k in [5,11]},'native_dates_shared_valid_pixels':int(both.sum()),'native_dates_conflicting_class_pixels':int(conflict.sum()),'native_dates_conflicting_class_fraction':float(conflict[both].mean()),'native_dates_conflict_not_blended':True,'chroma_alpha_encoding':'0 invalid, 255 strict valid; RGB normalized reflectance ratios; invalid zero. Not source luminance, not photograph.','class_encoding':'0 invalid, 128 SCL5 nonvegetated, 255 SCL11 snow/ice; this 2024 classification is not 2017 snow state.','files':{n:sha(a.output/n) for n in ['april1-local-chroma.png','april1-local-class.png','april1-local-data.npz','date-class-conflict.npz']},'actual_range_requested_bytes':ev['range_requested_bytes'],'no_runtime_shader':True}
 (a.output/'april1-reference-manifest.json').write_text(json.dumps(info,indent=2)+'\n');print(json.dumps(info,indent=2))
 if a.native_review:
  # Display calibrated reflectance with simple display gamma, not color-graded
  # orthophoto or macro chroma texture. Source top-down and Godot oblique are
  # the same geographic tile but intentionally different camera viewpoints.
  display=np.rint(np.clip(reflectance,0,1)**(1/2.2)*255).astype('u1');display[~valid]=[24,27,34];class_img=np.zeros(display.shape,'u1');class_img[~valid]=[24,27,34];class_img[valid&(classif==5)]=[151,108,77];class_img[valid&(classif==11)]=[225,240,249]
  font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';W,H=1440,1600;board=Image.new('RGB',(W,H),(12,17,23));d=ImageDraw.Draw(board);d.text((20,10),'EVEREST / REAL DATED SOURCE COLOR vs EXISTING GODOT MATERIAL',font=ImageFont.truetype(bold,27),fill=(240,246,250));d.text((20,48),'Sentinel-2 2024-04-01 • native 10 m calibrated RGB • 20 m source class mask • not 2017, not orthophoto',font=ImageFont.truetype(font,19),fill=(159,222,195));d.text((20,78),'Strict valid source only; dark pixels in source/class panels are explicitly invalid. No source color applied in existing Godot render.',font=ImageFont.truetype(font,17),fill=(255,190,126));d.text((20,109),'Matched geographic tile, different viewpoints: top-down dated source vs existing non-playable native oblique camera.',font=ImageFont.truetype(font,17),fill=(219,231,240));d.text((20,135),'A: source reflectance preview',font=ImageFont.truetype(bold,17),fill='white');d.text((500,135),'B: source SCL5 rock / SCL11 snow-ice',font=ImageFont.truetype(bold,17),fill='white');d.text((980,135),'C: existing Godot review material',font=ImageFont.truetype(bold,17),fill='white')
  for i,(name,kx,kz) in enumerate([('summit',4,1),('southwest_summit',3,2),('western_ridge',0,3)]):
   y=162+i*440;d.rectangle((0,y,W,y+26),fill=(28,36,43));d.text((14,y+3),name.replace('_',' ').upper()+f' / same 960m geographic tile; source valid {float(valid[kz*96:kz*96+97,kx*96:kx*96+97].mean())*100:.1f}%',font=ImageFont.truetype(bold,17),fill='white');sl=np.s_[kz*96:kz*96+97,kx*96:kx*96+97]
   for col,arr in enumerate([display[sl],class_img[sl]]):im=Image.fromarray(arr).resize((410,410),Image.Resampling.NEAREST);board.paste(im,(col*480+35,y+28))
   g=Image.open(a.native_review/f'uncertainty-close-material/{name}.png').convert('RGB');g.thumbnail((480,410));board.paste(g,(960,y+90));
  d.text((20,H-38),'Contains modified Copernicus Sentinel data [2024]. Source display uses simple gamma only; source macro texture stores normalized chroma + explicit validity, not reflectance luminance.',font=ImageFont.truetype(font,15),fill=(201,213,220));board.save(a.output/'EVEREST-April2024-source-vs-existing-native.jpg',quality=95,subsampling=0)
if __name__=='__main__':main()
