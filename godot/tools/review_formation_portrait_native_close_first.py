#!/usr/bin/env python3
"""Independent actual optical A/B with physical-depth regions and equal TAA settling.
Never pass from telemetry alone or treat a photographed scene as a rendered fixture.
"""
import argparse
import hashlib
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ap=argparse.ArgumentParser();ap.add_argument('--capture',type=Path,required=True);a=ap.parse_args()
root=a.capture;d=json.loads((root/'native-optics-proof.json').read_text())
assert d['close_first'] and not d['wide_rendered_this_run'] and d['existing_actual_wide_artifact']==18071096133 and not d['rows']['wide']['image']['rendered']
assert d['rendered'] and not d['preflight'] and d['renderer']=='forward_plus' and d['physical_units'],d
assert d['actual_public_equivalent_inputs'] and d['no_record_profile'] and d['actual_mapped_stage'] in ('dolomite_survey','irish_mapped') and d['actual_legal_tire_id']=='luxury_car' and d['checks']>=7 and d['failures']==0 and d['continued_motion_m']>3.0,d
close=d['rows']['close'];wide=d['rows']['wide'];diag=d['rows']['diagnostic'];depth=close['depth']
assert diag['physical_camera_exact'] and diag['ev_invariant'] and diag['diagnostic_not_live_footage'],diag
orig=diag['actual_close'];f9=diag['actual_f9'];rest=diag['actual_restored_close']
assert orig==rest and orig['focal_mm']==f9['focal_mm'] and orig['focus_m']==f9['focus_m'] and orig['iso']==f9['iso'] and orig['exposure_multiplier']==f9['exposure_multiplier']
assert orig['aperture_f']<3.8 and abs(f9['aperture_f']-9.0)<1e-4 and abs(orig['ev100']-f9['ev100'])<.0002
assert close['full_tire'] and wide['full_tire'] and close['actual_attributes']['focal_mm']>52.0 and wide['actual_attributes']['focal_mm']<29.5
if d['actual_mapped_stage']=='dolomite_survey':
 assert depth['near_cells']>=3 and depth['very_far_cells']>=30 and depth['engine_predicted_infinite_radius_px']>=3.3 and depth['subject_height_ratio']>=.42,depth
else:
 assert depth['foreground_cells']>=16 and depth['very_far_cells']>=14 and depth['engine_predicted_infinite_radius_px']>=4.8 and depth['subject_height_ratio']>=.48,depth
for row in (close,wide):
 c=row['formation']['cameraman']
 assert row['taa_enabled'] and row['effective_world_camera_attributes'] and c['sphere_clear'] and c['fallback_count']==c['recovery_count']==c['unresolved_count']==0,row

# Three actual independently captured viewport frames after equal 12-frame TAA settling.
# Retain every raw PNG; median only for measurement, not advertised as gameplay.
def load(meta):
 assert meta['rendered'] and meta['settle_frames']==12 and len(meta['samples'])==3,meta
 ims=[]
 for m in meta['samples']:
  assert m['rendered'] and m['resolution']==[1280,720],m
  p=root/m['file'];assert hashlib.sha256(p.read_bytes()).hexdigest()==m['sha256'],p
  im=Image.open(p).convert('RGB');assert im.size==(1280,720);ims.append(im)
 return ims
images={k:load(v) for k,v in {'close':close['image'],'f9':diag['f9_image'],'repeat':diag['restored_image']}.items()}
arrays={k:np.stack([np.asarray(im,dtype=np.float64)/255.0 for im in ims]) for k,ims in images.items()}
lum={k:np.dot(v,[.2126,.7152,.0722]) for k,v in arrays.items()};med={k:np.median(v,axis=0) for k,v in lum.items()}
A=(med['close']+med['repeat'])*.5;B=med['f9'];h,w=A.shape
xx,yy=np.meshgrid(np.arange(w)/w,np.arange(h)/h);x0,y0,x1,y1=close['bounds_uv']
# Predetermined depth tiles, actual collision rays, not cherry-picked from result images.
far=np.zeros_like(A,dtype=bool);near=far.copy();foreground=far.copy();grid_w,grid_h=depth['grid_width'],depth['grid_height'];focus=depth['focus_m']
for ix,iy,z in depth['grid_cells']:
 if z>focus*2.0:mask=far
 elif z<focus*.85:mask=near
 elif z<focus*1.05:mask=foreground
 else:continue
 # Central tile area, leave geometric cell boundaries and depth discontinuities out.
 mask|=(xx>(ix+.1)/grid_w)&(xx<(ix+.9)/grid_w)&(yy>(iy+.1)/grid_h)&(yy<(iy+.9)/grid_h)
outside=~((xx>x0-.04)&(xx<x1+.04)&(yy>y0-.04)&(yy<y1+.04))
hud=(xx>.12)&(xx<.88)&(yy>.29)&(yy<.75);far&=outside&hud;near&=outside&hud;foreground&=outside&hud
assert int(far.sum())>=6000,'insufficient actual independent far-background area'
scene=hud&outside;subject=(xx>=x0)&(xx<=x1)&(yy>=y0)&(yy<=y1)
def grad(v):
 gy,gx=np.gradient(v);return np.hypot(gx,gy)
ga,gb=grad(A),grad(B)
def metric(mask,required=False):
 count=int(mask.sum());assert not required or count>1000,'insufficient real depth ROI'
 if count<100:return {'pixels':count,'separated':False,'insufficient':True}
 g1=float(ga[mask].mean());g2=float(gb[mask].mean());diff=float(np.abs(B[mask]-A[mask]).mean())
 repeat=float(np.abs(med['close'][mask]-med['repeat'][mask]).mean())
 intra=max(float(np.abs(v[:,mask]-med[k][mask]).mean()) for k,v in lum.items())
 noise=max(repeat,intra);ratio=g2/max(g1,1e-9)
 return {'pixels':count,'close_mean_gradient':g1,'f9_mean_gradient':g2,'f9_to_close_gradient_ratio':ratio,'aperture_mean_abs_luma_delta':diff,'repeat_mean_abs_luma_delta':repeat,'within_arm_temporal_mean_delta':intra,'noise_bound':noise,'separated':bool(ratio>=1.025 and diff>=max(.0015,1.7*noise))}
metrics={'ray_far_background':metric(far,True),'ray_near_out_of_focus':metric(near),'ray_foreground_in_focus':metric(foreground, d['actual_mapped_stage']=='irish_mapped'),'scene_background':metric(scene,True),'subject':metric(subject,True)}
subject_ratio=metrics['subject']['f9_to_close_gradient_ratio'];foreground_ratio=metrics['ray_foreground_in_focus'].get('f9_to_close_gradient_ratio',1.0);separated=metrics['ray_far_background']['separated'] and .55<=subject_ratio<=1.60 and .55<=foreground_ratio<=1.60
report={'actual_native_rendered':True,'same_pose_focal_focus_and_ev_verified':True,'source_sha':d['source_sha'],'actual_camera_attributes_bound':True,'renderer':d['renderer'],'driver':d['driver'],'actual_mapped_stage':d['actual_mapped_stage'],'actual_legal_tire_id':d['actual_legal_tire_id'],'actual_close_aperture':orig['aperture_f'],'actual_focal_mm':orig['focal_mm'],'actual_focus_m':orig['focus_m'],'actual_f9_aperture':f9['aperture_f'],'actual_depth_scene':{k:v for k,v in depth.items() if k!='grid_cells'},'actual_settle_frames':12,'actual_samples_each':3,'background_visible_dof_separated_from_repeat':bool(separated),'metrics':metrics,'note':'Independent actual still diagnostic only; visually review every raw image. Thresholds retained at 1.025 gradient, .0015 minimum absolute separation and 1.7x repeat/within-arm noise.'}
(root/'native-optics-pixel-review.json').write_text(json.dumps(report,indent=2)+'\n')
board=Image.new('RGB',(1280,810),(19,23,29));draw=ImageDraw.Draw(board)
labels=[('close',f'Actual {d["actual_mapped_stage"]}, {orig["focal_mm"]:.1f}mm f/{orig["aperture_f"]:.2f}'),('f9',f'Exact same pose: {orig["focal_mm"]:.1f}mm f/9 matched EV'),('repeat','Restored close aperture, same frozen pose')]
for i,(k,label) in enumerate(labels):
 col=i%2;row=i//2;left=col*640;top=row*405
 board.paste(images[k][0].resize((640,360),Image.Resampling.LANCZOS),(left,top+36));draw.text((left+12,top+11),label,fill=(245,247,247))
draw.text((652,416),'Wide raw was captured separately; not repeated here',fill=(245,247,247))
board.save(root/'actual-portrait-native-board.jpg',quality=95)
print(json.dumps(report,indent=2))
if not separated:raise SystemExit('Actual depth-selected background DOF not separated from repeat/temporal noise; acceptance remains held')
