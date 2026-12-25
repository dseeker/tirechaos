"""Original periodic seeded procedural density maps for the MIT cloud kernels.
No upstream binary textures are redistributed; regenerate with scipy and PIL.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image
ROOT=Path(__file__).parent
rng=np.random.default_rng(815032)
def smooth(n,sigma,dim=3):
    a=gaussian_filter(rng.random((n,)*dim),sigma,mode='wrap')
    lo,hi=np.percentile(a,[1,99]);return np.clip((a-lo)/max(1e-8,hi-lo),0,1)
def strip(a,path):
    # z,x order; horizontal strips represent 3D z slices.
    a=np.concatenate(list(a),axis=1)
    Image.fromarray(np.uint8(a*255+0.5)).save(ROOT/path)
n=64
b=smooth(n,4.0);c=smooth(n,8.0)
# Broad shape, multiscale cellular detail; coverage in shader remains authored.
a=np.stack([np.clip(.65*b+.35*c,0,1),smooth(n,4),smooth(n,2),smooth(n,1)],axis=-1)
strip(a,'original_large.png')
n=32;a=np.stack([smooth(n,2.4),smooth(n,1.3),smooth(n,.7),np.ones((n,n,n))],axis=-1);strip(a,'original_small.png')
n=128;w=np.stack([.28+.58*smooth(n,12,2),smooth(n,5,2),.48+.52*smooth(n,16,2)],axis=-1)
Image.fromarray(np.uint8(w*255+.5)).save(ROOT/'original_weather.png')
