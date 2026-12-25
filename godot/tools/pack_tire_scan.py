"""Offline scan material bake. Runtime contains only the generated atlases.
Input: ./reproject_tire_scan.py /path/to/old_tyre. Output assets/tires.
Requires NumPy, SciPy, Pillow. Original Poly Haven art remains CC0.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage
source=Path(sys.argv[1])
dest=Path(sys.argv[2])
dest.mkdir(exist_ok=True,parents=True)
W,H=2048,512

def arr(kind,name):
    return np.array(Image.open(source/f'{kind}-{name}.png').convert('RGB')).astype(np.float32)/255
# Additional embossed fictional make/model markings. Existing source scan
# markings remain in diffuse/normal. Add normal relief, no white logo.
data={}
font=ImageFont.truetype(str(Path(__file__).resolve().parents[1]/'assets/fonts/BebasNeue-Regular.ttf'),72)
for kind in ['crown','front','back']:
    diff,normal,arm=[arr(kind,n) for n in ['diff','nor_gl','arm']]
    if kind!='crown':
        label=Image.new('L',(W,H))
        for x,text in [(490,'TIRE CHAOS'),(1514,'RADIAL  /  TUBELESS')]:
            ink=Image.new('L',(700,116))
            draw=ImageDraw.Draw(ink)
            box=draw.textbbox((0,0),text,font=font)
            draw.text(((ink.width-(box[2]-box[0]))//2-box[0],(ink.height-(box[3]-box[1]))//2-box[1]),text,font=font,fill=255)
            ink=ink.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            if kind=='front': ink=ink.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            label.paste(ink,(x-350,203),ink)
        mask=ndimage.gaussian_filter(np.array(label)/255,1.15,mode=('nearest','wrap'))
        height=mask*0.00038
        dv,du=np.gradient(height)
        slope_u=-du/(2*np.pi*.23/W)
        slope_b=dv/(.147/H)*(1 if kind=='front' else -1)
        n=normal*2.-1
        n[...,0]+=slope_u;n[...,1]+=slope_b
        n/=np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-8)
        normal=n*.5+.5
        diff=np.clip(diff*(1+mask[...,None]*.08)+mask[...,None]*.004,0,1)
        arm[...,1]=np.clip(arm[...,1]-.05*mask,0,1)
    data[kind]={'diff':diff,'nor_gl':normal,'arm':arm}
# Microtexture patch from a photographed sidewall without tread channels
# or embossed markings. Mirror repeat the patch to avoid hard seams.
for name in ['diff','nor_gl','arm']:
    im=data['front'][name][239:335,1040:1200]
    if name=='nor_gl':
        x=im[:,::-1].copy();x[:,:,0]=1-x[:,:,0]
        top=np.concatenate([im,x],axis=1)
        b=top[::-1].copy();b[:,:,1]=1-b[:,:,1]
    else:
        top=np.concatenate([im,im[:,::-1]],axis=1);b=top[::-1]
    tile=np.concatenate([top,b],axis=0)
    tile=Image.fromarray(np.uint8(np.clip(tile*255+.5,0,255))).resize((W,H),Image.Resampling.BICUBIC)
    data.setdefault('micro',{})[name]=np.asarray(tile).astype(np.float32)/255
# 4 x 512 tiles, each has 12 texels of duplicated edge gutter to preserve
# mipmaps near the boundaries. U wraps around the circumference.
for name,out,ext in [('diff','tire_scan_color','jpg'),('nor_gl','tire_scan_normal','png'),('arm','tire_scan_arm','jpg')]:
    atlas=Image.new('RGB',(W,4*H))
    for k,kind in enumerate(['crown','front','back','micro']):
        im=Image.fromarray(np.uint8(np.clip(data[kind][name]*255+.5,0,255))).resize((W,H-24),Image.Resampling.LANCZOS)
        atlas.paste(im,(0,k*H+12))
        atlas.paste(im.crop((0,0,W,1)).resize((W,12)),(0,k*H))
        atlas.paste(im.crop((0,H-25,W,H-24)).resize((W,12)),(0,(k+1)*H-12))
    kw={'quality':94,'subsampling':0} if ext=='jpg' else {'compress_level':7}
    atlas.save(dest/f'{out}.{ext}',**kw)
# Integrate photographed crown tangent normals into a bounded tread relief
# map. Low frequencies removed, axial edge tapered, dimensions in metres.
n=arr('crown','nor_gl')*2-1
gx=-n[:,:,0]/np.clip(n[:,:,2],.2,1)*2*np.pi*.3/W
gy=-n[:,:,1]/np.clip(n[:,:,2],.2,1)*.165/H
edge=np.clip(np.minimum(np.arange(H)+.5,H-(np.arange(H)+.5))/22,0,1)[:,None]
gx*=edge;gy*=edge
kx=2*np.pi*np.fft.fftfreq(W)[None,:];ky=2*np.pi*np.fft.fftfreq(H)[:,None];den=kx*kx+ky*ky;den[0,0]=1
height=np.fft.ifft2((-1j*kx*np.fft.fft2(gx)-1j*ky*np.fft.fft2(gy))/den).real
height-=ndimage.gaussian_filter(height,(18,24),mode=('nearest','wrap'))
lo,hi=np.percentile(height[25:-25],[6,80])
relief=np.clip((height-lo)/(hi-lo),0,1)
Image.fromarray(np.uint8(relief*255)).save(dest/'tire_tread_height.png',compress_level=7)
