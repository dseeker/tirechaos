"""Exact source orthophoto role chromaticity; not calibrated absolute reflectance."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image
import numpy as np
ap=argparse.ArgumentParser();ap.add_argument('--tiff',required=True,type=Path);ap.add_argument('--mask',required=True,type=Path);ap.add_argument('--out',required=True,type=Path);a=ap.parse_args()
sha=hashlib.sha256(a.tiff.read_bytes()).hexdigest();assert sha=='ba3aa0a209c2a137123bcf55a548c0359cdd771acdff16a40b889566e75a3a03'
Image.MAX_IMAGE_PIXELS=100000000
im=Image.open(a.tiff);assert im.size==(10000,10000)
aerial=np.asarray(im.crop((4800,800,6400,2400)).convert('RGB')).astype(np.float64)/255
mask=np.asarray(Image.open(a.mask).convert('RGB'));msha=hashlib.sha256(mask.tobytes()).hexdigest();assert msha=='ee23af0eec67667873cca1ce626f40028bd9364cf7031f1c92dc6eb91d3385cf'
selected=aerial[(mask[:,:,1]>127)&(mask[:,:,0]<16)]
light=selected@np.array([.2126,.7152,.0722]);q=np.quantile(light,[.2,.8]);selected=selected[(light>q[0])&(light<q[1])]
lin=np.where(selected<=.04045,selected/12.92,((selected+.055)/1.055)**2.4)
result={'source':'©swisstopo swissimage-dop10_2022_2784-1189','tiff_sha256':sha,'mask_decoded_rgb_sha256':msha,'patch_pixel_xyxy':[4800,800,6400,2400],'selection':'grass role G>127, gravel role R<16; trim lowest/highest 20% sRGB luminance to exclude extremes','source_samples':len(selected),'median_srgb_8bit':(np.median(selected,axis=0)*255).tolist(),'median_linear_srgb':np.median(lin,axis=0).tolist(),'interpretation':'source-region vegetation chromaticity proxy only, aerial image is not absolute ground material reflectance; no source aerial shadows or canopy pixels are painted into the ground.'}
a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n');print(result)
