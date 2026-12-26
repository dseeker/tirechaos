#!/usr/bin/env python3
import argparse,hashlib,json,pathlib,math
import numpy as np
from PIL import Image,ImageFilter
P=argparse.ArgumentParser();P.add_argument('--old-raw',type=pathlib.Path,required=True);a=P.parse_args();R=pathlib.Path(__file__).parent;OUT=R/'assets';RAW=R/'raw';meta=OUT/'schlern_playable_ortho_125cm.json';m=json.loads(meta.read_text());S=1024;G=4;PIX=1.25;L=4096
# Keep full RGB images compressed in memory, work in 1024-row blocks.
source=Image.new('RGB',(L,L)); lum=Image.new('L',(L,L));tile_stats=[]
def luma(im):
 rgb=np.asarray(im,dtype=np.float32);return rgb[...,0]*.2126+rgb[...,1]*.7152+rgb[...,2]*.0722
for t in m['source_tiles']:
 im=Image.open(RAW/t['file']).convert('RGB');r,c=t['row'],t['col'];x,y=c*S,r*S;v=luma(im)
 source.paste(im,(x,y));lum.paste(Image.fromarray(np.uint8(np.rint(v))),(x,y));tile_stats.append({'row':r,'col':c,'mean_luma':float(v.mean()),'stdev_luma':float(v.std()),'near_black_fraction':float(np.mean(v<2)),'near_white_fraction':float(np.mean(v>253))})
 assert v.std()>8 and np.mean(v<2)<.1 and np.mean(v>253)<.1
# Full-atlas blur means no tile-local blur seams; bounded 4.8m high-pass preserves original detail only.
low=lum.filter(ImageFilter.GaussianBlur(radius=4.8/PIX));detail=Image.new('L',(L,L));runtime=Image.open(OUT/m['runtime_rgb']['file']).convert('RGB')
old=Image.new('RGB',(2048,2048));old_hashes={}
for r in range(2):
 for c in range(2):
  p=a.old_raw/f'schlern-ortho-RGB-{c}-{r}.jpg';b=p.read_bytes();old_hashes[p.name]=hashlib.sha256(b).hexdigest();im=Image.open(p).convert('RGB');assert im.size==(1024,1024);old.paste(im,(c*1024,r*1024))
# Same actual official source year, same georeferenced upper-left raster outer edges; 2048² old output on larger bbox.
b_old=(693326.25,5149943.75,701728.75,5158346.25);old_res=(b_old[2]-b_old[0])/2048;b=m['bbox_epsg25832_outer'];amp=PIX/old_res;ox=(b[0]-b_old[0])/old_res;oy=(b_old[3]-b[3])/old_res
old_match=old.transform((L,L),Image.Transform.AFFINE,(amp,0,ox,0,amp,oy),resample=Image.Resampling.BICUBIC)
old_lum=Image.new('L',(L,L))
for y in range(0,L,S):old_lum.paste(Image.fromarray(np.uint8(np.rint(luma(old_match.crop((0,y,L,y+S)))))),(0,y))
old_low=old_lum.filter(ImageFilter.GaussianBlur(radius=4.8/PIX));stats=[];sum_sse=0;sum_abs=0;count=0
for y in range(0,L,S):
 for x in range(0,L,S):
  box=(x,y,x+S,y+S);a0=luma(source.crop(box));b0=np.asarray(low.crop(box),np.float32);old0=luma(old_match.crop(box));old1=np.asarray(old_low.crop(box),np.float32);dr=a0-b0;dor=old0-old1
  d=np.uint8(np.rint(128+np.clip(dr*.8,-42,42)));detail.paste(Image.fromarray(d),(x,y))
  orig=np.asarray(source.crop(box),np.float32);enc=np.asarray(runtime.crop(box),np.float32);err=orig-enc;sum_sse+=float(np.sum(err*err,dtype=np.float64));sum_abs+=float(np.sum(np.abs(err),dtype=np.float64));count+=err.size
  stats.append({'row':y//S,'col':x//S,'source_highpass_rms':float(np.sqrt(np.mean(dr*dr))),'old_4m_upsample_highpass_rms':float(np.sqrt(np.mean(dor*dor))),'source_adjacent_luma_gradient_mean':float((np.mean(np.abs(np.diff(a0,axis=0)))+np.mean(np.abs(np.diff(a0,axis=1))))/2),'old_4m_upsample_adjacent_luma_gradient_mean':float((np.mean(np.abs(np.diff(old0,axis=0)))+np.mean(np.abs(np.diff(old0,axis=1))))/2),'detail_mean':float(d.mean()),'detail_min':int(d.min()),'detail_max':int(d.max())})
p=OUT/'schlern_playable_ortho_125cm_detail_luma.png';detail.save(p,optimize=True);m['detail_luma']={'file':p.name,'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'description':'Linear scalar neutral128/255; no source_color; bounded contrast derived from actual decoded source luma minus 4.8m/3.84px Gaussian low pass, multiplied by .8 and clipped ±42, then add128. Not albedo, shadows remain at some scales; no height inference. Full-image blur across all source tile seams.'};m['source_numerical_coverage']={'all_16_tiles_nonblank':True,'tile_stats':tile_stats};m['runtime_rgb']['reencoding_mae_8bit']=sum_abs/count;m['runtime_rgb']['reencoding_psnr_db']=10*math.log10(255**2/(sum_sse/count));m['comparison_raw_prior_rgb']={'prior_source_bbox':b_old,'prior_source_pixels':[2048,2048],'prior_rendered_wms_resolution':old_res,'prior_raw_tile_sha256':old_hashes,'method':'Same 2023 official RGB sources, georeference-match prior actual coarse mosaic via bicubic onto 4096 target grid, compare source luminance highpass at same physical 4.8m scale and adjacent pixel gradients across each of the 16 1.28km tiles; gradient/contrast metric is descriptive not physical texture precision or visual quality. Prior shipped macro is modified classification and intentionally suppressed contrast, not direct RGB.','source_pixel_count':4096**2,'equivalent_prior_pixel_count_on_same_area':int((5120/old_res)**2),'sampling_linear_resolution_ratio':old_res/PIX,'new_vs_old_highpass_rms_mean':float(np.mean([x['source_highpass_rms'] for x in stats]))/float(np.mean([x['old_4m_upsample_highpass_rms'] for x in stats])),'new_vs_old_adjacent_luma_grad_mean_ratio':float(np.mean([x['source_adjacent_luma_gradient_mean'] for x in stats]))/float(np.mean([x['old_4m_upsample_adjacent_luma_gradient_mean'] for x in stats])),'per_tile_stats':stats};meta.write_text(json.dumps(m,indent=2)+'\n')
# Compact actual matched 3-source crops (not gameplay render), with same geographic bounds and visible 4.103m vs 1.25m sampling.
from PIL import ImageDraw
board=Image.new('RGB',(1200,3*420+45),'#10151d');draw=ImageDraw.Draw(board);draw.text((15,12),'Official 2023 Schlern aerial imagery — same georeferenced areas, not game renders',fill='white');regions=[('Petz summit',-12,0),('Santner escarpment',-332,-1475),('East valley & forest',1450,650)]
for i,(name,wx,wz) in enumerate(regions):
 cx=(wx+2560)/PIX;cy=(wz+2560)/PIX;half=192;box=(round(cx)-half,round(cy)-half,round(cx)+half,round(cy)+half);y=45+i*420
 draw.text((10,y),name+' — same 480m square',fill='white');
 for j,(im,label) in enumerate([(old_match,'Previous official WMS 4.103m'),(source,'New official WMS 1.25m'),(detail.convert('RGB'),'Bounded contrast field')]):
  x=10+j*397;draw.text((x,y+18),label,fill='white');board.paste(im.crop(box),(x,y+36))
board.save(R/'schlern_whole_ortho_matched_source.jpg',quality=92,subsampling=0)
print(json.dumps({k:m[k] for k in ('runtime_rgb','detail_luma')},indent=2)); print(json.dumps({k:v for k,v in m['comparison_raw_prior_rgb'].items() if k not in ('per_tile_stats','prior_raw_tile_sha256')},indent=2))
