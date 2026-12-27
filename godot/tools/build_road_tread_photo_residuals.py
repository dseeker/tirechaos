#!/usr/bin/env python3
"""Reproducible two independent real tire crown photo details, not calibrated PBR.
The original class-specific tread geometry, depth and physics stay unchanged.
"""
import argparse,json,hashlib
from pathlib import Path
from PIL import Image
from scipy.ndimage import gaussian_filter
import numpy as np
parser=argparse.ArgumentParser();parser.add_argument('--source-dir',type=Path,required=True);parser.add_argument('--out',type=Path,required=True);a=parser.parse_args();rows=json.loads((a.source_dir/'source-provenance.json').read_text())['rows'];assert [r['class'] for r in rows]==['mini_car','luxury_car'];atlas=np.full((1024,512),128,np.uint8)
for i,r in enumerate(rows):
 c=Image.open(a.source_dir/f"{r['class']}-source-crop.png").convert('RGB');assert hashlib.sha256(c.tobytes()).hexdigest()==r['crop_rgb_sha256'] and c.width==c.height;rgb=np.asarray(c)/255.;lin=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4);g=lin@np.array([.2126,.7152,.0722]);z=np.log(np.maximum(g,1e-4));v=gaussian_filter(z,1.3,mode='reflect')-gaussian_filter(z,11.,mode='reflect');v-=np.median(v);scale=max(.045,np.percentile(np.abs(v),95));v=np.clip(v/scale,-1.,1.);a8=np.uint8(np.round((v*.5+.5)*255));a8=np.concatenate([a8,a8[:,::-1]],axis=1);a8=np.concatenate([a8,a8[::-1]],axis=0);t=np.array(Image.fromarray(a8,'L').resize((512,496),Image.Resampling.LANCZOS));lo=i*512;atlas[lo+8:lo+504]=t;atlas[lo:lo+8]=t[0];atlas[lo+504:lo+512]=t[-1]
Image.fromarray(atlas,'L').save(a.out);print(hashlib.sha256(a.out.read_bytes()).hexdigest())
