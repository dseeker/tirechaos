from pathlib import Path
import numpy as np
from scipy import ndimage
from PIL import Image,ImageDraw
import json, hashlib
import argparse
parser=argparse.ArgumentParser(description='Adapt attributable measured motorcycle-only tread, retaining other 14 packed rows.')
parser.add_argument('--prior-atlas',type=Path,required=True);parser.add_argument('--out',type=Path,required=True);args=parser.parse_args()
r=Path(__file__).resolve().parents[1]/'assets/career_tires';p=r/'source_art/artec_motorcycle';args.out.mkdir(parents=True,exist_ok=True)
a=np.load(p/'observed-tread.npz');x=a['radial_max'];m=a['observed']; med=a['axial_row_median'];
# Robust local surface maximum from 2x2 vertex cells; this rejects wheel/spoke
# returns more than 8 native units below tire's local median, without filling.
z=x-med[:,None]; good=m&(z>-8)&(z<4); z=np.where(good,z,np.nan)
with np.errstate(all='ignore'):
 zz=np.max(np.where(np.isfinite(z),z,-np.inf).reshape(104,2,720,2),axis=(1,3))
obs=np.isfinite(zz); zz=np.where(obs,zz,0.)
plateau=np.array([np.quantile(zz[i][obs[i]],.90) if obs[i].any() else 0 for i in range(104)]); plateau=ndimage.gaussian_filter1d(plateau,2)
# Remove slow fitted-axis/radial runout while retaining measured narrow grooves.
# 90th-percentile envelope within ±28 angular cells then spatial smoothing.
local=ndimage.percentile_filter(np.tile(np.where(obs,zz,plateau[:,None]),(1,3)),90,size=(3,57),mode='nearest')[:,720:1440]
local=ndimage.gaussian_filter(local,(1.6,8),mode=('nearest','wrap'))
measured=np.clip(1+(zz-local)/5.7,0,1)
# Cut off axle-edge region: original scan includes wheel and does not provide
# reliable bare carcass sidewalls. Native scan shoulder blends to authored edge.
old=np.array(Image.open(args.prior_atlas).convert('RGBA')); H=240;W=old.shape[1];lo=3*256
prior=old[lo+8:lo+248,:,0]/255.
u,v=np.meshgrid(np.linspace(0,720,W,endpoint=False),np.linspace(16,87,H)); coords=[v,u]
weighted=ndimage.map_coordinates(np.tile(measured*obs,(1,3)),[v,u+720],order=1,mode='nearest'); conf=ndimage.map_coordinates(np.tile(obs.astype(float),(1,3)),[v,u+720],order=1,mode='nearest')
source=np.divide(weighted,conf,out=np.zeros_like(weighted),where=conf>1e-6)
# Only observed support: partial cells blend prior, complete local scan support
# supplies actual geometry. No inferred unseen grooves supplied as source.
edge=np.sin(np.clip(np.minimum(np.arange(H),np.arange(H)[::-1])/12,0,1)*np.pi/2)**2
w=conf*edge[:,None]; final=source*w+prior*(1-w)
spec=json.loads((r/'reference_profiles.json').read_text())['tires'][3];gy,gx=np.gradient(final*spec['tread_depth']);nx=-gx/(2*np.pi*spec['radius']/W);ny=-gy/(spec['width']/H);n=np.sqrt(1+nx*nx+ny*ny)
row=np.uint8(np.clip(np.stack([final,np.zeros_like(final),nx/n*.5+.5,ny/n*.5+.5],-1)*255+.5,0,255));candidate=old.copy();candidate[lo+8:lo+248]=row;candidate[lo:lo+8]=row[0];candidate[lo+248:lo+256]=row[-1]
Image.fromarray(candidate,'RGBA').save(args.out/'career_tread_candidate.png',compress_level=8)
Image.fromarray(np.uint8(w*255+.5),'L').save(args.out/'motorcycle_source_weight.png')
board=Image.new('RGB',(1000,620),'#1a2026');draw=ImageDraw.Draw(board)
for i,(label,img) in enumerate([('Prior independently authored design',prior),('Actual observed scan, source confidence (white=observed)',w),('Adapted geometry / source-supported + explicit authored fallback',final)]):
 draw.text((10,i*200+8),label,fill='white');im=Image.fromarray(np.uint8(img*255+.5),'L').resize((980,160)); board.paste(im,(10,i*200+30))
board.save(args.out/'motorcycle-tread-actual-source-derivative.jpg',quality=96)
print(json.dumps({'profile':spec['id'],'source_support_mean':float(w.mean()),'fully_supported_fraction':float((w>=.999).mean()),'unsupported_fraction':float((w<=.001).mean()),'source_observed_cells':int(obs.sum()),'source_coarsened_coverage':float(obs.mean()),'other_rows_identical':bool(np.array_equal(candidate[:lo],old[:lo]) and np.array_equal(candidate[lo+256:],old[lo+256:])), 'before_height_range':[float(prior.min()),float(prior.max())],'after_height_range':[float(final.min()),float(final.max())],'nominal_depth_m':spec['tread_depth'],'pixel_delta':float(np.abs(prior-final).mean())},indent=2))
