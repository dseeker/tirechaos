"""Reproduce the two genuine CC0 photographed rubber detail proxies.
No inferred normals/roughness or albedo calibration from single photographs.
Source paths are the originals recorded in assets/career_tires/source_art/NOTICE.md.
"""
import argparse, hashlib
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import gaussian_filter
P = argparse.ArgumentParser()
P.add_argument("source", type=Path)
P.add_argument("output", type=Path)
a=P.parse_args()
sources=[
    ("bike.jpg","50e57717f99b065c186ecd57bc53dec3a2cf97345fc95f7590df7cf1554f21ec",(642,1062,676,1128)),
    ("car1.jpg","ebdca6d022fd7e8713bf5533e38fb45ddf80b5dbb5ad74c340f1b2f3e0f52a9f",(1050,1080,1320,1330)),
]
atlas=Image.new("L",(256,512),128)
for i,(name,sha,box) in enumerate(sources):
    data=(a.source/name).read_bytes()
    assert hashlib.sha256(data).hexdigest()==sha,name
    crop=np.asarray(Image.open(a.source/name).convert("RGB").crop(box))/255.
    lin=np.where(crop<=.04045,crop/12.92,((crop+.055)/1.055)**2.4)
    gray=lin@np.array([.2126,.7152,.0722])
    log=np.log(np.maximum(gray,1e-4))
    # Retain high-frequency photographed variation only. Suppress baked
    # directional shading and low-frequency dust; this is not calibrated PBR.
    detail=log-gaussian_filter(log,sigma=max(2,min(gray.shape)/16),mode="reflect")
    scale=max(.04,np.percentile(np.abs(detail),97))
    detail=np.clip(detail/scale,-1.,1.)
    patch=np.uint8(np.round((detail*.5+.5)*255))
    mirror=np.concatenate([patch,patch[:,::-1]],axis=1)
    tile=np.concatenate([mirror,mirror[::-1]],axis=0)
    im=Image.fromarray(tile).resize((256,240),Image.Resampling.LANCZOS)
    atlas.paste(im,(0,i*256+8))
    atlas.paste(im.crop((0,0,256,1)).resize((256,8)),(0,i*256))
    atlas.paste(im.crop((0,239,256,240)).resize((256,8)),(0,i*256+248))
a.output.parent.mkdir(exist_ok=True,parents=True)
atlas.save(a.output,optimize=True)
print(hashlib.sha256(a.output.read_bytes()).hexdigest())
