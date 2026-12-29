"""Held actual native pasture pressure + grass-only coverage verifier. No art acceptance."""
from __future__ import annotations
import argparse,hashlib,json,math,pathlib
from PIL import Image,ImageChops,ImageStat
from verify_current_named_grass_native_pngs import decode_exact,difference
ARMS=('stock','pasture','tillers','tillers-floor','floor-only','negative')
STATES={'on':'pressure_on','off':'same_state_uploaded_pages_masked_off','restored':'pressure_restored'}
PHYSICAL='d549dc666c5c42fb4b5d2e8f318e688f66f59198ca14cbd9ccf3b77100a7fab7'
FULL_HEADLESS='05269202a5e13ca121e499e850603f262b22ab5edcdccbb40e8e6e4521d51800'
RGB='dcd7516a1855aa78880ff49835adff0d8b26a6d2dcce88877abdba0bb519e89e'
ALPHA='5ee298e36ccf43cea91ccc15a7d3d370b6d0bb46807a0c5f24da0189a2d4afa4'
KEYS=('revision','physics','camera_transform','camera_eye','camera_target','camera_fov','contact_screen_uv','logical_viewport','source_contact','atlas_sha','index_sha','uploaded_gpu_atlas_sha','uploaded_gpu_index_sha','atlas','occupancy','viewport_scale','viewport_msaa','viewport_taa','window_size','gpu','renderer','driver','api','uploaded_amount','image_size')
COVER_KEYS=('actual_grass_nodes','actual_inspection_camera','actual_inspection_fov','actual_inspection_near','actual_inspection_far','shared_world','gameplay_camera_still_current','actual_inspection_taa','actual_root_taa_unchanged','actual_inspection_neutral_background')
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
        app=m['leaf_appearance'];stock=arm in ('stock','floor-only');pos=not stock;tiller=arm in ('tillers','tillers-floor');floor=arm in ('tillers-floor','floor-only')
        assert app['valid'] and app['arm']==arm and app['leaf_active']==pos and app['form_active']==pos and app['pasture_active']==pos and app['tillers_active']==tiller and app['floor_active']==floor
        core='res://shaders/regional_open_grass.gdshader' if stock else 'res://shaders/regional_open_grass_leaf_form.gdshader';close=core if stock else ('res://shaders/regional_open_grass_sward_tillers.gdshader' if tiller else 'res://shaders/regional_open_grass_pasture.gdshader')
        assert app['actual_core_shader_path']==core and app['actual_close_shader_path']==close
        assert m['occupancy']['allocated_shader_counts']==({core:46993} if stock else {core:5590,close:41403}) and m['occupancy']['count']==24996
        assert [x['role'] for x in app['models']]==([10,11,12,13] if tiller else [10,11,12]) and [x['triangles'] for x in app['models']]==([3,5,6,8] if tiller else ([3,5,7] if pos else [3,5,5]))
        gpu=m['native_gpu_backed_multimesh_samples']
        assert gpu['actual_close_mesh_hashes']==sorted(x['geometry_sha256'] for x in app['models'][2:]) and gpu['actual_group_allocations']==gpu['expected_group_allocations'] and gpu['mismatches']==0 and app['actual_texture_base_rgb_sha256']==('' if stock else RGB)
        assert app['actual_floor_shader']==('res://shaders/irish_mapped_landcover_sward_floor.gdshader' if floor else 'res://shaders/irish_mapped_landcover.gdshader')
        assert m['uploaded_amount']>.05 and m['source_contact']['solver']['solver_tick']==34 and m['physics']['game_tick']==44
        if pos:assert app['actual_pasture_alpha_base_l8_sha256']==ALPHA and app['actual_pasture_alpha_mips']==8
        else:assert not app['actual_pasture_alpha_base_l8_sha256'] and app['actual_pasture_alpha_mips']==0
        assert all(m['renderer_counters'][k]>0 for k in ('objects','primitives','draw_calls'))
        cm=json.loads((root/f'grass-coverage-{state}.json').read_text());cvmeta[state]=cm
        assert cm['revision']==revision and cm['visual_state']==state and cm['shared_world'] and cm['gameplay_camera_still_current'] and cm['actual_grass_nodes']>0 and not cm['actual_inspection_taa'] and cm['actual_root_taa_unchanged'] and cm['actual_inspection_neutral_background'] and cm['viewport_taa']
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
    roots={arm:getattr(a,arm.replace('-','_')) for arm in ARMS};D={k:read_arm(v,k,a.expected_revision) for k,v in roots.items()}
    m0,i0,n0,c0,cm0=D['pasture'];m1,i1,n1,c1,cm1=D['tillers'];m2,i2,n2,c2,cm2=D['negative']
    root_keys=('hash','count','class_counts','layer_counts','support_error','intersecting_cell_allocated_instances','intersecting_cell_cpu_records','intersecting_packets','all_allocated_counts_match')
    for arm,(m,im,n,cv,cm) in D.items():
        assert all(m0['on'][k]==m['on'][k] for k in KEYS if k!='occupancy'),'RED exact cross-arm source/camera/physical/renderer state differs'
        assert all(m0['on']['occupancy'][k]==m['on']['occupancy'][k] for k in root_keys),'RED exact source roots or allocated instances differ'
        assert sum(m['on']['occupancy']['allocated_shader_counts'].values())==46993
        assert n0['actual_selected_software_vulkan']==n['actual_selected_software_vulkan']
        assert m['on']['native_gpu_backed_multimesh_samples']['mismatches']==0
        assert all(cm0['on'][k]==cm['on'][k] for k in COVER_KEYS if k!='actual_grass_nodes')
    g0=m0['on']['leaf_appearance']['models'];g1=m1['on']['leaf_appearance']['models'];g2=m2['on']['leaf_appearance']['models']
    assert g0==g2 and g0[:2]==g1[:2] and set(x['geometry_sha256'] for x in g0[2:])!=set(x['geometry_sha256'] for x in g1[2:])
    assert D['tillers-floor'][0]['on']['leaf_appearance']['models']==g1 and D['stock'][0]['on']['leaf_appearance']['models']==D['floor-only'][0]['on']['leaf_appearance']['models'],'floor flag geometry isolation'
    u,v=m0['on']['contact_screen_uv'];assert all(math.isfinite(x) and 0<=x<1 for x in (u,v))
    w,h=i0['on'].size;x,y=round(w*u),round(h*v);roi=(max(0,x-64),max(0,y-64),min(w,x+65),min(h,y+65))
    foreground=(220,380,1070,620) # fixed actual close foreground in prior raw board; no HUD in grass-only view
    counts={arm:{s:occupied(cv[s],foreground) for s in STATES} for arm,(m,im,n,cv,cm) in D.items()}
    assert all(0<num<(foreground[2]-foreground[0])*(foreground[3]-foreground[1]) for d in counts.values() for num in d.values())
    control_drift=max(abs(counts['pasture']['on']-counts['negative']['on']),abs(counts['pasture']['on']-counts['pasture']['restored']),abs(counts['negative']['on']-counts['negative']['restored']))
    areas={arm:{s:alpha_area(cv[s],foreground) for s in STATES} for arm,(m,im,n,cv,cm) in D.items()}
    weighted={arm:{s:r['alpha_weighted_equivalent_pixels'] for s,r in d.items()} for arm,d in areas.items()}
    weighted_drift=max(abs(weighted['pasture']['on']-weighted['negative']['on']),abs(weighted['pasture']['on']-weighted['pasture']['restored']),abs(weighted['negative']['on']-weighted['negative']['restored']))
    opaque_gain=counts['tillers']['on']-max(counts['pasture']['on'],counts['negative']['on']);weighted_gain=weighted['tillers']['on']-max(weighted['pasture']['on'],weighted['negative']['on'])
    coverage_non_regression=opaque_gain>max(control_drift,.10*counts['pasture']['on']) and weighted_gain>max(weighted_drift,.15*weighted['pasture']['on'])
    floor_geometry_alpha_preserved=abs(weighted['tillers-floor']['on']-weighted['tillers']['on'])<=max(weighted_drift,1.) and abs(weighted['floor-only']['on']-weighted['stock']['on'])<=max(weighted_drift,1.)
    pressures={arm:pressure_alpha(cv,roi) for arm,(m,im,n,cv,cm) in D.items()}
    pressure_visible=all(row['confirmed_pressure_delta_gt_repeat_plus8']>0 for row in pressures.values())
    full=repeat_confirmed(i0['on'],i1['on'],i0['restored'],i1['restored'])
    contact=repeat_confirmed(*(im.crop(roi) for im in (i0['on'],i1['on'],i0['restored'],i1['restored'])))
    technical=contact['fraction']>=.01 and full['confirmed_gt_same_arm_drift_plus8']>0
    def foreground_floor(a,b):
        x,y=D[a][1],D[b][1]
        return repeat_confirmed(x['on'].crop(foreground),y['on'].crop(foreground),x['restored'].crop(foreground),y['restored'].crop(foreground))
    floor_stock=foreground_floor('stock','floor-only');floor_tiller=foreground_floor('tillers','tillers-floor')
    floor_technical=floor_stock['fraction']>=.01 and floor_tiller['fraction']>=.01
    report={'revision':a.expected_revision,'fully_decoded_main_images':18,'fully_decoded_actual_grass_only_alpha_images':18,'native_early_rows_each':43,'physical_sha256':PHYSICAL,'full_120_headless_reference_sha256':FULL_HEADLESS,'actual_source_pose_atlas_gpu_roots_exact':True,'actual_close_geometry_distinct_6_8tri_and_negative_exact':True,'actual_source_group_allocations_exact':True,'alpha_source_raw_sha256':ALPHA,'actual_unoccluded_grass_only_foreground_roi_xyxy':foreground,'actual_alpha_occupied_pixels':counts,'actual_alpha_projected_areas':areas,'actual_alpha_weighted_control_drift':weighted_drift,'actual_control_occupancy_drift_pixels':control_drift,'actual_tiller_opaque_coverage_gain_pixels':opaque_gain,'actual_tiller_weighted_coverage_gain_pixels':weighted_gain,'actual_tiller_predeclared_coverage_gain':coverage_non_regression,'actual_floor_geometry_alpha_preserved':floor_geometry_alpha_preserved,'actual_floor_stock_foreground_color_delta':floor_stock,'actual_floor_tiller_foreground_color_delta':floor_tiller,'actual_floor_color_delta_above_repeat':floor_technical,'actual_pressure_roi_xyxy':roi,'actual_grass_only_pressure_alpha':pressures,'actual_visible_compression_above_repeat_drift':pressure_visible,'actual_full_color_delta':full,'actual_contact_color_delta':contact,'actual_technical_color_change':technical,'human_visual_review_pending':True,'visual_acceptance':False,'production_promotion':False}
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
    if not (coverage_non_regression and floor_geometry_alpha_preserved and pressure_visible and technical and floor_technical):raise SystemExit('RED: actual close alpha coverage/compression/color diagnostic did not meet source-matched gate; no art acceptance')
if __name__=='__main__':main()
