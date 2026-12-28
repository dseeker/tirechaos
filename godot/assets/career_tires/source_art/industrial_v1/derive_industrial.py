#!/usr/bin/env python3
"""Real observed source RGB crops to separate, attributable periodic luminance residuals.
No roughness, normal, depth, absolute albedo, or calibrated metric inferred."""
from PIL import Image,ImageOps
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
import hashlib,json,argparse
p=argparse.ArgumentParser();p.add_argument('--dir',type=Path,required=True); a=p.parse_args();d=a.dir
srcs=[
 ('forklift','forklift-rolling.jpg','Airman 1st Class Erica Fowler, 375th Air Mobility Wing','US Government public domain','https://www.dvidshub.net/about/copyright','https://www.dvidshub.net/image/1748418/375th-logistics-readiness-squadron','https://d1ldvf68ux039x.cloudfront.net/thumbs/photos/1502/1748418/2000w_q95.jpg','28649ffeab07aa1ae25c4c598f39374d50a5a6e3765e72669d8578e7bb9e2336',(525,2100,845,2400),(250,1870,400,2200)),
 ('skid_steer','skidsteer-cc0.jpg','Raysonho @ Open Grid Scheduler / Grid Engine','CC0 1.0','https://creativecommons.org/publicdomain/zero/1.0/','https://commons.wikimedia.org/wiki/File:BobcatS770SkidSteerLoader.jpg','https://upload.wikimedia.org/wikipedia/commons/8/86/BobcatS770SkidSteerLoader.jpg','3cc30d6999085f4e6c4ec3e0736ecb581c081c13e7c54be1e150ec9ec47bed0f',(1160,2200,1230,2240),(1700,2200,1750,2260))]
def sha(b):return hashlib.sha256(b).hexdigest()
def residual(c):
 rgb=np.asarray(c)/255.; lin=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4); g=lin@np.array([.2126,.7152,.0722]); z=np.log(np.maximum(g,1e-4))
 v=gaussian_filter(z,1.,mode='reflect')-gaussian_filter(z,7.,mode='reflect');v-=np.median(v); scale=max(.04,np.percentile(np.abs(v),95));v=np.clip(v/scale,-1.,1.)
 a8=np.uint8(np.round((v*.5+.5)*255));a8=np.concatenate([a8,a8[:,::-1]],axis=1);a8=np.concatenate([a8,a8[::-1]],axis=0);return np.asarray(Image.fromarray(a8,'L').resize((256,256),Image.Resampling.LANCZOS))
proof=[]
for id,file,author,license,license_url,page,download,expected,crown,side in srcs:
 raw=(d/file).read_bytes(); assert sha(raw)==expected; im=ImageOps.exif_transpose(Image.open(d/file)).convert('RGB'); rec={'id':id,'source_file':file,'author':author,'license':license,'license_url':license_url,'source_page':page,'download_url':download,'original_sha256':expected,'exif_oriented_size':im.size,'changes':'EXIF orientation, cropped verified unbranded rubber, linear luminance log/high-pass with bounded contrast, mirrored periodic tile, resized to 256x256. R crown and G sidewall (neutral if absent). Independent image under original license; no game-code relicensing, no inference of PBR or physical size.'}
 values=[]
 for chan,box in [('crown',crown),('sidewall',side)]:
  if box:
   c=im.crop(box); path=d/(id+'-'+chan+'-source-crop.png'); c.save(path)
   rec[chan]={'crop_exif_xyxy':box,'crop_rgb_sha256':sha(c.tobytes()),'crop_png_sha256':sha(path.read_bytes()),'path':path.name};values.append(residual(c))
  else:values.append(np.full((256,256),128,np.uint8))
 tex=Image.fromarray(np.stack([*values,np.full((256,256),128,np.uint8)],-1),'RGB');path=d/(id+'-residual.png');tex.save(path,compress_level=8)
 rec['output_file']=path.name;rec['output_sha256']=sha(path.read_bytes());proof.append(rec)
(d/'industrial-source-provenance.json').write_text(json.dumps({'sources':proof},indent=2)+'\n')
