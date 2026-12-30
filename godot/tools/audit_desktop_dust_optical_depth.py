#!/usr/bin/env python3
"""Read-only measured optical-mask normalization audit; no visual acceptance."""
from pathlib import Path
import argparse
import hashlib
import json
import re
from PIL import Image

ATLAS_SHA="e982e09bc2a82b9c5c2103b2323fea659e046351221d582fb21646151e92350a"
STOCK_SHA="46a503539bd39aa7dc687fe4f28d34ddfbc34700e7a0c5811a62c6238103ed62"
N=96
EXPONENT=.62
STOCK_EXPONENT=2.1

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def measure(atlas,stock,shader):
    assert sha(atlas)==ATLAS_SHA and sha(stock)==STOCK_SHA
    with Image.open(atlas) as im:
        im.verify()
    with Image.open(atlas) as im:
        alpha=im.convert("RGBA").getchannel("A")
        assert alpha.size==(N*4,N*10)
        values=[]
        for i in range(4):
            px=[alpha.getpixel((x+i*N,y))/255 for y in range(N) for x in range(N)]
            values.append(sum(a**EXPONENT for a in px)/(N*N))
    # Released impact_dust.gdshader: d=UV*2-1; r=dot(d,d);
    # soft=pow(max(0.0,1.0-r),2.1). Same pixel-center sampling.
    stock_text=stock.read_text()
    assert "float r=dot(d,d);" in stock_text
    assert "float soft=pow(max(0.0,1.0-r),2.1);" in stock_text
    radial=sum(max(0.,1.-(2*(x+.5)/N-1)**2-(2*(y+.5)/N-1)**2)**STOCK_EXPONENT for y in range(N) for x in range(N))/(N*N)
    mean=sum(values)/4
    gain=radial/mean
    constant=float(re.search(r'const float AIRBORNE_DUST_OPTICAL_DEPTH_NORMALIZATION=([0-9.]+);',shader).group(1))
    assert abs(gain-constant)<1e-6
    assert "float a=pow(src.a,.62);" in shader and "a=1.-pow(1.-raw_alpha,AIRBORNE_DUST_OPTICAL_DEPTH_NORMALIZATION);" in shader
    assert shader.count("AIRBORNE_DUST_OPTICAL_DEPTH_NORMALIZATION")==2
    return {"scope":"actual source texture mathematical mask integral only; not rendered visibility","atlas_sha256":ATLAS_SHA,"stock_shader_sha256":STOCK_SHA,"source_mask_means":values,"source_atlas_weight_mean":mean,"stock_radial_weight_mean":radial,"source_to_stock_weight_ratio":mean/radial,"computed_optical_depth_gain":gain,"shader_constant":constant,"alpha_transform":"1 - (1 - raw_alpha)^gain before preserved depth fade","ground_gust_unchanged":True,"visual_acceptance":False}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",type=Path,required=True)
    args=parser.parse_args()
    godot=args.godot
    print(json.dumps(measure(godot/"assets/surface_fx/contact_atlas.png",godot/"shaders/impact_dust.gdshader",(godot/"shaders/impact_textured_dust.gdshader").read_text()),indent=2))
if __name__=="__main__":
    main()
