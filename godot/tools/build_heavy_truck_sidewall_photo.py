#!/usr/bin/env python3
"""Derive a single observed heavy truck sidewall luminance proxy, not PBR."""
from pathlib import Path
from PIL import Image
from scipy.ndimage import gaussian_filter
import numpy as np,hashlib,argparse
p=argparse.ArgumentParser();p.add_argument('--source',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
im=Image.open(a.source).convert('RGB');assert im.size==(350,370);assert hashlib.sha256(im.tobytes()).hexdigest()=='21ebd796d5c2a63f85dabb0c957c55d5441274ace93a040c838d98eff76cda41'
rgb=np.asarray(im)/255.;lin=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4);g=lin@np.array([.2126,.7152,.0722]);z=np.log(np.maximum(g,1e-4));v=gaussian_filter(z,2.4,mode='reflect')-gaussian_filter(z,18.,mode='reflect');scale=max(.045,np.percentile(np.abs(v),96));v=np.clip(v/scale,-1,1);a8=np.uint8(np.round((v*.5+.5)*255));a8=np.concatenate([a8,a8[:,::-1]],axis=1);a8=np.concatenate([a8,a8[::-1]],axis=0);Image.fromarray(a8,'L').resize((512,512),Image.Resampling.LANCZOS).save(a.out);print(hashlib.sha256(a.out.read_bytes()).hexdigest())
