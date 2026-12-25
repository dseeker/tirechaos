#!/usr/bin/env python3
"""Crop the existing licensed grass scan's long horizontal leaf, padding from its real texels.
Requires Pillow, numpy, scipy. No network, no new source licensing.
"""
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt
root=Path(__file__).resolve().parents[1]/'assets/terrain'
alpha=Image.open(root/'grass_atlas_alpha.png')
w,h=alpha.size
box=(int(w*.51),int(h*.918),int(w*.79),int(h*.971))
a=np.array(alpha.crop(box),dtype=np.float64)
mask=a>a.max()*.80
assert mask.sum()>100,'No source leaf in crop'
idx=distance_transform_edt(~mask,return_distances=False,return_indices=True)
for name in ['albedo','normal']:
    source=np.array(Image.open(root/f'grass_atlas_{name}.jpg').crop(box).convert('RGB'))
    padded=source[idx[0],idx[1]]
    Image.fromarray(padded).resize((512,128),Image.Resampling.LANCZOS).save(root/f'grass_desktop_{name}.png',optimize=True)
