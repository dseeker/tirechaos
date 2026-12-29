#!/usr/bin/env python3
"""Held strict actual-capture contract; producer/renderer qualification pending.
Consumes real native OR real Browser manifests only, never manufactures frames.
Art approval remains separate even when every technical assertion passes.
"""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image
import numpy as np
ARMS=('stock','positive','negative')
VIEWS=('legal_near',)+tuple(f'{c}_{b}' for c in ('left','center','right') for b in ('near','mid','low'))
OLD='res://assets/terrain/';NEW='res://assets/tevy_meadow_ground_v1/'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def validsha(v):return isinstance(v,str) and len(v)==64 and all(c in '0123456789abcdef' for c in v)
def metric(v,w):return len(v)==len(w) and all(math.isclose(x,y,rel_tol=0,abs_tol=1e-6) for x,y in zip(v,w))
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--root',type=Path,required=True);ap.add_argument('--revision',required=True);ap.add_argument('--renderer',choices=('native','web'),required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args();rows={};pixels={};fails=[];checks=0
 def check(ok,msg):
  nonlocal checks;checks+=1
  if not ok:fails.append(msg)
 for arm in ARMS:
  root=a.root/arm;d=json.loads((root/'manifest.json').read_text());rows[arm]=d
  check(d['source_revision']==a.revision and d['arm']==arm and d['renderer_kind']==a.renderer and d['stage']==0,arm+' exact source/arm/renderer/Irish stage')
  check(d['actual_real_renderer'] and d['physical_gate']['passed'] and validsha(d['physical_gate']['raw_trace_sha256']) and d['physical_gate']['legal_public_launch'] and d['physical_gate']['actual_solver_rows']>=120,arm+' actual legal physical minimum and complete independent physical gate')
  check(d['source_flag_effective']==(arm=='positive') and d['actual_import_source_receipt_verified'],arm+' actual startup and import source identity')
  check(validsha(d['classifier_sha256']) and validsha(d['physical_gate']['exact_canonical_physics_sha256']) and validsha(d['physical_gate']['event_ledger_sha256']) and validsha(d['physical_gate']['exact_root_atlas_sha256']),arm+' actual source/physics/ledger/root-atlas identities')
  if a.renderer=='native':check(d['renderer']=='forward_plus' and d['driver']=='vulkan' and '6b1d9928' in d['engine_hash'] and bool(d['adapter']),arm+' actual pinned native Forward+ Vulkan adapter')
  else:
   check(d['renderer']=='gl_compatibility' and d['actual_webgl2_context'] and validsha(d['served_export_manifest_sha256']) and validsha(d['served_pck_sha256']) and d['physical_gate']['actual_terminal_auto_ready'],arm+' actual WebGL2, one served PCK and terminal cadence gate')
   check(d['actual_export_compression_audit']['baseline_bytes']>0 and d['actual_export_compression_audit']['candidate_bytes']>0 and not d['actual_export_compression_audit']['raw_original_ktx_exported'] and not d['native_pbr_resources_loaded_in_web'],arm+' actual Web compression audit and no native PBR loads')
  check(tuple(v['id'] for v in d['views'])==VIEWS,arm+' all predeclared actual near and nine broad views, no replacements')
  for v in d['views']:
   k=v['id'];p=(root/v['png']).resolve()
   if root.resolve() not in p.parents:raise SystemExit('capture path escape')
   im=Image.open(p);im.load();arr=np.asarray(im.convert('RGB'));pixels[arm,k]=arr
   check(validsha(v['sha256']) and sha(p)==v['sha256'] and im.size==tuple(v['actual_viewport_size']) and len(np.unique(arr[::8,::8].reshape(-1,3),axis=0))>16,arm+' '+k+' actual raw PNG decode/source hash/nonempty')
   check(v['actual_frame_post_draw'] and v['actual_source_material_witness'] and v['actual_terrain_visible'] and v['actual_loaded_tiles']>0 and v['actual_camera_pose'] and v['actual_source_world_pose'],arm+' '+k+' real world, actual rendered source, loaded terrain and camera')
   check(v['source_class_zero_weight']>=.35 and v['source_classifier_sha256']==d['classifier_sha256'],arm+' '+k+' actual representative class-zero classifier')
   check(v['root_taa_unchanged'] and v['actual_render_provenance'] and (a.renderer!='web' or v['gameplay_camera_not_replaced_for_web']),arm+' '+k+' original root render state and actual adapter readback')
   m=v['material'];expected=arm=='positive';check(m['color_0']==(NEW+'color_srgb.png' if expected else OLD+'short_grass_albedo.jpg') and metric(m['metric_scale'],[2.,2.,2.,1.] if expected else [1.35,2.,2.,1.]),arm+' '+k+' exact bound source/metric')
   if a.renderer=='native':check(m['normal_0']==(NEW+'normal_gl.png' if expected else OLD+'short_grass_normal.jpg') and m['orm_0']==(NEW+'orm.png' if expected else OLD+'short_grass_roughness.jpg') and m['typed_native_orm']==expected,arm+' '+k+' actual GL normal/ORM binding')
   else:check(m['normal_0'] is None and m['orm_0'] is None and not m['typed_native_orm'],arm+' '+k+' actual Web color-only binding')
   if k=='legal_near':check(v['actual_legal_contact_pose'] and v['exact_physics_state_sha256']==d['physical_gate']['near_pose_sha256'] and validsha(v['exact_physics_state_sha256']),arm+' near independently qualified physical source pose')
   else:check(v['art_only_readonly_inspection'] and v['predeclared_site_selection_sha256']==d['predeclared_site_selection_sha256'] and validsha(v['predeclared_site_selection_sha256']),arm+' '+k+' predeclared broad art-only real site')
 ref=rows['stock']
 for arm in ARMS[1:]:
  d=rows[arm]
  for key in ('stage_profile','classifier_sha256','predeclared_site_selection_sha256','renderer','driver','engine_hash'):
   check(d[key]==ref[key],arm+' exact same source environment '+key)
  for key in ('actual_solver_rows','exact_canonical_physics_sha256','event_ledger_sha256','exact_root_atlas_sha256','near_pose_sha256'):
   check(d['physical_gate'][key]==ref['physical_gate'][key],arm+' same actual physical source '+key)
  if a.renderer=='web':check(d['served_export_manifest_sha256']==ref['served_export_manifest_sha256'] and d['served_pck_sha256']==ref['served_pck_sha256'],arm+' exact one exported candidate PCK')
  for x,y in zip(ref['views'],d['views']):
   for key in ('id','actual_camera_pose','actual_source_world_pose','actual_viewport_size','source_class_zero_weight','source_classifier_sha256','actual_loaded_tiles','exact_world_source_sha256'):
    check(x[key]==y[key],arm+' '+x['id']+' matched actual '+key)
   for key in ('class_1_2_3_material_sha256','macro_material_sha256','landcover_weights_sha256','geometry_collision_sha256','root_population_sha256','tread_atlas_sha256'):
    check(validsha(x['material'][key]) and x['material'][key]==y['material'][key],arm+' '+x['id']+' exact unchanged '+key)
 for k in VIEWS:
  check(np.array_equal(pixels['stock',k],pixels['negative',k]),k+' stock/explicit negative exact actual pixels at same qualified source pose')
  check(not np.array_equal(pixels['stock',k],pixels['positive',k]),k+' actual positive source changes real pixels')
 result={'scope':'technical actual near+broad renderer compare only; art acceptance still pending','renderer':a.renderer,'revision':a.revision,'checks':checks,'fails':fails,'passed':not fails,'art_acceptance_pending':True};a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2));return int(bool(fails))
if __name__=='__main__':raise SystemExit(main())
