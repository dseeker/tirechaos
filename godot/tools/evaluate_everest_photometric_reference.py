#!/usr/bin/env python3
"""Future real HDR/LDR reference panel evaluator; no frame generation.
A report from this script is quantitative calibration QA, not visual acceptance.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
LUMA=np.array([.2126,.7152,.0722]);LEVELS=(.0,.18,.5,.8);ANGLES=(0,45,75)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def key(r,a):return f'r{int(round(r*100)):02d}_n{a:02d}'
def image_roi(im,box):
 x,y,w,h=map(int,box);assert w>=12 and h>=12 and x>=0 and y>=0 and x+w<=im.shape[1] and y+h<=im.shape[0];return im[y:y+h,x:x+w,:3]
def metrics(hdr,ldr,roi):
 h=image_roi(hdr,roi);l=image_roi(ldr,roi);assert np.isfinite(h).all() and np.min(h)>=-1e-5
 return {'hdr_linear_luma_median':float(np.median(h@LUMA)),'hdr_rgb_median':[float(v) for v in np.median(h.reshape(-1,3),axis=0)],'ldr_encoded_luma_median_8bit':float(np.median(l@LUMA)),'ldr_clip_high_percent':float(np.mean(np.any(l>=254,axis=2))*100),'ldr_clip_low_percent':float(np.mean(np.all(l<=1,axis=2))*100),'pixel_count':int(h.shape[0]*h.shape[1])}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('capture_manifest',type=Path);p.add_argument('out',type=Path);a=p.parse_args();d=a.capture_manifest.parent;m=json.loads(a.capture_manifest.read_text())
 assert m['schema']=='tire-chaos-everest-photometric-capture-v1' and m['actual_native_capture'] is True and m['renderer']=='forward_plus' and not m['headless'] and m['hdr_stage']=='POST_TRANSPARENT_before_builtin_postprocess' and m['hdr_encoding']=='linear_RGB_float' and m['same_camera_geometry_all_arms'] is True
 assert m['base_lighting']['sun_lux']==90000 and m['base_lighting']['aperture']==8 and m['base_lighting']['shutter_reciprocal']==800 and m['base_lighting']['iso']==100 and m['base_lighting']['tone_mapper']=='AGX'
 assert set(key(r,n) for n in ANGLES for r in LEVELS).issubset(m['panels']);assert 'base_sun' in m['arms'] and 'base_sky_only' in m['arms'];assert m['arms']['base_sun']['sun_energy']==1.0 and m['arms']['base_sky_only']['sun_energy']==0.0;assert m['arms']['base_sun']['shutter_reciprocal']==800 and m['arms']['base_sky_only']['shutter_reciprocal']==800;report={'schema':'tire-chaos-everest-photometric-evaluation-v1','capture_manifest_sha256':sha(a.capture_manifest),'source_capture_contract':m['hdr_stage'],'visual_acceptance':'separate actual human review required','arms':{},'tests':{},'pass':False}
 for name,arm in m['arms'].items():
  assert arm['aperture']==8 and arm['iso']==100 and arm['tone_mapper']=='AGX' and arm['sun_lux']==90000 and arm['sun_energy']==(0.0 if name=='base_sky_only' else 1.0)
  hp=d/arm['hdr_file'];lp=d/arm['ldr_file'];assert sha(hp)==arm['hdr_sha256'] and sha(lp)==arm['ldr_sha256'];hdr=np.load(hp,allow_pickle=False);ldr=np.asarray(Image.open(lp).convert('RGB')).astype('int16');assert hdr.dtype.kind=='f' and hdr.ndim==3 and hdr.shape[2]>=3 and hdr.shape[:2]==ldr.shape[:2]
  report['arms'][name]={k:metrics(hdr,ldr,roi) for k,roi in m['panels'].items()}
 sun=report['arms']['base_sun'];sky=report['arms']['base_sky_only'];good=True
 # Same-angle diffuse cards are expected to scale with known linear albedo.
 # Black-subtracted ratios eliminate small common offset. Actual HDR stage
 # may include pre-exposure; within-arm ratios remain invariant.
 for arm_name in ('base_sun','base_sky_only'):
  rows=report['arms'][arm_name]
  for n in ANGLES:
   zero=rows[key(.0,n)]['hdr_linear_luma_median'];ref=rows[key(.18,n)]['hdr_linear_luma_median']-zero;assert ref>0
   for r in (.5,.8):
    ratio=(rows[key(r,n)]['hdr_linear_luma_median']-zero)/ref;expected=r/.18;err=abs(ratio/expected-1);ok=err<=.08;good &= ok;report['tests'][f'{arm_name}_n{n}_r{r}']={'ratio':ratio,'expected':expected,'relative_error':err,'pass':ok}
 # Subtract exact sky-only arm from sun+sky reference for direct component;
 # both use identical geometry, camera and environment, sun energy zero ONLY.
 zero_s=sun[key(.0,0)]['hdr_linear_luma_median'];zero_k=sky[key(.0,0)]['hdr_linear_luma_median'];base=(sun[key(.5,0)]['hdr_linear_luma_median']-zero_s)-(sky[key(.5,0)]['hdr_linear_luma_median']-zero_k);assert base>0
 for n in (45,75):
  zero_s=sun[key(.0,n)]['hdr_linear_luma_median'];zero_k=sky[key(.0,n)]['hdr_linear_luma_median'];direct=(sun[key(.5,n)]['hdr_linear_luma_median']-zero_s)-(sky[key(.5,n)]['hdr_linear_luma_median']-zero_k);ratio=direct/base;expected=math.cos(math.radians(n));err=abs(ratio/expected-1);ok=err<=.12;good &= ok;report['tests'][f'direct_cos_n{n}']={'ratio':ratio,'expected':expected,'relative_error':err,'pass':ok}
 # Final post-tone-map numeric readability: no arbitrary whiteness target.
 # Test every actual bracket's reference capture, not infer exposure from HDR.
 for arm_name,rows in report['arms'].items():
  if arm_name=='base_sky_only':continue
  high=rows[key(.8,0)];gray=rows[key(.18,0)];ok=high['ldr_clip_high_percent']<=.1 and 5<gray['ldr_encoded_luma_median_8bit']<242 and gray['ldr_encoded_luma_median_8bit']<high['ldr_encoded_luma_median_8bit'];report['tests'][f'{arm_name}_ldr_reference_headroom']={'pass':ok,'high_clip_percent':high['ldr_clip_high_percent'],'gray_encoded_luma':gray['ldr_encoded_luma_median_8bit'],'high_encoded_luma':high['ldr_encoded_luma_median_8bit']}
 # The flat scanned albedo and full PBR snow panels are diagnostic only. Do
 # not force them to match a white reference or alter original source bytes.
 for name in ('snow_scan_flat','snow_scan_pbr'):
  if name in sun:report['tests'][name+'_diagnostic']={'hdr_linear_luma_ratio_to_r50':sun[name]['hdr_linear_luma_median']/sun[key(.5,0)]['hdr_linear_luma_median'],'ldr_encoded_luma':sun[name]['ldr_encoded_luma_median_8bit'],'no_automatic_gain_applied':True}
 report['raw_reference_pass']=bool(good);report['base_ldr_headroom_pass']=bool(report['tests']['base_sun_ldr_reference_headroom']['pass']);report['ldr_headroom_eligible_arms']=[name for name in report['arms'] if name!='base_sky_only' and report['tests'][f'{name}_ldr_reference_headroom']['pass']];report['pass']=bool(good and report['ldr_headroom_eligible_arms']);a.out.write_text(json.dumps(report,indent=2,sort_keys=True)+'\n');print(json.dumps(report,indent=2));return 0 if report['pass'] else 2
if __name__=='__main__':raise SystemExit(main())
