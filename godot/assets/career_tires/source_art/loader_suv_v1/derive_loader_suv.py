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
 ('suv','../suv.jpg','Ceat-Limited','CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0/','https://commons.wikimedia.org/wiki/File:CEAT_CrossDrive_AT_Tyres.jpg','https://upload.wikimedia.org/wikipedia/commons/1/11/CEAT_CrossDrive_AT_Tyres.jpg','2ec7b41a31ce58034ec7a36f26b239d87c3e71b2ce44e907f5da55ad85d4a056',None,(4510,3100,4570,3210)),
 ('quarry_loader','quarry.jpg','Matthew T Rader, MatthewTRader.com','CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0/','https://commons.wikimedia.org/wiki/File:Caterpillar_950k_Wheel_Loader.jpg','https://upload.wikimedia.org/wikipedia/commons/1/18/Caterpillar_950k_Wheel_Loader.jpg','3401cff131215c96336650286ebea6f0d92ef1a46f3e044ad779ed952ac01f88',(4410,2570,4460,2695),(3810,2395,3950,2450))]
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
(d/'loader-suv-source-provenance.json').write_text(json.dumps({'sources':proof},indent=2)+'\n')
