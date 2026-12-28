#!/usr/bin/env python3
"""Future native same-state pressure original/retained/off evidence gate.

Use actual rendered logs and framebuffers only. Exact gameplay/atlas and
visible footprint criteria are independent. Human native frame review and
performance acceptance still required; not run on synthetic frames.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image
p=argparse.ArgumentParser()
p.add_argument('--baseline',required=True,type=Path,help='directory: run.log and frames')
p.add_argument('--candidate',required=True,type=Path,help='directory: run.log and frames')
args=p.parse_args()
def report(path):
 lines=(path/'run.log').read_text().splitlines()
 assert not any(l.startswith(('FAIL ','ERROR:','SCRIPT ERROR:','SHADER ERROR:')) for l in lines)
 rows=[json.loads(l.split('OPEN GRASS RESULT ',1)[1]) for l in lines if l.startswith('OPEN GRASS RESULT ')]
 assert len(rows)==1 and rows[0]['fails']==0
 return rows[0]
b=report(args.baseline);c=report(args.candidate)
assert not b['leaf_preserve_expected'] and c['leaf_preserve_expected']
assert b['contact_bridge'] and c['contact_bridge']
assert not b['source']['ground_leaf_preserve_active'] and c['source']['ground_leaf_preserve_active']
assert len(b['trace'])==len(c['trace']) in (24,36) and b['trace']==c['trace']
assert all(b[k]==c[k] for k in ('rgba_atlas_sha256','page_index_sha256','tire_id','stage','mass_kg','spec_width_m','contact_ticks','no_contact_ticks'))
assert b['source']['trail']['contacts']==c['source']['trail']['contacts']>0
assert b['source']['trail']['stamps']==c['source']['trail']['stamps']>0
assert b['source']['trail']['airborne_writes']==c['source']['trail']['airborne_writes']==0
for r in (b,c):
 assert r['common_near_added']==r['common_near_removed']==r['common_near_lod_changed']==0
 assert r['mark']['pressure_material_ab']['same_actual_state']
 assert r['mark']['mid_amount']<r['mark']['stored']
assert not b['mark']['pressure_material_ab']['preserve_captured'] and c['mark']['pressure_material_ab']['preserve_captured']
for k in ('point','ground_witness_pose','ground_witness_tire','ground_witness_uv','ground_witness_loaded_edge_uv','ground_witness_time','ground_witness_amount','mid_age_s','mid_amount','stored'):
 assert b['mark'][k]==c['mark'][k],k
for k in ('atlas_sha256','index_sha256','actual_game_time','actual_atlas_time','actual_stamps'):
 assert b['mark']['pressure_material_ab'][k]==c['mark']['pressure_material_ab'][k],k
if c['mapped_review']:
 assert b['mapped_contact_classes']==c['mapped_contact_classes'] and c['mapped_contact_classes']
def frame(path,name):
 im=Image.open(path/'frames'/name).convert('RGB');assert im.size==(1280,720)
 return np.asarray(im,dtype=np.float64)
for path in (args.baseline,args.candidate):frame(path,'04-actual-recovery-diagnostic.png')
original=frame(args.candidate,'05-pressure-original.png')
soft=frame(args.candidate,'06-pressure-leaf-preserve.png')
off=frame(args.candidate,'07-pressure-off.png')
w,h=1280,720;u,v=c['mark']['ground_witness_uv'];edges=c['mark']['ground_witness_loaded_edge_uv']
width=math.dist((edges[0][0]*w,edges[0][1]*h),(edges[1][0]*w,edges[1][1]*h))
radius=max(12,min(220,math.ceil(width*.65)));cx,cy=round(u*w),round(v*h)
x0,y0,x1,y1=max(0,cx-radius),max(0,cy-radius),min(w,cx+radius+1),min(h,cy+radius+1)
o=original[y0:y1,x0:x1];s=soft[y0:y1,x0:x1];f=off[y0:y1,x0:x1]
diff0=np.abs(o-f);diff1=np.abs(s-f)
mask0=diff0.max(axis=2)>=4;mask1=diff1.max(axis=2)>=4
n0,n1=int(mask0.sum()),int(mask1.sum())
luma=np.array([.2126,.7152,.0722]);y0_=o@luma;y1_=s@luma;yf=f@luma
dark0=float(np.maximum(yf-y0_,0).mean());dark1=float(np.maximum(yf-y1_,0).mean())
overlap=int((mask0&mask1).sum())
r=max(3,math.ceil(width*.15));center_mask=mask1[max(0,cy-y0-r):min(mask1.shape[0],cy-y0+r+1),max(0,cx-x0-r):min(mask1.shape[1],cx-x0+r+1)]
assert n0>=8 and dark0>.1, 'original actual pressure not visibly measured'
assert dark1<.90*dark0, ('expected meaningful reduction in dark stripe',dark0,dark1)
assert n1>=max(8,math.ceil(.1*n0)), ('retained real footprint too faint',n0,n1)
assert overlap>=math.ceil(.6*n1), ('retained pressure footprint not coherent with original',overlap,n1)
assert int(center_mask.sum())>=3, 'retained appearance missing at actual projected contact center'
assert float(diff1.mean())>=.10*float(diff0.mean()), 'pressure appearance effectively erased'
print(json.dumps({'scope':'actual same-state native pressure material triple numeric gate; human visual/performance acceptance remains required','actual_source':c['route'],'actual_physical_rows':len(c['trace']),'exact_full_atlas':c['rgba_atlas_sha256'],'exact_full_index':c['page_index_sha256'],'actual_loaded_width_m':c['mark']['last']['width_m'],'projected_width_px':width,'crop':[x0,y0,x1,y1],'original_changed_pixels':n0,'retained_changed_pixels':n1,'overlap_pixels':overlap,'retained_center_pixels':int(center_mask.sum()),'mean_display_darkening_original':dark0,'mean_display_darkening_retained':dark1,'recovery_amount':c['mark']['mid_amount'],'recovery_age_s':c['mark']['mid_age_s']},indent=2))
