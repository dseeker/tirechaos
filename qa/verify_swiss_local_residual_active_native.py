#!/usr/bin/env python3
"""Actual active native source route + fixed near/far/seam, no acceptance."""
import argparse,pathlib,json,hashlib,numpy as np
from PIL import Image
P=argparse.ArgumentParser();P.add_argument('raw',type=pathlib.Path);P.add_argument('source_rock',type=pathlib.Path);P.add_argument('fallback_route',type=pathlib.Path);P.add_argument('prior_red',type=pathlib.Path);A=P.parse_args();d=A.raw
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
local=json.loads(A.source_rock.read_text());fallback=json.loads(A.fallback_route.read_text());assert sha(A.source_rock)=='0dcb42c0fabe5c7a190da454fdb601cc34da25417b2de61f12050f77446b45cd' and local['passed'] and local['candidate_list_count']==8 and not local['actual_native_render_claim']
assert sha(A.fallback_route)=='198750ac0972cced089d39e6e5e4c6afce0accc94fe2c9a1ed642a3d45905c17' and fallback['actual_canonical_rows_and_geometry_exact_three_arms'] and fallback['actual_local_source_ticks']==600
prior_red=json.loads(A.prior_red.read_text());assert sha(A.prior_red)=='2a08cbf142020827cbe3866d01b9283c196c38d6b59740e72c4daa94202eb026' and prior_red['actual_stock_negative_full_physical_json_equal'] and prior_red['actual_rows']==120 and prior_red['no_actual_native_png'] and prior_red['no_native_positive_claim']
prefs={a:json.loads((d/'saved'/f'{a}.json').read_text()) for a in ('write-on','write-off','verify-off')};assert prefs['write-on']['before'] is False and prefs['write-on']['startup_active'] is False and prefs['write-on']['persisted'] is True and prefs['write-off']['before'] is True and prefs['write-off']['startup_active'] is True and prefs['write-off']['persisted'] is False and prefs['verify-off']['before'] is False and prefs['verify-off']['startup_active'] is False and prefs['verify-off']['persisted'] is False and all(x['active_still_latched'] for x in prefs.values()) and prefs['write-off']['actual_profile_sha']==prefs['verify-off']['actual_profile_sha']
R={};I={};arms=('stock','positive','negative');views=('01-actual-rock-near','02-source-far-fade','03-nonrepeated-source-seam')
for a in arms:
 p=d/a;q=json.loads((p/'report.json').read_text());R[a]=q;st=R['stock'];assert q['arm']==a and q['failures']==0 and q['renderer']=='forward_plus' and q['render_driver']=='vulkan' and q['actual_native_active_positive']==(a=='positive') and q['actual_device_texture_stage_limit']>=12
 assert q['actual_saved_off'] and q['actual_saved_settings_unchanged'] and q['actual_saved_settings_sha']==prefs['verify-off']['actual_profile_sha'] and q['actual_profile_unchanged'] and not q['natural_terminal_claim'] and not q['visual_acceptance']
 selected=json.loads((p/'actual-selected-device-proof.json').read_text());assert selected['actual_name']==selected['actual_report_name']==selected['selected_cpu_name']==q['adapter'] and selected['actual_index']==selected['requested_index']==q['requested_cpu_index']
 assert q['actual_shader']==('res://shaders/swiss_geospatial_local_residual.gdshader' if a=='positive' else 'res://shaders/swiss_geospatial.gdshader')
 assert len(q['actual_native_sampler_parameters'])==(12 if a=='positive' else 11) and ('swiss_local_normal_delta' in q['actual_native_sampler_parameters'])==(a=='positive')
 assert q['actual_enhanced_capacity_choice_not_rendered']==('res://shaders/swiss_geospatial_detail_local_residual.gdshader' if q['actual_device_texture_stage_limit']>=17 else 'res://shaders/swiss_geospatial_detail.gdshader')
 if a=='positive':assert q['actual_texture_proof']['actual_size']==[400,400] and q['actual_texture_proof']['actual_runtime_texture_readback_sha']=='718bf8616f3d38536575075b187e331a66b71d8fe2d83e21b846d81c11f9b5d3' and q['actual_texture_proof']['actual_mips']==8 and q['actual_texture_proof']['actual_runtime_readback_not_user_gpu_proof']
 else:assert not q['actual_texture_proof']
 for name in ('source_support','initial_geometry','final_geometry','source_target_placements','actual_ready_position','actual_start_position','actual_rows','actual_row_sha256','actual_events','actual_score_events','actual_local_source_ticks','actual_positive_terrain_manifolds','actual_fresh_parked_world_rebound','actual_fresh_parked_initial_geometry','actual_fresh_parked_targets','actual_fresh_parked_source_support','actual_parked_source_candidate_selection'):assert q[name]==st[name],(a,name)
 assert q['actual_fresh_parked_world_rebound'] and q['actual_fresh_parked_targets']==q['source_target_placements'] and q['actual_fresh_parked_initial_geometry']==q['initial_geometry'] and q['actual_fresh_parked_source_support']==q['source_support']
 assert len(q['actual_rows'])==120 and q['actual_local_source_ticks']==120 and q['actual_positive_terrain_manifolds']>0 and q['source_target_placements']==fallback['source_target_placements'] and len(q['source_support']['rows'])==5
 for b,c in zip(q['source_support']['rows'],fallback['source_support']['rows']):assert b['xz']==c['xz'] and abs(b['source_height']-c['source_height'])<.001 and abs(b['actual_jolt_position'][1]-b['source_height'])<.003
 sr=q['actual_parked_source_candidate_selection'];r=sr['selected'];pr=local['actual_selection']['selected'];assert len(sr['actual_candidates'])==8 and sr['cpu_proxy_not_gpu_class_readback'] and r['selection_source_only'] and r['source_xz_m']==pr['source_xz_m'] and r['actual_mesh_source']==pr['actual_mesh_source'] and r['cpu_source_cover_proxy_snow_rock_grass'][1]>.35 and r['estimated_visual_normal_delta_magnitude']>.08
 assert tuple(v['label'] for v in q['actual_views'])==views
 for v,t in zip(q['actual_views'],st['actual_views']):
  assert all(v[k]==t[k] for k in v if k!='sha256'),(a,v['label'])
  path=p/(v['label']+'.png');assert sha(path)==v['sha256']
  with Image.open(path) as im:assert im.size==(960,540) and im.mode in ('RGB','RGBA');im.load();I[a,v['label']]=np.array(im.convert('RGB'),np.int16)
  u=v['source_projection'];assert u['logical_viewport_origin']==[0.,0.] and u['logical_viewport_extent']==[1600.,900.] and u['actual_framebuffer_extent']==[960,540];logical=np.array(u['logical_xy']);n=logical/[1600,900];mapped=n*[960,540];assert np.max(np.abs(n-u['normalized_xy']))<1e-6 and np.max(np.abs(mapped-u['unrounded_framebuffer_xy']))<1e-4 and (np.floor(mapped+.5).astype(int)==u['pixel_xy']).all()
 for name in ('pre-staged.patch','post-staged.patch','pre-tracked.patch','post-tracked.patch'):assert not (p/name).read_bytes()
assert not (d/'final-tracked.patch').read_bytes() and not (d/'final-staged.patch').read_bytes()
for v in views:assert sha(d/'stock'/(v+'.png'))==sha(d/'negative'/(v+'.png')),(v,'negative drift')
near,far,seam=R['stock']['actual_views'];assert far['eye'][1]+1000.-2575.56640625>210 and seam['eye'][0]==-500 and seam['basis_x']==[1.,0.,0.] and seam['basis_z']==[0.,1.,0.]
x,y=near['source_projection']['pixel_xy'];assert 40<=x<920 and 40<=y<500
D={}
for v in views:
 diff=np.abs(I['positive',v]-I['stock',v]);D[v]={'whole_mean_abs_rgb8':float(diff.mean()),'whole_fraction_max_delta_ge8':float((diff.max(2)>=8).mean()),'whole_changed_pixels':int(np.count_nonzero(diff.max(2))), 'raw_png_equal':sha(d/'positive'/(v+'.png'))==sha(d/'stock'/(v+'.png'))}
 if v==views[0]:
  roi=diff[y-40:y+41,x-40:x+41];D[v].update({'source_center_roi_mean_abs_rgb8':float(roi.mean()),'source_center_roi_fraction_max_delta_ge8':float((roi.max(2)>=8).mean())})
 if v==views[2]:D[v].update({'outside_left_half_changed_pixels':int(np.count_nonzero(diff[:,:480].max(2))),'outside_left_third_changed_pixels':int(np.count_nonzero(diff[:,:320].max(2))),'inside_right_half_changed_pixels':int(np.count_nonzero(diff[:,480:].max(2)))})
report={'scope':'actual active native one local measured normal region, fixed parked technical views and same-host ordinary bounded physical route; no natural-terminal, hardware GPU or whole-stage art claim','actual_native_frames':len(I),'actual_same_host_physical_rows_each':120,'actual_same_host_physical_row_sha':R['stock']['actual_row_sha256'],'prior_official_red_stock_negative_physical_digest_preserved':prior_red['actual_row_digest'],'new_stock_matches_prior_red_stock_physical_digest':R['stock']['actual_row_sha256']==prior_red['actual_row_digest'],'actual_source_select':R['stock']['actual_parked_source_candidate_selection'],'actual_saved_off_restart':True,'actual_stock_negative_pngs_identical':True,'actual_native_texture_proof':R['positive']['actual_texture_proof'],'actual_device_texture_stage_limit':R['positive']['actual_device_texture_stage_limit'],'actual_same_host_geometry_and_events':True,'actual_visual_deltas':D,'visual_acceptance':False}
(d/'independent-actual-local-residual-native.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
assert D[views[0]]['source_center_roi_fraction_max_delta_ge8']>=.005 and D[views[0]]['source_center_roi_mean_abs_rgb8']>=.15,'actual near source effect not visibly measurable at predeclared ROI'
assert D[views[1]]['raw_png_equal'] and D[views[1]]['whole_changed_pixels']==0,'entire actual source outside far fade must remain identical'
# Leftmost third is strictly outside geographic x bound with one-sixth
# frame guard from seam, no arbitrary refit or manual ROI selection.
assert D[views[2]]['outside_left_third_changed_pixels']==0,'strict far outside source seam ROI changed'
