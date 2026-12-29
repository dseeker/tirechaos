"""INACTIVE pair verifier: actual full decoded baseline/photo-form frames, not automatic visual acceptance."""
from __future__ import annotations
import argparse, hashlib, json, math, pathlib
from PIL import Image, ImageChops, ImageStat
from verify_current_named_grass_native_pngs import decode_exact, difference

ARMS=('baseline','photo-form')
STATES={'on':'pressure_on','off':'same_state_uploaded_pages_masked_off','restored':'pressure_restored'}
PHYSICAL='d549dc666c5c42fb4b5d2e8f318e688f66f59198ca14cbd9ccf3b77100a7fab7'
FULL_HEADLESS='05269202a5e13ca121e499e850603f262b22ab5edcdccbb40e8e6e4521d51800'
RGB='dcd7516a1855aa78880ff49835adff0d8b26a6d2dcce88877abdba0bb519e89e'
KEYS=('revision','physics','camera_transform','camera_eye','camera_target','camera_fov','contact_screen_uv','logical_viewport','source_contact','atlas_sha','index_sha','uploaded_gpu_atlas_sha','uploaded_gpu_index_sha','atlas','occupancy','viewport_scale','viewport_msaa','viewport_taa','window_size','gpu','renderer','driver','api','uploaded_amount','image_size')
def read_arm(root,arm,revision):
    native=json.loads((root/'review-pending.json').read_text())
    decoded=json.loads((root/'independent-decoded-comparison.json').read_text())
    assert native['revision']==revision and native['appearance_arm']==arm and native['actual_native_frame_integrity_pass'] and native['physical_sha256']==PHYSICAL and native['physical_rows']==43 and native['full_120_headless_sha256']==FULL_HEADLESS
    assert native['human_visual_review_pending'] and not native['production_promotion']
    assert decoded['revision']==revision and decoded['fully_decoded_images']==3 and not decoded['visual_acceptance']
    logs=(root/'actual-full.log').read_text(errors='replace').splitlines()
    rows=[line for line in logs if line.startswith('CURRENT PHYSICAL ')]
    assert len(rows)==43 and hashlib.sha256(('\n'.join(rows)+'\n').encode()).hexdigest()==PHYSICAL
    images={}; metas={}
    for state,expected in STATES.items():
        m=json.loads((root/f'grass-current-{state}.json').read_text());metas[state]=m
        assert m['revision']==revision and m['visual_state']==expected and m['image_size']==[1280,720]
        images[state]=decode_exact(root/f'grass-current-{state}.png',[1280,720],m['png_sha256'])
        app=m['leaf_appearance'];assert app['valid'] and app['arm']==arm
        assert app['leaf_active']==(arm=='photo-form') and app['form_active']==(arm=='photo-form')
        expected_shader='res://shaders/regional_open_grass_leaf_form.gdshader' if arm=='photo-form' else 'res://shaders/regional_open_grass.gdshader'
        assert app['actual_shader_path']==expected_shader and app['optional_shader_cached']==(arm=='photo-form')
        assert m['occupancy']['allocated_shader_counts']=={expected_shader:46993} and m['occupancy']['count']==24996
        assert [x['role'] for x in app['models']]==[10,11,12] and [x['triangles'] for x in app['models']]==[3,5,5]
        assert m['native_gpu_backed_multimesh_samples']['actual_close_mesh_hashes']==[app['models'][2]['geometry_sha256']]
        if arm=='photo-form':
            assert app['actual_texture_base_rgb_sha256']==RGB
            assert len(app['models'][2]['uv_knots'])==4 and all(math.isclose(a,b,abs_tol=1e-6) for a,b in zip(app['models'][2]['uv_knots'],[0.,.19,.63,1.]))
        else:
            assert not app['actual_texture_base_rgb_sha256']
        assert all(m['renderer_counters'][k]>0 for k in ('objects','primitives','draw_calls'))
    assert all(m[k]==metas['on'][k] for m in metas.values() for k in KEYS+('leaf_appearance','native_gpu_backed_multimesh_samples'))
    assert metas['on']['shader_pages_sha']==metas['restored']['shader_pages_sha']!=metas['off']['shader_pages_sha']
    return metas,images,native
def repeat_confirmed(a,b,ar,br):
    # For each pixel require cross-arm effect in BOTH pairs to exceed
    # either same-arm restored-state temporal drift by >8 RGB levels.
    delta=lambda x,y:[max(p) for p in ImageChops.difference(x,y).getdata()]
    p=delta(a,b);q=delta(ar,br); da=delta(a,ar);db=delta(b,br)
    count=sum(min(x,y)>max(u,v)+8 for x,y,u,v in zip(p,q,da,db))
    return {'pixels':len(p),'confirmed_gt_same_arm_drift_plus8':count,'fraction':count/len(p),'baseline_to_photo':difference(a,b),'baseline_repeat':difference(a,ar),'photo_repeat':difference(b,br),'restored_pair':difference(ar,br)}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--baseline',required=True,type=pathlib.Path);p.add_argument('--photo-form',required=True,type=pathlib.Path);p.add_argument('--expected-revision',required=True);p.add_argument('--output',required=True,type=pathlib.Path);a=p.parse_args()
    roots={'baseline':a.baseline,'photo-form':a.photo_form}
    data={name:read_arm(roots[name],name,a.expected_revision) for name in ARMS}
    m0,i0,n0=data['baseline'];m1,i1,n1=data['photo-form']
    assert all(m0['on'][k]==m1['on'][k] for k in KEYS if k!='occupancy'),'RED exact cross-arm source/camera/physical/renderer state differs'
    o0=dict(m0['on']['occupancy']);o1=dict(m1['on']['occupancy']);d0=o0.pop('allocated_shader_counts');d1=o1.pop('allocated_shader_counts');assert sum(d0.values())==sum(d1.values())==46993 and o0==o1,'RED exact root allocations differ apart from proven expected shader resource path'
    assert n0['actual_selected_software_vulkan']==n1['actual_selected_software_vulkan'],'RED actual selected software device mismatch'
    for k in ('parts','samples','mismatches','max_delta_m'):
        assert m0['on']['native_gpu_backed_multimesh_samples'][k]==m1['on']['native_gpu_backed_multimesh_samples'][k],'RED actual native root transform samples differ'
    g0=m0['on']['leaf_appearance']['models'];g1=m1['on']['leaf_appearance']['models']
    assert g0[:2]==g1[:2] and g0[2]['vertices']==g1[2]['vertices'] and g0[2]['geometry_sha256']!=g1[2]['geometry_sha256'],'RED source close mesh changes not uniquely matched'
    u,v=m0['on']['contact_screen_uv'];assert all(math.isfinite(x) and 0<=x<1 for x in (u,v))
    w,h=i0['on'].size;x,y=round(w*u),round(h*v)
    box=(max(0,x-64),max(0,y-64),min(w,x+65),min(h,y+65))
    full=repeat_confirmed(i0['on'],i1['on'],i0['restored'],i1['restored'])
    roi=repeat_confirmed(*(im.crop(box) for im in (i0['on'],i1['on'],i0['restored'],i1['restored'])))
    # Technical visual-change threshold, intentionally not a beauty metric.
    # This can legitimately fail if the actual fixed view is occluded by spray.
    useful=roi['fraction']>=.01 and full['confirmed_gt_same_arm_drift_plus8']>0
    report={'revision':a.expected_revision,'fully_decoded_images':6,'dimensions':[w,h],'actual_native_early_physical_rows_each':43,'physical_sha256':PHYSICAL,'full_120_headless_reference_sha256':FULL_HEADLESS,'actual_pose_source_root_gpu_exact_cross_arm':True,'actual_close_geometry_distinct_same_budget':True,'actual_positive_texture_base_rgb_sha256':RGB,'projected_contact_uv':[u,v],'actual_raster_contact_roi_xyxy':box,'full':full,'contact_roi':roi,'predeclared_technical_change_threshold':{'roi_fraction_confirmed_min':.01,'both_cross_arm_pairs_exceed_each_same_arm_restored_drift_plus8':True},'technical_change_pass':useful,'human_visual_review_pending':True,'visual_acceptance':False,'production_promotion':False}
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
    if not useful:raise SystemExit('RED: actual photographed leaf effect at fixed contact insufficient versus restored-state drift; preserve all raw, do not claim visual acceptance')
if __name__=='__main__':main()
