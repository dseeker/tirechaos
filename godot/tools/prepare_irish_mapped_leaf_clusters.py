"""Bake native hedge cluster foliage cards from CC0 Poly Haven shrub_03 photo atlas.
Source photo leaf silhouettes retained. No inferred surveyed species/height.
RGBA8 complete mip chain with alpha test coverage (threshold .42).
"""
import argparse, hashlib, json, math, random, zlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageEnhance
def sha(data):return hashlib.sha256(data).hexdigest()
def dilate_rgb(im):
 a=np.array(im);mask=a[:,:,3]>0
 rgb=a[:,:,:3].copy();known=mask.copy()
 # Transparent texels receive adjacent real leaf color, never black halo.
 for _ in range(24):
  before=known.copy()
  for dy,dx in [(-1,0),(1,0),(0,-1),(0,1)]:
   k=np.roll(before,(dy,dx),(0,1))
   if dy==-1:k[-1,:]=False
   if dy==1:k[0,:]=False
   if dx==-1:k[:,-1]=False
   if dx==1:k[:,0]=False
   fill=k&~known
   shifted=np.roll(rgb,(dy,dx),(0,1));rgb[fill]=shifted[fill];known|=fill
  if known.all():break
 a[:,:,:3]=rgb
 return Image.fromarray(a,'RGBA')
def crop(src,box):
 w,h=src.size;x0,y0,x1,y1=box
 im=src.crop((round(x0*w),round(y0*h),round(x1*w),round(y1*h)))
 bbox=im.getchannel('A').getbbox()
 return im.crop(bbox) if bbox else im
def make_cluster(leaves,variant):
 r=random.Random(425181+variant*1771)
 out=Image.new('RGBA',(512,512))
 lobes=[(170,262,92,155),(270,196,105,145),(340,295,91,124),(230,370,125,94)]
 # Low-light leaves deep within the volume; use the actual photographed
 # outlines with small per-leaf illumination, not opaque core shapes.
 for pass_id,n in [(0,220),(1,165),(2,75)]:
  for i in range(n):
   cx,cy,sx,sy=r.choice(lobes)
   angle=r.random()*2*math.pi;radius=math.sqrt(r.random())*.9
   x=cx+math.cos(angle)*radius*sx+r.uniform(-17,17)
   y=cy+math.sin(angle)*radius*sy+r.uniform(-14,14)
   if not (28<x<484 and 28<y<484):continue
   leaf=r.choice(leaves).copy()
   scale=r.uniform(22,57)*(1.12 if pass_id==0 else .92)
   leaf.thumbnail((round(scale),round(scale)),Image.Resampling.LANCZOS)
   # Existing photo greens retained, natural shade/depth variation.
   alpha=leaf.getchannel('A')
   b=r.uniform(.48,.78) if pass_id==0 else (r.uniform(.68,.92) if pass_id==1 else r.uniform(.86,1.05))
   rgb=ImageEnhance.Brightness(leaf.convert('RGB')).enhance(b)
   # Mild cool-green vegetation grade retains original photographed leaf
   # vein structure and luminance; source variants provide true leaf colors.
   rgb=Image.fromarray(np.clip(np.array(rgb).astype(float)*np.array([.88,1.08,.96]),0,255).astype(np.uint8),'RGB')
   leaf=rgb.convert('RGBA');leaf.putalpha(alpha)
   leaf=leaf.rotate(r.uniform(-180,180),Image.Resampling.BICUBIC,expand=True)
   out.alpha_composite(leaf,(round(x-leaf.width/2),round(y-leaf.height/2)))
 return dilate_rgb(out)
def coverage_mip(base,newsize,base_coverage):
 im=base.resize((newsize,newsize),Image.Resampling.LANCZOS)
 arr=np.array(im);alpha=arr[:,:,3].astype(float);threshold=.42*255
 # Preserve level-zero opaque alpha-test footprint where representable.
 lo,hi=.01,4.0
 for _ in range(16):
  mid=(lo+hi)/2
  if np.mean(np.clip(alpha*mid,0,255)>=threshold)<base_coverage:lo=mid
  else:hi=mid
 scale=(lo+hi)/2
 arr[:,:,3]=np.clip(np.round(alpha*scale),0,255).astype(np.uint8)
 return Image.fromarray(arr,'RGBA')
def main():
 p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('dataset',type=Path);p.add_argument('--preview',type=Path);a=p.parse_args()
 src=Image.open(a.source).convert('RGBA')
 leaves=[crop(src,box) for box in [(0.025,.018,.29,.315),(.29,.089,.535,.361),(.01,.31,.327,.651),(.412,.365,.631,.59),(.462,.592,.805,.939),(.01,.652,.252,.94),(.276,.615,.417,.801)]]
 atlas=Image.new('RGBA',(1024,1024))
 for i in range(4):atlas.alpha_composite(make_cluster(leaves,i),((i%2)*512,(i//2)*512))
 # Preserve RGB padding generated inside each cluster tile. Alpha compositing
 # onto an empty canvas drops RGB outside alpha; explicitly dilate again.
 atlas=dilate_rgb(atlas)
 if a.preview:atlas.save(a.preview)
 cov=float(np.mean(np.asarray(atlas)[:,:,3]>=.42*255))
 levels=[atlas];size=512
 while size>=1:
  levels.append(coverage_mip(atlas,size,cov));size//=2
 raw=b''.join(im.tobytes() for im in levels);packed=zlib.compress(raw,9)
 (a.dataset/'hedge_clusters.bin').write_bytes(packed)
 mpath=a.dataset/'manifest.json';m=json.loads(mpath.read_text())
 m['files']['hedge_clusters.bin']={'raw_size':len(raw),'sha256':sha(packed),'raw_sha256':sha(raw)}
 m['hedge_clusters']={'dimensions':[1024,1024],'format':'RGBA8 complete mip chain','tiles':4,'threshold':.42,'source_sha256':sha(a.source.read_bytes()),'source':'Poly Haven shrub_03 photographed leaf atlas, CC0; derived clustered foliage card asset, not a reference photo','alpha_coverage':[round(float(np.mean(np.asarray(im)[:,:,3]>=.42*255)),5) for im in levels]}
 mpath.write_text(json.dumps(m,separators=(',',':'))+'\n')
 print('atlas coverage',m['hedge_clusters']['alpha_coverage'],'compressed bytes',len(packed))
if __name__=='__main__':main()
