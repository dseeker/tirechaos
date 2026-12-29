#!/usr/bin/env python3
"""Restore only declared sRGB transfer after pinned Godot linear decode.
No color grade. Original KTX2 and actual intermediate are provenance.
"""
import argparse,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
ap=argparse.ArgumentParser();ap.add_argument('linear_decoded_png',type=Path);ap.add_argument('srgb_png',type=Path);a=ap.parse_args()
assert hashlib.sha256(a.linear_decoded_png.read_bytes()).hexdigest()=='facce872a852d3b8e866abba81535e2f38169625b2a8929301b3d9fb04d6d64b'
im=Image.open(a.linear_decoded_png);assert im.mode=='RGB' and im.size==(1024,1024)
x=np.asarray(im,dtype=np.float64)/255.;s=np.where(x<=.0031308,12.92*x,1.055*x**(1/2.4)-.055);b=np.uint8(np.clip(s*255.+.5,0,255));Image.fromarray(b,'RGB').save(a.srgb_png)
assert hashlib.sha256(a.srgb_png.read_bytes()).hexdigest()=='27be97558cfc08efda57cccabd012629f086bed79a6e0c247997b152f3c0cff0'
