#!/usr/bin/env python3
"""Actual source aerial + classified vegetation support; experimental art heuristic, not landcover survey."""
import numpy as np, struct, pathlib, hashlib,json
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import map_coordinates,maximum_filter,gaussian_filter,uniform_filter,zoom
P=pathlib.Path('.'); sha=lambda p: hashlib.file_digest(open(p,'rb'),'sha256').hexdigest()
D=np.dtype({'names':['X','Y','Z','class'],'formats':['<i4','<i4','<i4','u1'],'offsets':[0,4,8,15],'itemsize':28});p=np.memmap('2784_1189.las',mode='r',dtype=D,offset=227,shape=(25830334,));m=(p['X']>=48000)&(p['X']<64000)&(p['Y']>=76000)&(p['Y']<92000);q=p[m];base=np.fromfile('generated/road_dtm_50cm.bin',dtype='<f4').reshape(321,321);v=q[((q['class']&31)==3)&((q['class']&128)==0)]; x=v['X']*.01-480;z=920-v['Y']*.01; y=v['Z']*.01-1000; h=y-map_coordinates(base,[z*2,x*2],order=1,mode='nearest'); np.savez_compressed('vegetation_class3_original_cm.npz',x=v['X'],y=v['Y'],z=v['Z'])
coords=(np.clip((z*2).astype(int),0,319)*320+np.clip((x*2).astype(int),0,319)); cell=lambda sel: np.bincount(coords[sel],minlength=102400).reshape(320,320); tall=cell(h>=2);low=cell((h>=.08)&(h<.8)); mid=cell((h>=.8)&(h<2));g=q[((q['class']&31)==2)&((q['class']&128)==0)]; gx=g['X']*.01-480;gz=920-g['Y']*.01; gi=np.clip((gz*2).astype(int),0,319)*320+np.clip((gx*2).astype(int),0,319); ground=np.bincount(gi,minlength=102400).reshape(320,320)
photo=np.array(Image.open('actual-road-photo-10cm.png')).reshape(320,5,320,5,3).mean(axis=(1,3)); old=np.array(Image.open('generated/road_landcover_10cm.png')); old50=old.reshape(320,5,320,5,3).mean(axis=(1,3));rg=old50.argmax(axis=2); R,G,B=photo.transpose(2,0,1); excess=2*G-R-B; bright=photo.mean(2); canopy=(maximum_filter(tall,size=3)>0); low_near=maximum_filter(low,size=3)>0; ground_near=uniform_filter(ground.astype(float),size=3)*9>=3
# Thresholds explicitly calibrated from actual prior-role pixel median and actual visible green opening RGB.
# This is an evidence-weighted ground art heuristic; airborne points below ~2m can be misclassified.
# Do not interpret absence of upper returns or shadowed aerial pixels as definite ground-cover truth.
sat_photo=np.clip((excess-20)/35,0,1)*np.clip((bright-45)/40,0,1)
open_vis=(~canopy)&ground_near
source_visible_grass=np.where(open_vis,sat_photo,0)
# Observed low vegetation returns may be under tree crowns. They yield a small, evidence-bounded
# grass/low-cover blend but cannot prove species, nor the appearance of unseen ground.
source_low=np.where(low_near&ground_near,np.where(canopy,.25,.5),0)
weight=np.maximum(source_visible_grass,source_low)
# Only 0.25m local smoothing / bilinear sampling at photo pixels for anti-aliasing; no random color/noise.
weight=gaussian_filter(weight,.5); hi=zoom(weight,5,order=1); assert hi.shape==(1600,1600)
# Preserve exact original R-byte at every 10cm pixel: authored physical road has no mask change.
new=old.copy(); remainder=old[:,:,1].astype(np.int32)+old[:,:,2].astype(np.int32); new[:,:,1]=np.rint(remainder*hi).astype(np.uint8);new[:,:,2]=(remainder-new[:,:,1].astype(np.int32)).astype(np.uint8)
# Preserve both original road dominance and all road-region RGB, not just red bytes.
was_road=old.argmax(axis=2)==0; new[was_road]=old[was_road]
extra_road=(~was_road)&(new.argmax(axis=2)==0); new[extra_road]=old[extra_road]
assert np.array_equal(new[:,:,0],old[:,:,0]) and np.array_equal(new.argmax(axis=2)==0,was_road) and np.array_equal(new.sum(axis=2),old.sum(axis=2)); Image.fromarray(new).save('experimental_measured_cover_role_10cm.png')
# Renderable source role guidance, not ground truth or collision data.
def measure_rgb(mask):
 return [float(x) for x in np.median(photo[mask],axis=0)]
res={'attribution':'© swisstopo; swissSURFACE3D 2020, SWISSIMAGE 2022, swissALTI3D 2023','region_world':[3520,800,3680,960],'aerial_source_sha256':sha(P/'swissimage-dop10_2022_2784-1189_0.1_2056.tif'),'aerial_crop_sha256':sha(P/'actual-road-photo-10cm.png'),'source_class3_subset_sha256':sha(P/'vegetation_class3_original_cm.npz'),'same_source_class2_subset_sha256':sha(P/'ground_class2_original_cm.npz'),'source_dtm_sha256':sha(P/'generated/road_dtm_50cm.bin'),'old_role_mask_sha256':sha(P/'generated/road_landcover_10cm.png'),'experimental_mask_sha256':sha(P/'experimental_measured_cover_role_10cm.png'),'class3_points':len(v),'class3_above2m_points':int((h>=2).sum()),'class3_08_to_80cm_points':int(((h>=.08)&(h<.8)).sum()),'canopy_presence_3x3_cell_fraction':float(canopy.mean()),'ground_support_3x3_cell_fraction':float(ground_near.mean()),'source_visible_green_fraction':float((source_visible_grass>.25).mean()),'source_low_returns_fraction':float((source_low>0).mean()),'original_role_dominant_area_m2':{r:float((old.argmax(axis=2)==i).sum()*.01) for i,r in enumerate(['road','grass','woodland'])},'experimental_role_dominant_area_m2':{r:float((new.argmax(axis=2)==i).sum()*.01) for i,r in enumerate(['road','grass','woodland'])},'original_green_channel_area_weighted_m2':float(old[:,:,1].sum()/255*.01),'experimental_green_channel_area_weighted_m2':float(new[:,:,1].sum()/255*.01),'exact_same_red_bytes':bool(np.array_equal(new[:,:,0],old[:,:,0])),'exact_same_road_dominant_pixels':bool(np.array_equal(new.argmax(axis=2)==0,old.argmax(axis=2)==0)),'exact_same_per_pixel_total':bool(np.array_equal(new.sum(axis=2),old.sum(axis=2))),'old_role_source_rgb_median':{r:measure_rgb(rg==i) for i,r in enumerate(['road','grass','woodland'])},'visible_green_confident_source_rgb_median':measure_rgb(source_visible_grass>.25),'method':'0.5m class3 heights relative exact source DTM; upper measured vegetation >=2m in 1.5m footprint, low measured .08–.8m; ground support 3 returns in 1.5m neighborhood. Actual RGB excess green 2G-R-B and brightness calibrated to measured role data; only visible open ground used. Low measured vegetation contributes modest mask weight under canopy, actual leaves/species/ground appearance not claimed. Source role road channel byte-identical, original road dominance and all road-dominant RGB identical; only green/blue art blend outside actual road. 0.25m local smooth, no noise or arbitrary continuous shoulder. Not surveyed vegetation cover; dates differ, low class3 uncertain. No game/default changes.'}
P.joinpath('source-cover-audit.json').write_text(json.dumps(res,indent=2)); print(json.dumps(res,indent=2))
board=Image.new('RGB',(1400,1050),(19,23,26)); draw=ImageDraw.Draw(board); F=lambda n:ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',n)
draw.text((14,10),'Swiss actual source corridor: why the verge currently looks uniform',font=F(25),fill='white'); draw.text((14,43),'Same full 160×160m region: actual 2022 photo; official 2020 classified vegetation; art heuristic only',font=F(17),fill=(191,198,200))
ims=[Image.open('actual-road-photo-10cm.png'),Image.fromarray(np.uint8(np.stack([np.zeros_like(tall),canopy*210,np.clip(low*36,0,255)],axis=2))),Image.fromarray(old),Image.fromarray(new)]
labels=['Actual ungraded aerial','Measured 0.5m canopy/low returns (green / blue)','Current road-buffer role map (road red / grass green)','Evidence-weighted role experiment / exact road classification']
for i,img in enumerate(ims):
 x=12+(i%2)*692;y=70+(i//2)*478;draw.text((x,y),labels[i],font=F(16),fill='white');board.paste(img.resize((450,450),Image.Resampling.NEAREST),(x+105,y+22))
board.save('source-cover-audit.jpg',quality=96,subsampling=0)
