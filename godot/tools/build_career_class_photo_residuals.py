"""Reproduce the two genuine CC BY class-specific rubber detail proxies.
The files are uncalibrated photographs; only high-pass luminance residual is
derived. No inferred normal, roughness, exact manufacturer or true metric.
Each source retains its own permissive attribution license in NOTICE.md.
"""
import argparse, hashlib
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import gaussian_filter
p=argparse.ArgumentParser()
p.add_argument("source",type=Path);p.add_argument("output",type=Path);a=p.parse_args()
sources=[
    ("wheelbarrow.jpg","2e6efd8900d602b96650e085c400168419014065f86d8315b8c1d65f0e7999f9",(2810,1720,3050,2000)),
    ("tractor.jpg","90d87227bb26a3bbb9afcff3e01b84d876fc3009eb59771beb65a51eed295881",(1430,720,1650,940)),
]
atlas=Image.new("L",(256,512),128)
for i,(name,sha,box) in enumerate(sources):
    assert hashlib.sha256((a.source/name).read_bytes()).hexdigest()==sha,name
    crop=np.asarray(Image.open(a.source/name).convert("RGB").crop(box))/255.
    lin=np.where(crop<=.04045,crop/12.92,((crop+.055)/1.055)**2.4)
    gray=lin@np.array([.2126,.7152,.0722]);log=np.log(np.maximum(gray,1e-4))
    detail=log-gaussian_filter(log,sigma=max(2,min(gray.shape)/16),mode="reflect")
    scale=max(.04,np.percentile(np.abs(detail),97))
    patch=np.uint8(np.round((np.clip(detail/scale,-1.,1.)*.5+.5)*255))
    mirror=np.concatenate([patch,patch[:,::-1]],axis=1)
    tile=np.concatenate([mirror,mirror[::-1]],axis=0)
    im=Image.fromarray(tile).resize((256,240),Image.Resampling.LANCZOS)
    atlas.paste(im,(0,i*256+8));atlas.paste(im.crop((0,0,256,1)).resize((256,8)),(0,i*256))
    atlas.paste(im.crop((0,239,256,240)).resize((256,8)),(0,i*256+248))
a.output.parent.mkdir(exist_ok=True,parents=True);atlas.save(a.output,optimize=True)
print(hashlib.sha256(a.output.read_bytes()).hexdigest())
