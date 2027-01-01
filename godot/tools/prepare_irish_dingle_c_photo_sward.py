#!/usr/bin/env python3
"""Reproduce actual source alpha/normal derivatives; no synthesized leaves."""
from pathlib import Path
import argparse,hashlib
from PIL import Image
p=argparse.ArgumentParser()
p.add_argument("original_source_dir",type=Path);p.add_argument("output",type=Path)
a=p.parse_args()
checks={"Color":"548f315bedb74b9a14746b6a8ea0c0bb2feb6e9e62ee1e2120d9bf181f51a1f7","Opacity":"c98c555d09174c554a33223cc0e05162108f14a1dab6a5c9ed4832b1750d5221","NormalGL":"60229807146dfd0db9b7733408b9fde52f073688bbcee7bcfb802453f657e2a7"}
def source(n):
    f=a.original_source_dir/f"Foliage008_1K-PNG_{n}.png"
    assert hashlib.sha256(f.read_bytes()).hexdigest()==checks[n],n
    return Image.open(f)
rgba=source("Color").convert("RGBA");opacity=source("Opacity").convert("L")
assert rgba.size==opacity.size==(1024,1024)
rgba.putalpha(opacity)
normal=source("NormalGL").convert("RGB").resize((512,512),Image.Resampling.BILINEAR)
a.output.mkdir(parents=True,exist_ok=True)
for name,img in [("foliage008-original-uv-rgba.png",rgba),("foliage008-original-uv-normal-512.png",normal)]:
    f=a.output/name;img.save(f,format="PNG",optimize=True);print(name,hashlib.sha256(f.read_bytes()).hexdigest())
