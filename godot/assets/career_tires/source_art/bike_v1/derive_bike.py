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
 ('child_bike','child-bike.jpg','Rifkymoch','CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0/','https://commons.wikimedia.org/wiki/File:Ban_sepeda_anak.jpg','https://upload.wikimedia.org/wikipedia/commons/0/05/Ban_sepeda_anak.jpg','35279c21e6ca71a6d4f35f1f82a467b56ce45b25a649fa3cae25db8648eda267',(1720,1000,2090,1510),(1500,1300,1570,1540)),
 ('adult_bike','adult-bike.jpg','Vogler','CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0/','https://commons.wikimedia.org/wiki/File:Schwalbe_Marathon_47-559.jpg','https://upload.wikimedia.org/wikipedia/commons/d/dd/Schwalbe_Marathon_47-559.jpg','01d1a21bbf2e4a6b9b10401f1df94e55e51877018005ddc23fde615498bd1307',(1900,260,2060,315),(1480,205,1740,300))]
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
(d/'source-provenance.json').write_text(json.dumps({'sources':proof},indent=2)+'\n')
