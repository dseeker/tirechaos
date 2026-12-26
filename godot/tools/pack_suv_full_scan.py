"""Pack the official Poly Haven Old Tyre 4K full-circumference reprojection.
Input: native unchanged source projected crown/front/back from reproject_tire_scan.py
with 4K URL manifest, W=4096 H=1024. No synthesized wear or repeat noise.
The front marking belt is replaced only by the genuine unmarked opposite wall.
"""
from pathlib import Path
import json,sys,hashlib
import numpy as np
from PIL import Image
from scipy import ndimage
source=Path(sys.argv[1]); dest=Path(sys.argv[2]); dest.mkdir(parents=True,exist_ok=True)
W,H=4096,1024;GUTTER=16
# Front embossed manufacturing/size text lies wholly in the radial belt
# 0.32..0.68, verified in BOTH source diffuse and tangent-normal projections.
# Replace the entire belt, not just visible text glyphs, from the opposite
# actual unmarked sidewall. Feather only in unmarked margins.
v=(np.arange(H)+.5)/H
blend=np.clip((v-.295)/.025,0,1)*np.clip((.705-v)/.025,0,1)
blend=(blend*blend*(3-2*blend)).astype(np.float32)[:,None,None]
def arr(kind,name):
    return np.asarray(Image.open(source/f'{kind}-{name}.png').convert('RGB')).astype(np.float32)/255
def u8(a):return np.uint8(np.clip(a*255+.5,0,255))
def pack(name,out,ext):
    crown=arr('crown',name);front=arr('front',name);back=arr('back',name)
    donor=back.copy()
    # Canonical T is the same azimuth, but B=cross(N,T) reverses radial
    # orientation between opposite walls. Flip source normal G only.
    if name=='nor_gl':donor[:,:,1]=1-donor[:,:,1]
    front=front*(1-blend)+donor*blend
    if name=='nor_gl':
        n=front*2-1;n/=np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-8);front=n*.5+.5
    atlas=Image.new('RGB',(W,3*H))
    for k,data in enumerate([crown,front,back]):
        im=Image.fromarray(u8(data)).resize((W,H-2*GUTTER),Image.Resampling.LANCZOS)
        atlas.paste(im,(0,k*H+GUTTER))
        atlas.paste(im.crop((0,0,W,1)).resize((W,GUTTER)),(0,k*H))
        atlas.paste(im.crop((0,H-2*GUTTER-1,W,H-2*GUTTER)).resize((W,GUTTER)),(0,(k+1)*H-GUTTER))
    # Retain geometry-derived normal data losslessly. JPEG color/ORM
    # is high-quality with no chroma subsampling, not the original raw file.
    atlas.save(dest/f'{out}.{ext}',**({'quality':94,'subsampling':0} if ext=='jpg' else {'compress_level':7}))
pack('diff','suv_scan_color','jpg')
pack('nor_gl','suv_scan_normal','png')
pack('arm','suv_scan_arm','jpg')
# Genuine source tangent-normal field -> bounded VISUAL tread height.
# This is integrated texture relief, not a measured physical groove depth.
# As in the original repository's 2K source bake, remove low-frequency
# scanned shell shape; the target SUV's authentic dimensions stay independent.
n=arr('crown','nor_gl')*2-1
gx=-n[:,:,0]/np.clip(n[:,:,2],.2,1)*2*np.pi*.3/W
gy=-n[:,:,1]/np.clip(n[:,:,2],.2,1)*.165/H
edge=np.clip(np.minimum(np.arange(H)+.5,H-(np.arange(H)+.5))/44,0,1)[:,None]
gx*=edge;gy*=edge
kx=2*np.pi*np.fft.fftfreq(W)[None,:];ky=2*np.pi*np.fft.fftfreq(H)[:,None];den=kx*kx+ky*ky;den[0,0]=1
height=np.fft.ifft2((-1j*kx*np.fft.fft2(gx)-1j*ky*np.fft.fft2(gy))/den).real
height-=ndimage.gaussian_filter(height,(36,48),mode=('nearest','wrap'))
lo,hi=np.percentile(height[50:-50],[6,80])
relief=np.clip((height-lo)/(hi-lo),0,1)
Image.fromarray(u8(relief)).save(dest/'suv_scan_height.png',compress_level=7)
manifest=json.loads((source/'polyhaven-files.json').read_text())
info=json.loads((source/'polyhaven-info.json').read_text())
f=manifest['gltf']['4k']['gltf']
files={'old_tyre_4k.gltf':f,**f['include']}
source_hashes=[]
for key,entry in files.items():
    data=(source/key).read_bytes()
    assert len(data)==entry['size'] and hashlib.md5(data).hexdigest()==entry['md5']
    source_hashes.append({'path':key,'url':entry['url'],'bytes':len(data),'md5':entry['md5'],'sha256':hashlib.sha256(data).hexdigest()})
outputs=[]
for path in sorted(dest.glob('*.png'))+sorted(dest.glob('*.jpg')):
    data=path.read_bytes()
    outputs.append({'file':path.name,'size':list(Image.open(path).size),'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data)})
record={'schema':'suv-hero-full-scan-v1','source_asset':'Old Tyre','source_author':'MP','source_asset_id':'old_tyre','source_url':'https://polyhaven.com/a/old_tyre','source_license':'CC0 1.0','license_url':'https://polyhaven.com/en/license','source_info_url':'https://api.polyhaven.com/info/old_tyre','source_manifest_url':'https://api.polyhaven.com/files/old_tyre','source_dimensions_m':[.600,.165,.600],'source_min_radius_m':.16527307,'source_triangles':2880,'original_source_files':source_hashes,'source_asset_files_hash':info['files_hash'],'projection':{'azimuth':'raw glTF model x/y, local axle Z; complete 360 degrees, no pattern repetition','source_side_y':'(source_radius/.3-.51)/.49','source_crown_y':'source_z/.165+.5','dimensions':[W,H],'texel_gutter':GUTTER,'source_map_order':['crown','front','back'],'source_mark_removal':'Front source radial belt 0.32..0.68 replaced entirely from confirmed unmarked back wall, smooth edge blending 0.295..0.32 and 0.68..0.705; normal G reversed for opposite wall handedness. No source letters/brand/size in game output.','height':'Full crown tangent-normal numerical integration, existing SUV nominal visual groove depth limits only; not measured depth','note':'Actual worn passenger tyre rubber, not a manufacturer scan of the 265/70R17 SUV. Target visual carcass dimensions and physical cylinder remain original game spec.'},'outputs':outputs}
(dest/'source_manifest.json').write_text(json.dumps(record,indent=2)+'\n')
print(json.dumps(record,indent=2))
