#!/usr/bin/env python3
"""Reproduce the only derived runtime map and explicit leaf profile from official ZIPs."""
from pathlib import Path
import sys,hashlib,zipfile,io,json
from PIL import Image
import numpy as np
from scipy.ndimage import label
p=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
sha=lambda b:hashlib.sha256(b).hexdigest()
g=p/"Grass001_1K-JPG.zip";f=p/"Foliage008_1K-PNG.zip"
assert sha(g.read_bytes())=="902f447a64171c8099589642d5bf2d1d6e52c40e94d957eb78eae722084b0cfb"
assert sha(f.read_bytes())=="19ec8ed8e1c383e91a3ff3750fd709b53d77721c0234346ec8c32b1a3186d859"
zg=zipfile.ZipFile(g);zf=zipfile.ZipFile(f);assert not zg.testzip() and not zf.testzip()
ao=zg.read("Grass001_1K-JPG_AmbientOcclusion.jpg");rr=zg.read("Grass001_1K-JPG_Roughness.jpg")
assert sha(ao)=="a5e6e6a1c4329562e99f009313f09e44dd179dedbfb5dd679feeaf17ca122ab9" and sha(rr)=="8810effd44756341170d551501b7d0c645dc2395dbce46a8c7f1e61045258a06"
a=Image.open(io.BytesIO(ao)).convert("L");r=Image.open(io.BytesIO(rr)).convert("L")
assert a.size==r.size==(1024,1024)
rgb=Image.merge("RGB",(a,r,Image.new("L",a.size,0)));b=io.BytesIO();rgb.save(b,format="PNG",optimize=False,compress_level=9)
assert sha(b.getvalue())=="8bba6448da7c2f498e78ea7a6ca0f3bfee90f69c8064b4949cdf36d0a027be73"
(out/"grass001_orm.png").write_bytes(b.getvalue())
op=np.array(Image.open(io.BytesIO(zf.read("Foliage008_1K-PNG_Opacity.png"))))
lab,_=label(op>=128)
profiles=[]
for k in (1,3,2):
    ys,xs=np.where(lab==k);x0=int(xs.min())+6;x1=int(xs.max())-6;pts=[]
    for t in np.linspace(0,1,17):
        x=round(x0+(x1-x0)*t);yy=np.where(lab[:,x]==k)[0];y0,y1=int(yy.min()),int(yy.max())
        assert op[round((y0+y1)/2),x]>=128
        pts.append([x,(y0+y1)/2,(y1-y0+1)/2])
    profiles.append(pts)
(out/"leaf-profiles.json").write_text(json.dumps(profiles,indent=2)+"\n")
print("Official source ORM and profiles reproduced; compare manifest exact arrays/bytes.")
