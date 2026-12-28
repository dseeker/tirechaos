#!/usr/bin/env python3
"""Actual existing source texture/ground-pressure appearance diagnostic.

Texture-only near-source linear luminance model at actual prior witnessed
source field weights/pressure. Optional raw official native comparison
zip must match exact verified SHA. No generated/modified texture, no
rendered candidate or gaming/physical proof.
"""
import argparse,hashlib,io,json,zipfile
from pathlib import Path
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
ASSET=ROOT/'assets'
Y=np.array([.2126,.7152,.0722],dtype=np.float64)
sources={
 'short':'terrain/short_grass_albedo.jpg',
 'leafy':'terrain/leafy_grass_albedo.jpg',
 'withered':'terrain/regional_withered_albedo.jpg',
 'sparse':'irish_surface/sparse_grass_albedo.jpg',
 'path':'irish_surface/grass_path_3_albedo.jpg',
 'rock':'terrain/rock_ground_albedo.jpg',
}
normals={'short':'terrain/short_grass_normal.jpg','leafy':'terrain/leafy_grass_normal.jpg','sparse':'irish_surface/sparse_grass_normal.jpg'}
def image(p):return np.asarray(Image.open(p).convert('RGB')).astype(np.float32)/255.
def lin(x):return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
means={}
for name,rel in sources.items():
 p=ASSET/rel; x=lin(image(p)); rgb=x.mean(axis=(0,1),dtype=np.float64);means[name]={'sha256':digest(p),'mean_linear_rgb':rgb.tolist(),'mean_linear_Y':float(rgb@Y)}
def smooth(a,b,x):
 t=float(np.clip((x-a)/(b-a),0,1));return t*t*(3-2*t)
def source_case(weights,pressure,highland):
 w=np.array(weights,dtype=float);w=w/w.sum()
 living=float(np.clip(w[0]+w[1]*(.28 if highland else .72),0,1))
 worn=float(np.clip(w[2]+w[3]*.45,0,1))
 retain=smooth(.18,.75,living)*(1-.60*smooth(.15,.80,worn))
 names=['leafy','withered','sparse','rock'] if highland else ['short','leafy','sparse','path']
 base=float(w@np.array([means[n]['mean_linear_Y'] for n in names]))
 # Same original close source turf blend, assumed <14m to camera.
 turf=smooth(.18,.75,w[0] if highland else w[0]+.72*w[1])*(.60 if highland else .80)
 base=base*(1-turf)+means['short']['mean_linear_Y']*turf
 sparse=means['sparse']['mean_linear_Y']
 old=pressure*.88;new=pressure*(.55*(1-retain)+.22*retain)
 y_old=base*(1-old)+sparse*old;y_new=base*(1-new)+sparse*new
 return {'source_weights':w.tolist(),'retention':retain,'actual_existing_pressure':pressure,'near_turf_weight':turf,'old_exposure':old,'new_exposure':new,'texture_only_linear_Y_unpressed':base,'texture_only_linear_Y_old_pressure':y_old,'texture_only_linear_Y_new_pressure':y_new,'old_relative_luma':y_old/base,'new_relative_luma':y_new/base,'source_normal_soften_to_up':.35*(1-retain)+.68*retain}
cases={
 'actual_authored_highland_heavy':source_case([.330480247735977,.248371183872223,.40358367562294,.017564881592989],.874509811401367,True),
 'actual_named_irish_child_class1':source_case([.878431379795074,.0901960805058479,.0313725508749485,0],.380392163991928,False),
}
normal_stats={}
for name,rel in normals.items():
 p=ASSET/rel;rgb=np.asarray(Image.open(p).convert('RGB'))[::4,::4,:2].astype(np.float32)/255.
 xy=rgb*2-1
 xy=xy*np.minimum(1,.999/np.maximum(np.linalg.norm(xy,axis=2),.001))[...,None]
 z=np.sqrt(np.maximum(.001,1.-np.sum(xy*xy,axis=2)))
 angle=np.degrees(np.arctan2(np.linalg.norm(xy,axis=2),z))
 row={'sha256':digest(p),'stride':4,'raw_source_normal_angle_mean_deg':float(angle.mean()),'raw_source_normal_angle_median_deg':float(np.median(angle))}
 if name=='sparse':
  for case,rec in cases.items():
   t=rec['source_normal_soften_to_up'];vxy=xy*(1-t);vz=z*(1-t)+t
   a=np.degrees(np.arctan2(np.linalg.norm(vxy,axis=2),vz))
   row[case+'_real_softened_normal_angle_mean_deg']=float(a.mean())
 normal_stats[name]=row
out={'scope':'actual original source texture-only luminance/normal inputs, not a rendered candidate comparison; excludes lighting, macro grade, tone mapping and existing prior material normal blend','sources':means,'normal_sources':normal_stats,'actual_source_cases':cases}
p=argparse.ArgumentParser()
p.add_argument('--verified-native-zip',type=Path)
args=p.parse_args()
if args.verified_native_zip:
 zpath=args.verified_native_zip;sha=digest(zpath)
 assert sha=='649ed364c2793a51283b5899c3260475ddc446d5a4453586381468c6329cd5a6'
 z=zipfile.ZipFile(zpath)
 report=json.loads(z.read('ab-report.json'))
 x1,y1,x2,y2=report['pressure_visual']['crop_rect']
 on=np.asarray(Image.open(io.BytesIO(z.read('candidate/frames/05-ground-pressure-on.png'))).convert('RGB'),dtype=np.float32)[y1:y2,x1:x2]
 off=np.asarray(Image.open(io.BytesIO(z.read('candidate/frames/06-ground-pressure-off.png'))).convert('RGB'),dtype=np.float32)[y1:y2,x1:x2]
 y_on=on@Y;y_off=off@Y;d=y_off-y_on;affected=np.max(np.abs(off-on),axis=2)>=4
 out['actual_prior_native_raw']={'sha256':sha,'crop':[x1,y1,x2,y2],'changed_rgb_ge4':int(affected.sum()),'darkened_luma_ge4':int((d>=4).sum()),'brightened_luma_ge4':int((d<=-4).sum()),'affected_mean_display_srgb_luma_on':float(y_on[affected].mean()),'affected_mean_display_srgb_luma_off':float(y_off[affected].mean()),'affected_relative_display_luma':float(y_on[affected].mean()/y_off[affected].mean())}
print(json.dumps(out,indent=2))
