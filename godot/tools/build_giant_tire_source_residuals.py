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
 ('monster_truck','monster.jpg','TaurusEmerald','CC BY-SA 4.0','https://creativecommons.org/licenses/by-sa/4.0/','https://commons.wikimedia.org/wiki/File:BKT_Monster_Truck_Tire.jpg','https://upload.wikimedia.org/wikipedia/commons/2/25/BKT_Monster_Truck_Tire.jpg','9d66dd905d6556eed28b15bf563ce8d47eac6951876fc77dfacccebba16e4940',(1200,345,1365,420),(710,1040,850,1160)),
 ('mining_truck','haul.jpg','MINING.com','CC BY 2.0','https://creativecommons.org/licenses/by/2.0/','https://commons.wikimedia.org/wiki/File:Caterpillar_Tinaja_Hills_Demonstration_%26_Learning_Center_(21998671164).jpg','https://upload.wikimedia.org/wikipedia/commons/8/83/Caterpillar_Tinaja_Hills_Demonstration_%26_Learning_Center_%2821998671164%29.jpg','facd6fd38e76807a1c62349930c870255f2a865400860e7e8c112acb3c2db9e7',(2345,495,2400,535),None),
 ('ultra_mining_truck','ultra.jpg','Michael Movchin','CC BY-SA 3.0','https://creativecommons.org/licenses/by-sa/3.0/','https://commons.wikimedia.org/wiki/File:BAUMA13_1156.JPG','https://upload.wikimedia.org/wikipedia/commons/6/66/BAUMA13_1156.JPG','65debbe058a16fbd3886739d111e62e4678952c2931b8b1b13f3135d3630b849',(1290,2370,1370,2460),None)]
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
