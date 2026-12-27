#!/usr/bin/env python3
"""Authored tiny impact sprite masks with exact existing CC0 source texels.
Not photographs of flying debris; no third-party generated sprite packs.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
ap=argparse.ArgumentParser()
ap.add_argument("--asset-root",type=Path,default=Path(__file__).resolve().parents[1]/"assets")
ap.add_argument("--out",type=Path)
args=ap.parse_args();root=args.asset_root;out=args.out or root/"impact_fx";out.mkdir(parents=True,exist_ok=True)
paths=["terrain/farm_wood_albedo.jpg","models/barrel_barrel_03_diff_1k.jpg","terrain/rock_ground_02_albedo.jpg","tires/tire_scan_color.jpg"]
urls=["https://polyhaven.com/a/weathered_planks","https://polyhaven.com/a/barrel_03","https://polyhaven.com/a/rock_ground_02","https://polyhaven.com/a/old_tyre"]
rows=["wood_splinter","metal_sliver","mineral_grain","rubber_flake","feather","ember"]
source=[Image.open(root/p).convert("RGB") for p in paths]
rng=np.random.default_rng(20261227)
T=96; S=T*4; atlas=Image.new("RGBA",(T*4,T*len(rows)),(0,0,0,0))
Y,X=np.mgrid[-1:1:complex(T),-1:1:complex(T)]
def shape(points):
    im=Image.new("L",(S,S)); dr=ImageDraw.Draw(im)
    dr.polygon([((x*.5+.5)*S,(y*.5+.5)*S) for x,y in points],fill=255)
    return np.asarray(im.resize((T,T),Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(.35)),dtype=float)/255
def crop(row,col):
    im=source[row]; W,H=im.size
    boxes=[(.09+.18*col,.15+.12*col,.22+.18*col,.39+.12*col),
           (.08+.08*col,.12+.17*col,.28+.08*col,.33+.17*col),
           (.10+.19*col,.13+.14*col,.25+.19*col,.32+.14*col),
           (.10+.18*col,.19+.10*col,.23+.18*col,.29+.10*col)]
    box=boxes[row];c=im.crop(tuple(int(v*(W if k%2==0 else H)) for k,v in enumerate(box)))
    return np.asarray(c.resize((T,T),Image.Resampling.LANCZOS),dtype=float)
def source_sprite(row,col):
    # Curved tapered torn fibres, no straight-edged polygon silhouette.
    phase=rng.uniform(-3.,3.); phase2=rng.uniform(-3.,3.)
    n=np.asarray(Image.fromarray((rng.random((16,16))*255).astype(np.uint8)).resize((T,T),Image.Resampling.BICUBIC),float)/255
    if row==0:  # very slender wood fibres, pointed ends with fine torn sides
        center=.10*np.sin(Y*4.2+phase)+.045*np.sin(Y*11.+phase2)
        width=(.18+.045*np.sin(Y*13.+phase2))*np.maximum(0.,1.-np.abs(Y/.94)**1.4)
        width+=.035*np.maximum(0.,1.-np.abs(Y/.75))
        sdf=width-np.abs(X-center)+.045*(n-.5)
        alpha=np.clip(sdf*55.,0,1)*np.clip((.97-np.abs(Y))*33.,0,1)
        fibre=np.exp(-((X-center-.11)/.016)**2)*np.clip((.75-np.abs(Y))*8.,0,1)*.52
        alpha=np.maximum(alpha,fibre)
    elif row==1: # a curled thin metal tear, never a sheet rectangle
        center=.18*np.sin(Y*3.1+phase)+.065*np.sin(Y*7.3+phase2)
        width=(.16+.04*np.sin(Y*8.+phase2))*np.maximum(0.,1.-np.abs(Y/.92)**2)
        alpha=np.clip((width-np.abs(X-center)+.055*(n-.5))*45.,0,1)*np.clip((.96-np.abs(Y))*30.,0,1)
    elif row==2: # compact fine mineral grain, broken granular edge
        r=np.sqrt(((X+.025*np.sin(Y*11.+phase))/.57)**2+((Y+.035*np.sin(X*9.+phase2))/.67)**2)
        alpha=np.clip((1.-r+.23*(n-.5))*27.,0,1)
    else: # irregular thin torn curved rubber strip, no rectangular cut edge
        center=.18*np.sin(Y*3.6+phase)+.055*np.sin(Y*10.+phase2)
        width=(.18+.045*np.sin(Y*11.+phase2))*np.maximum(0.,1.-np.abs(Y/.91)**1.7)
        alpha=np.clip((width-np.abs(X-center)+.09*(n-.5))*42.,0,1)*np.clip((.96-np.abs(Y))*27.,0,1)
    rgb=crop(row,col)
    # Subtle natural tapered chipped edges; alpha mask avoids any visible card.
    noise=np.asarray(Image.fromarray((rng.random((12,12))*255).astype(np.uint8)).resize((T,T),Image.Resampling.BICUBIC),float)/255
    alpha*=np.clip(.76+.31*noise,0,1)
    if row==0:rgb=rgb*.84+np.array([13,9,4])
    if row==1:rgb=rgb*.90+7
    if row==3:rgb=rgb*.93+10
    return rgb,alpha
def feather(col):
    # Authored feather silhouette, tapered translucent barbs; no claim of scan
    center=.10*np.sin((Y+1)*2.1+col*.25)
    width=.34*np.maximum(0,1.-np.abs(Y)**1.6)
    r=np.abs(X-center)/np.maximum(.008,width)
    taper=np.clip(1.-r,0,1)**.42
    barbs=.65+.35*np.sin(Y*73.-np.abs(X-center)*32.)
    a=taper*barbs*np.clip((.96-np.abs(Y))*8.,0,1)
    shaft=np.exp(-((X-center)/.016)**2)*np.clip((.98-np.abs(Y))*17.,0,1)
    a=np.maximum(a,shaft*.90)
    value=145+60*np.clip(1.-r,0,1)+35*shaft
    return np.stack([value,value*.98,value*.94],axis=-1),a
def ember(col):
    r=np.sqrt((X/.22)**2+(Y/.82)**2)
    a=np.clip(1.-r,0,1)**1.25
    hot=np.exp(-r*r*5.)
    rgb=np.stack([255*np.ones_like(X),88+157*hot,22+151*hot],axis=-1)
    return rgb,a
for row in range(len(rows)):
    for col in range(4):
        rgb,a=source_sprite(row,col) if row<4 else (feather(col) if row==4 else ember(col))
        rgba=np.dstack([np.clip(rgb,0,255),np.clip(a*255,0,255)]).astype(np.uint8)
        atlas.paste(Image.fromarray(rgba,"RGBA"),(col*T,row*T))
file=out/"contact_chips.png";atlas.save(file,optimize=True)
manifest={"atlas_sha256":hashlib.sha256(file.read_bytes()).hexdigest(),"dimensions":[T*4,T*len(rows)],"tile_size":T,"columns":4,"rows":rows,"inputs":{p:hashlib.sha256((root/p).read_bytes()).hexdigest() for p in paths},"sources":dict(zip(paths,urls)),"license":"Existing documented Poly Haven CC0 materials and locally authored MIT alpha masks, feather and ember; no photographs of animated debris or proprietary assets.","method":"Fine tapered alpha sprites from actual PBR source texel crops; stable four variant silhouettes, authored feather and ember, no geometry on decorative chips."}
(out/"SOURCES.json").write_text(json.dumps(manifest,indent=2)+"\n")
print(manifest)
