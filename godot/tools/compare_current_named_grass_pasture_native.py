"""Held actual native pasture pressure + grass-only coverage verifier. No art acceptance."""
from __future__ import annotations
import argparse,hashlib,json,math,pathlib
from PIL import Image,ImageChops,ImageStat
from verify_current_named_grass_native_pngs import decode_exact,difference
ARMS=('stock','photo-form','pasture','negative')
STATES={'on':'pressure_on','off':'same_state_uploaded_pages_masked_off','restored':'pressure_restored'}
PHYSICAL='d549dc666c5c42fb4b5d2e8f318e688f66f59198ca14cbd9ccf3b77100a7fab7'
FULL_HEADLESS='05269202a5e13ca121e499e850603f262b22ab5edcdccbb40e8e6e4521d51800'
RGB='dcd7516a1855aa78880ff49835adff0d8b26a6d2dcce88877abdba0bb519e89e'
ALPHA='5ee298e36ccf43cea91ccc15a7d3d370b6d0bb46807a0c5f24da0189a2d4afa4'
KEYS=('revision','physics','camera_transform','camera_eye','camera_target','camera_fov','contact_screen_uv','logical_viewport','source_contact','atlas_sha','index_sha','uploaded_gpu_atlas_sha','uploaded_gpu_index_sha','atlas','occupancy','viewport_scale','viewport_msaa','viewport_taa','window_size','gpu','renderer','driver','api','uploaded_amount','image_size')
COVER_KEYS=('actual_grass_nodes','actual_inspection_camera','actual_inspection_fov','actual_inspection_near','actual_inspection_far','shared_world','gameplay_camera_still_current')
def decode_alpha(path,record):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==record['png_sha256']
    with Image.open(path) as raw:
        assert raw.format=='PNG';raw.verify()
    with Image.open(path) as raw:
        raw.load();assert raw.mode=='RGBA' and raw.size==(1280,720)
        alpha=raw.getchannel('A')
    lo,hi=alpha.getextrema();assert lo==0 and hi>127,'RED actual native grass-only alpha framebuffer lacks transparent and opaque coverage'
    return alpha
def read_arm(root,arm,revision):
    native=json.loads((root/'review-pending.json').read_text());decoded=json.loads((root/'independent-decoded-comparison.json').read_text())
    assert native['revision']==revision and native['appearance_arm']==arm and native['actual_native_frame_integrity_pass'] and native['actual_grass_coverage_frame_integrity_pass'] and native['physical_sha256']==PHYSICAL and native['physical_rows']==43 and native['full_120_headless_sha256']==FULL_HEADLESS
    assert native['human_visual_review_pending'] and not native['production_promotion']
    assert decoded['revision']==revision and decoded['fully_decoded_images']==3 and not decoded['visual_acceptance']
    logs=(root/'actual-full.log').read_text(errors='replace').splitlines();rows=[line for line in logs if line.startswith('CURRENT PHYSICAL ')]
    assert len(rows)==43 and hashlib.sha256(('\n'.join(rows)+'\n').encode()).hexdigest()==PHYSICAL
    images={};metas={};coverage={};cvmeta={}
    for state,expected in STATES.items():
        m=json.loads((root/f'grass-current-{state}.json').read_text());metas[state]=m
        assert m['revision']==revision and m['visual_state']==expected and m['image_size']==[1280,720]
        images[state]=decode_exact(root/f'grass-current-{state}.png',[1280,720],m['png_sha256'])
        app=m['leaf_appearance'];pos=arm=='pasture';assert app['valid'] and app['arm']==arm and app['leaf_active']==(arm!='stock') and app['form_active']==(arm!='stock')
        core='res://shaders/regional_open_grass.gdshader' if arm=='stock' else 'res://shaders/regional_open_grass_leaf_form.gdshader';close='res://shaders/regional_open_grass_pasture.gdshader' if pos else core
        assert app['actual_core_shader_path']==core and app['actual_close_shader_path']==close and app['optional_pasture_shader_cached']==pos
        assert m['occupancy']['allocated_shader_counts']==({core:5590,close:41403} if pos else {core:46993}) and m['occupancy']['count']==24996
        assert [x['role'] for x in app['models']]==[10,11,12] and [x['triangles'] for x in app['models']]==([3,5,7] if pos else [3,5,5])
        assert m['native_gpu_backed_multimesh_samples']['actual_close_mesh_hashes']==[app['models'][2]['geometry_sha256']] and app['actual_texture_base_rgb_sha256']==('' if arm=='stock' else RGB)
        assert m['uploaded_amount']>.05 and m['source_contact']['solver']['solver_tick']==34 and m['physics']['game_tick']==44
        if pos:assert app['actual_pasture_alpha_base_l8_sha256']==ALPHA and app['actual_pasture_alpha_mips']==8
        else:assert not app['actual_pasture_alpha_base_l8_sha256'] and app['actual_pasture_alpha_mips']==0
        assert all(m['renderer_counters'][k]>0 for k in ('objects','primitives','draw_calls'))
        cm=json.loads((root/f'grass-coverage-{state}.json').read_text());cvmeta[state]=cm
        assert cm['revision']==revision and cm['visual_state']==state and cm['shared_world'] and cm['gameplay_camera_still_current'] and cm['actual_grass_nodes']>0
        assert cm['actual_inspection_camera']==m['camera_transform'] and cm['actual_inspection_fov']==m['camera_fov'] and cm['shader_pages_sha']==m['shader_pages_sha']
        assert all(cm[k]==m[k] for k in KEYS+('leaf_appearance','native_gpu_backed_multimesh_samples'))
        coverage[state]=decode_alpha(root/f'grass-coverage-{state}.png',cm)
    assert all(m[k]==metas['on'][k] for m in metas.values() for k in KEYS+('leaf_appearance','native_gpu_backed_multimesh_samples'))
    assert metas['on']['shader_pages_sha']==metas['restored']['shader_pages_sha']!=metas['off']['shader_pages_sha']
    assert all(m[k]==cvmeta['on'][k] for m in cvmeta.values() for k in COVER_KEYS)
    return metas,images,native,coverage,cvmeta
def repeat_confirmed(a,b,ar,br):
    delta=lambda x,y:[max(p) for p in ImageChops.difference(x,y).getdata()]
    p=delta(a,b);q=delta(ar,br); da=delta(a,ar);db=delta(b,br)
    count=sum(min(x,y)>max(u,v)+8 for x,y,u,v in zip(p,q,da,db))
    return {'pixels':len(p),'confirmed_gt_same_arm_drift_plus8':count,'fraction':count/len(p),'baseline_to_pasture':difference(a,b),'baseline_repeat':difference(a,ar),'pasture_repeat':difference(b,br),'restored_pair':difference(ar,br)}
def occupied(alpha,box):return sum(x>127 for x in alpha.crop(box).getdata())
def alpha_area(alpha,box):
    p=list(alpha.crop(box).getdata());return {'opaque_pixels_gt127':sum(x>127 for x in p),'alpha_weighted_equivalent_pixels':sum(p)/255.,'alpha_fraction':sum(p)/(255.*len(p)),'total_pixels':len(p)}
def pressure_alpha(coverage,box):
    delta=lambda a,b:list(ImageChops.difference(a.crop(box),b.crop(box)).getdata())
    p=delta(coverage['on'],coverage['off']);q=delta(coverage['restored'],coverage['off']);d=delta(coverage['on'],coverage['restored'])
    return {'pixels':len(p),'confirmed_pressure_delta_gt_repeat_plus8':sum(min(x,y)>z+8 for x,y,z in zip(p,q,d)),'on_opaque_pixels':occupied(coverage['on'],box),'off_opaque_pixels':occupied(coverage['off'],box),'restored_opaque_pixels':occupied(coverage['restored'],box)}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for arm in ARMS:p.add_argument('--'+arm,required=True,type=pathlib.Path)
    p.add_argument('--expected-revision',required=True);p.add_argument('--output',required=True,type=pathlib.Path);a=p.parse_args()
    roots={'stock':a.stock,'photo-form':a.photo_form,'pasture':a.pasture,'negative':a.negative};D={k:read_arm(v,k,a.expected_revision) for k,v in roots.items()}
    m0,i0,n0,c0,cm0=D['photo-form'];m1,i1,n1,c1,cm1=D['pasture'];m2,i2,n2,c2,cm2=D['negative']
    for arm,(m,im,n,cv,cm) in D.items():
        assert all(m0['on'][k]==m['on'][k] for k in KEYS if k!='occupancy'),'RED exact cross-arm source/camera/physical/renderer state differs'
        a0=dict(m0['on']['occupancy']);a1=dict(m['on']['occupancy']);s0=a0.pop('allocated_shader_counts');s1=a1.pop('allocated_shader_counts');assert sum(s0.values())==sum(s1.values())==46993 and a0==a1
        assert n0['actual_selected_software_vulkan']==n['actual_selected_software_vulkan']
        assert all(m0['on']['native_gpu_backed_multimesh_samples'][k]==m['on']['native_gpu_backed_multimesh_samples'][k] for k in ('parts','samples','mismatches','max_delta_m'))
        assert all(cm0['on'][k]==cm['on'][k] for k in COVER_KEYS)
    g0=m0['on']['leaf_appearance']['models'];g1=m1['on']['leaf_appearance']['models'];g2=m2['on']['leaf_appearance']['models']
    assert g0==g2 and g0[:2]==g1[:2] and g0[2]['geometry_sha256']!=g1[2]['geometry_sha256']
    gs=D['stock'][0]['on']['leaf_appearance']['models'];assert gs[:2]==g0[:2] and gs[2]['geometry_sha256']==gs[1]['geometry_sha256']
    u,v=m0['on']['contact_screen_uv'];assert all(math.isfinite(x) and 0<=x<1 for x in (u,v))
    w,h=i0['on'].size;x,y=round(w*u),round(h*v);roi=(max(0,x-64),max(0,y-64),min(w,x+65),min(h,y+65))
    foreground=(220,380,1070,620) # fixed actual close foreground in prior raw board; no HUD in grass-only view
    counts={arm:{s:occupied(cv[s],foreground) for s in STATES} for arm,(m,im,n,cv,cm) in D.items()}
    assert all(0<num<(foreground[2]-foreground[0])*(foreground[3]-foreground[1]) for d in counts.values() for num in d.values())
    control_drift=max(abs(counts['photo-form']['on']-counts['negative']['on']),abs(counts['photo-form']['on']-counts['photo-form']['restored']),abs(counts['negative']['on']-counts['negative']['restored']))
    areas={arm:{s:alpha_area(cv[s],foreground) for s in STATES} for arm,(m,im,n,cv,cm) in D.items()}
    weighted={arm:{s:r['alpha_weighted_equivalent_pixels'] for s,r in d.items()} for arm,d in areas.items()}
    weighted_drift=max(abs(weighted['photo-form']['on']-weighted['negative']['on']),abs(weighted['photo-form']['on']-weighted['photo-form']['restored']),abs(weighted['negative']['on']-weighted['negative']['restored']))
    coverage_non_regression=counts['pasture']['on']>=min(counts['photo-form']['on'],counts['negative']['on'])-control_drift and weighted['pasture']['on']>=min(weighted['photo-form']['on'],weighted['negative']['on'])-weighted_drift
    pressures={arm:pressure_alpha(cv,roi) for arm,(m,im,n,cv,cm) in D.items()}
    pressure_visible=all(row['confirmed_pressure_delta_gt_repeat_plus8']>0 for row in pressures.values())
    full=repeat_confirmed(i0['on'],i1['on'],i0['restored'],i1['restored'])
    contact=repeat_confirmed(*(im.crop(roi) for im in (i0['on'],i1['on'],i0['restored'],i1['restored'])))
    technical=contact['fraction']>=.01 and full['confirmed_gt_same_arm_drift_plus8']>0
    report={'revision':a.expected_revision,'fully_decoded_main_images':12,'fully_decoded_actual_grass_only_alpha_images':12,'native_early_rows_each':43,'physical_sha256':PHYSICAL,'full_120_headless_reference_sha256':FULL_HEADLESS,'actual_source_pose_atlas_gpu_roots_exact':True,'actual_close_geometry_distinct_7tri_and_negative_exact':True,'alpha_source_raw_sha256':ALPHA,'actual_unoccluded_grass_only_foreground_roi_xyxy':foreground,'actual_alpha_occupied_pixels':counts,'actual_alpha_projected_areas':areas,'actual_alpha_weighted_control_drift':weighted_drift,'actual_control_occupancy_drift_pixels':control_drift,'actual_pasture_coverage_non_regression':coverage_non_regression,'actual_pressure_roi_xyxy':roi,'actual_grass_only_pressure_alpha':pressures,'actual_visible_compression_above_repeat_drift':pressure_visible,'actual_full_color_delta':full,'actual_contact_color_delta':contact,'actual_technical_color_change':technical,'human_visual_review_pending':True,'visual_acceptance':False,'production_promotion':False}
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
    if not (coverage_non_regression and pressure_visible and technical):raise SystemExit('RED: actual close alpha coverage/compression/color diagnostic did not meet source-matched gate; no art acceptance')
if __name__=='__main__':main()
