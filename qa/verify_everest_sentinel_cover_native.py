#!/usr/bin/env python3
"""Verify actual native independent three arms. Pixel differences not aesthetic approval."""
import argparse,hashlib,json,re
from pathlib import Path
import numpy as np
from PIL import Image
ARMS=('stock','positive','negative')
LABELS=('snow','bare','unknown')
RAW='71cf85021849c249ea7c242b2d63729ccbc419eb1bc777c643271883e1bdd86a'
HIST_SOURCE_PHYS='5234f558d6cb371002bd915dff5f4baff463ec8e11be4cf578e67e6c74fdf9b2'
KEYS={'name','source_center_class','source_center_weight','source_center_stock_visual_exposed','source_center_candidate_visual_exposed','source_center_world','eye','aim','camera_forward','min_DEM_los_clearance_m','fov','focal_mm','target_uv','physics','viewport','actual_framebuffer'}
def check(ok,msg):
    if not ok:raise AssertionError(msg)
def verify(root):
    reports={a:json.loads((root/a/'report.json').read_text()) for a in ARMS}
    stock=reports['stock']
    images={}
    for arm,q in reports.items():
        check(q['arm']==arm and q['renderer']=='forward_plus' and q['driver']=='vulkan' and q['selected_cpu_index']>=0 and re.search('llvmpipe|lavapipe',q['adapter'],re.I),arm+' native actual adapter')
        check(q['no_launch_no_score'] and q['terrain_only_fixed_camera_diagnostic'] and not q['visual_acceptance'],arm+' actual labeled diagnostic, no gameplay claim')
        check(q['terrain']==stock['terrain'] and q['targets']==stock['targets'] and q['lighting']==stock['lighting'],arm+' exact complete source geometry, target placements, lighting')
        check(q['terrain']['count']==64 and q['terrain']['triangles']==131072 and q['targets']=={'count':1521,'sha256':'d6a775a509e06b9d2cc0618d7881c865bcd0e07190e3ae7a757a091a47b7939f'},arm+' whole survey source field')
        check(q['terrain']['dem_sha256']=='84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2' and q['terrain']['geology_sha256']=='b4871ac73e199a033e99e0b5aa559340a1610a7e198136a412b2174f7ab40da5',arm+' actual exact geographic source')
        check(q['source_binding']=={'actual_active':arm=='positive','actual_resource_raw_sha256':RAW if arm=='positive' else '','dimensions':[769,769] if arm=='positive' else []},arm+' actual GPU texture readback')
        check([r['source_center_class'] for r in q['rows']]==list(LABELS),arm+' exact source classes')
        check({p.name for p in (root/arm).glob('*.png')}=={f'geographic-{x}.png' for x in LABELS},arm+' all3 actual native PNGs')
        for i,r in enumerate(q['rows']):
            s=stock['rows'][i]
            check({k:r[k] for k in KEYS}=={k:s[k] for k in KEYS},arm+' exact per-view position/lighting source and physical collider witness')
            check(r['physics']['count']>0 and r['physics']['triangles']==r['physics']['count']*2048 and r['min_DEM_los_clearance_m']>1,arm+' actual physical terrain resident and source LOS')
            check(r['actual_framebuffer']==[960,540] and r['viewport']==[960,540] and max(abs(x-.5) for x in r['target_uv'])<1e-4,arm+' actual camera projection')
            old,new,active=(r['source_center_stock_visual_exposed'],r['source_center_candidate_visual_exposed'],r['source_center_active_visual_exposed'])
            check((new<old-.02 if i==0 else (new>old+.02 if i==1 else new==old)) and active==(new if arm=='positive' else old),arm+' actual source policy center')
            p=root/arm/r['name'];raw=p.read_bytes()
            check(hashlib.sha256(raw).hexdigest()==r['sha256'],arm+' actual image digest')
            with Image.open(p) as im: a=np.asarray(im.convert('RGB'),dtype=np.uint8)
            check(a.shape==(540,960,3) and np.std(a)>5,arm+' actual framebuffer nonempty')
            images[arm,i]=(raw,a)
    changes={}
    for i,name in enumerate(LABELS):
        b,a=images['stock',i];n,z=images['negative',i];p,c=images['positive',i]
        check(b==n and np.array_equal(a,z),name+' exact stock/explicit negative native PNG bytes')
        diff=np.abs(a.astype(np.int16)-c.astype(np.int16));roi=diff[180:360,320:640]
        changes[name]={'whole_mean_absolute_rgb':float(diff.mean()),'whole_fraction_pixels_any_rgb_change_ge8':float((diff.max(2)>=8).mean()),'center_roi_mean_absolute_rgb':float(roi.mean()),'center_roi_fraction_pixels_any_rgb_change_ge8':float((roi.max(2)>=8).mean()),'stock_sha256':hashlib.sha256(b).hexdigest(),'positive_sha256':hashlib.sha256(p).hexdigest(),'negative_sha256':hashlib.sha256(n).hexdigest()}
        if name!='unknown':check(b!=p and np.any(roi>0),name+' actual changed central frame, no art acceptance threshold')
    return {'native_source_diagnostic_pass':True,'visual_acceptance':False,'actual_9_images':True,'actual_prior_local_source_physical_sha256':HIST_SOURCE_PHYS,'scope':'fixed matched terrain only; no gameplay, photoreal, or hardware GPU claim','changes':changes,'exact_stock_negative_native_3_of_3':True}
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('raw',type=Path);p.add_argument('--out',type=Path);a=p.parse_args()
    q=verify(a.raw);s=json.dumps(q,sort_keys=True,indent=2)+'\n';print(s,end='')
    if a.out:a.out.write_text(s)
