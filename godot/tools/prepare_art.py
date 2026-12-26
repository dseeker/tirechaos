#!/usr/bin/env python3
import json,hashlib,zlib,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
r=Path(__file__).parent;m=json.load(open(r/'montanaia-manifest.json'));orig=json.load(open(r/'ortho-source-manifest.json'))
h=np.frombuffer(zlib.decompress((r/'montanaia_1m_f32.deflate').read_bytes()),dtype='<f4').reshape(2601,2601)
# Actual optical files are audited for black no-data separately from alpha.
a=np.empty((2600,2600,3),np.uint8)
for i in range(2):
 for j in range(2):
  p=r/f'whole-{i}-{j}.png';a[j*1300:(j+1)*1300,i*1300:(i+1)*1300]=np.asarray(Image.open(p).convert('RGB'))
modern=a.max(2)>8;old=np.asarray(Image.open(r/'nw-2012-fallback.png').convert('RGB'));old_valid=old.max(2)>8
use_old=(~modern[:1300,:1300])&old_valid;a[:1300,:1300][use_old]=old[use_old]
valid=a.max(2)>8;primary_n=int(modern.sum());fallback_n=int(use_old.sum())
photo=Image.fromarray(a);photo.save(r/'montanaia-real-mosaic-1m.jpg',quality=95,subsampling=0)
# RDN2008 and ETRS89 3045 source easting/northing transformation at all
# four bounds gave exact numeric identity under GDAL standard transform.
# Runtime source color is a bounded material palette, not raw baked shadows.
f=a.astype(np.float32)/255.;lum=np.maximum(f@np.array([.2126,.7152,.0722],dtype=np.float32),.025);sum_rgb=np.maximum(f.sum(2),.08);exg=(2*f[:,:,1]-f[:,:,0]-f[:,:,2])/sum_rgb

def smooth(lo,hi,x):
 q=np.clip((x-lo)/(hi-lo),0,1);return q*q*(3-2*q)
# Source vegetation likelihood is RGB chromatic cue, not true species or
# mapped trunks; uncertain dark pixels receive lower confidence.
conf=valid.astype(np.float32)*(.45+.55*smooth(.06,.22,lum));conf[:1300,:1300][use_old]*=.82
slope=np.degrees(np.arctan(np.hypot(*np.gradient(h))))
slope_cell=(slope[:-1,:-1]+slope[1:,:-1]+slope[:-1,1:]+slope[1:,1:])*.25
alt=(h[:-1,:-1]+h[1:,:-1]+h[:-1,1:]+h[1:,1:])*.25
veg=smooth(.04,.115,exg)*(1-smooth(38,63,slope_cell));mineral=1-veg
# Map actual chroma, attenuate broad shadows, preserve limited measured
# normalized local reflectance variation (declared non-calibrated art).
def box_sum(a,rad):
 p=np.pad(a,((rad,rad),(rad,rad)),mode='edge');q=np.pad(p,((1,0),(1,0))).cumsum(0,dtype=np.float64).cumsum(1,dtype=np.float64);k=2*rad+1;return q[k:,k:]-q[:-k,k:]-q[k:,:-k]+q[:-k,:-k]
# Work at actual 2m material texture resolution then sample registered 1m
# source image for its original macro color derivative; no invented pixels.
small=np.asarray(photo.resize((1300,1300),Image.Resampling.BOX),dtype=np.float32)/255
vc=np.asarray(Image.fromarray(np.uint8(veg*255)).resize((1300,1300),Image.Resampling.BOX),dtype=np.float32)/255
cc=np.asarray(Image.fromarray(np.uint8(conf*255)).resize((1300,1300),Image.Resampling.BOX),dtype=np.float32)/255
sl=np.maximum(small@np.array([.2126,.7152,.0722],dtype=np.float32),.035);log=np.log(sl);weights=cc;mu=box_sum(log*weights,18)/np.maximum(box_sum(weights,18),.1);res=np.clip(log-mu,-.28,.28)
chroma=np.clip(small/sl[:,:,None],.65,1.35);target=.66*(1-vc)+.30*vc
palette=np.clip(chroma*target[:,:,None]*np.exp(res[:,:,None]*.6),.08,.88);palette=np.where((cc>.02)[:,:,None],palette,np.array([.55,.55,.55]))
Image.fromarray(np.rint(palette*255).astype(np.uint8)).save(r/'montanaia-material-palette.jpg',quality=94,subsampling=0)
mask=np.rint(np.clip(np.stack((vc*cc,(1-vc)*cc,cc),axis=-1),0,1)*255).astype(np.uint8);Image.fromarray(mask).save(r/'montanaia-material-mask.png',optimize=True)
# Actual imagery at requested 20cm, small registered near-crown optical
# highpass only. Do not apply a raw photograph to a steep rock wall.
detail=np.asarray(Image.open(r/'campanile-detail-20cm.png').convert('RGB'),dtype=np.float32)/255;dl=np.maximum(detail@np.array([.2126,.7152,.0722],dtype=np.float32),.035);dv=detail.max(2)>8/255;dd=np.log(dl);dmean=box_sum(dd*dv,20)/np.maximum(box_sum(dv,20),1);rr=np.clip((dd-dmean)/.30,-1,1)*dv
Image.fromarray(np.rint((.5+.5*rr)*255).astype(np.uint8)).save(r/'montanaia-near-detail.png',optimize=True)
# Deterministic source-guided scene-art tree proposals; no exact trunks
# claimed, only source vegetation likelihood and gentle measured slope.
rng=np.random.default_rng(41360);trees=[]
for j in range(20,2580,24):
 for i in range(20,2580,24):
  x=int(i+rng.integers(-6,7));y=int(j+rng.integers(-6,7))
  if veg[y,x]<.79 or conf[y,x]<.55 or slope_cell[y,x]>34 or alt[y,x]>2000:continue
  # Exclude pale scree and tiny narrow isolated green pixels.
  if np.mean(veg[y-3:y+4,x-3:x+4])<.64:continue
  if rng.random()>.62:continue
  e=305000+x+.5;n=5141500-y-.5
  trees.append([round(e-m['launch_absolute_e_n'][0]-12,3),round(m['launch_absolute_e_n'][1]-n,3),round(float(alt[y,x]),3),round(float(veg[y,x]),3)])
print('tree proposals',len(trees))
(r/'montanaia-vegetation-plan.json').write_text(json.dumps({'meaning':'source RGB vegetation candidates, not observed species/trunk locations','trees':trees},separators=(',',':')))
# Source-only evidence board: actual elevation shaded relief and raw aerial
# with measured launch and lower refuge markers. No Godot rendering claim.
size=900;font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20);smallfont=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',16)
b=Image.new('RGB',(size*2,size+85),'#101824');d=ImageDraw.Draw(b);d.text((12,8),'Actual 1m LiDAR source terrain, reprojected to common measured grid',font=font,fill='white');d.text((size+12,8),'Actual RAFVG true orthophoto, 1m WMS output + 2012 gap',font=font,fill='white');b.paste(Image.open(r/'montanaia-real-lidar-hillshade.png').resize((size,size)),(0,40));b.paste(photo.resize((size,size),Image.Resampling.LANCZOS),(size,40));
for offset in [0,size]:
 for name,en,color in [('Campanile launch',m['launch_absolute_e_n'],'#fbc464'),('Refuge',m['refuge_absolute_e_n'],'#71e6dc')]:
  x=offset+int((en[0]-305000)/2600*size);y=40+int((5141500-en[1])/2600*size);d.ellipse((x-6,y-6,x+6,y+6),outline=color,width=3);d.text((x+9,y-9),name,font=smallfont,fill=color,stroke_width=2,stroke_fill='#101824')
d.text((12,size+46),'Source-only comparison, not game screenshots. 2007/09 regional LiDAR + actual 2017–20/2012 orthophoto.',font=smallfont,fill='white');d.text((size+12,size+46),'Source: Regione Autonoma Friuli Venezia Giulia / Protezione Civile.',font=smallfont,fill='white');b.save(r/'montanaia-real-source-board.jpg',quality=94)
manifest={'source_tile_records':orig,'fallback_url':'https://irdat-ortofoto.regione.fvg.it/geoserver/ortofoto/ows?service=WMS&version=1.1.1&request=GetMap&layers=ortofoto2012&styles=raster&srs=EPSG%3A3045&bbox=305000%2C5140200%2C306300%2C5141500&width=1300&height=1300&format=image%2Fpng&transparent=TRUE','fallback_sha256':hashlib.sha256((r/'nw-2012-fallback.png').read_bytes()).hexdigest(),'actual_rgb_primary_pixels':primary_n,'actual_rgb_fallback_pixels':fallback_n,'remaining_unknown_pixels':int((~valid).sum()),'total_pixels':valid.size,'coverage_fraction':float(valid.mean()),'material_vegetation_confidence_avg':float(np.mean(veg*conf)),'tree_candidate_count':len(trees),'extent_e_n':[305000,5138900,307600,5141500],'native_ortho_caveat':'WMS raster output spacing not confirmed native GSD','runtime_palette_output_m_per_px':2,'raw_ortho_mosaic_1m':hashlib.sha256((r/'montanaia-real-mosaic-1m.jpg').read_bytes()).hexdigest(),'detail_world_e_n':[306160,5140834,306560,5141234]}
for name in ['montanaia-material-palette.jpg','montanaia-material-mask.png','montanaia-near-detail.png','montanaia-vegetation-plan.json']:manifest[name]={'sha256':hashlib.sha256((r/name).read_bytes()).hexdigest(),'bytes':(r/name).stat().st_size}
(r/'montanaia-art-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print({k:v for k,v in manifest.items() if k!='source_tile_records'})
