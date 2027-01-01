#!/usr/bin/env python3
"""Independent actual native source / five genuine stills; no continuous-video or physical GPU claim."""
import hashlib,json,math,sys
from pathlib import Path
from PIL import Image
raw=Path(sys.argv[1]); source='aebaea65e87a1c44eff20f2c6733472167ae8e4e'; errors=[]
def ck(ok,label):
 if not ok: errors.append(label)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
try:
 q=json.loads((raw/'report.json').read_text());full=q['full_policy'];a=full['actual_source_receipt'];rows=q['rows'];names=['00-actual-ready','01-natural-rolling','02-actual-first-impact','03-actual-impact-orbit','04-actual-skate-return']
 ck(q['source']==source and q['arm']=='natural-first' and q['failures']==0 and q['save_unchanged'],'actual exact native source, no game progress writes')
 ck(q['renderer']=='forward_plus' and q['driver']=='vulkan' and any(x in q['adapter'].lower() for x in ('llvmpipe','lavapipe')) and q['taa'] and q['msaa']==1 and q['scale']==1,'actual full-quality software Vulkan, no physical GPU claim')
 ck(full['valid'] and all(full['checks'].values()) and len(full['flags'])==97,'actual current selected profile binding and scene source')
 ck(a['skyline_native_render_mesh_witness'] and a['skyline_scene_display']!='headless' and a['layered_posts']==52891 and a['layered_sha']=='0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64' and len(a['skyline_mesh_vertices'])==4 and min(a['skyline_mesh_vertices'])>0,'actual native four nonempty source-backed apron meshes')
 ck(len(q['feature_state'])==118 and all(q['feature_state'][k]['runtime_effective'] and q['feature_state'][k]['cli_locked'] for k in ('skate_minimum_oversize_fit_review','skate_short_hero_return_review')),'actual exact 118 definitions and opt-in camera features')
 ck([x['name'] for x in rows]==names and rows==[json.loads(x) for x in (raw/'views.partial.jsonl').read_text().splitlines() if x],'all five durable genuine actual viewport stills')
 hashes=[]
 for r in rows:
  p=raw/r['path'];ck(p.parent==raw and p.name==r['name']+'.png' and sha(p)==r['sha256'],'exact original PNG '+r['name'])
  with Image.open(p) as im:im.load();ck(im.size==(1280,720) and im.format=='PNG' and any(b-a>25 for a,b in im.convert('RGB').getextrema()),'complete actual native raster '+r['name'])
  hashes.append(r['sha256']);g=r['camera_geometry']
  ck(r['fixed_proxy'] and not r['canonical_current'] and not r['inspection_only'],'actual independent render-only camera and genuine gameplay '+r['name'])
  ck(g['sphere_clear'] and g['physical_cylinder_framed'] and g['sphere_envelope_framed'] and g['los_clear'] and g['ground_ray_hits']>=1 and g['near_min_clearance_m']>=.05,'actual whole tire/ground/LOS/sphere/near at still '+r['name'])
  if r['actual_render_pair'].get('required'):ck(r['actual_render_pair']['actual_target_mesh_points']>=8 and r['actual_render_pair']['actual_whole_target'],'actual genuine whole target in paired still')
 ck(len(set(hashes))==5 and all(a['engine_tick']<b['engine_tick'] for a,b in zip(rows,rows[1:])),'five distinct original frames in actual run order')
 ck(rows[0]['state']=='READY' and rows[0]['launch_controls_visible'] and rows[0]['score']==0 and not rows[0]['hits'] and rows[0]['camera_geometry']['actual_handheld'],'actual same frozen READY rig')
 ck(all(r['state']=='RUNNING' for r in rows[1:]) and rows[1]['camera_geometry']['actual_handheld'] and rows[-1]['camera_geometry']['actual_handheld'] and not rows[-1]['actual_impact_cue'],'actual default Skate rolling and real post-cue return')
 ck(rows[2]['hits'] and rows[2]['score']>0 and rows[3]['actual_impact_cue'].get('active') and any(r['actual_render_pair'].get('required') for r in rows[2:4]),'actual credited impact and genuine paired close cue still present')
 tr=[json.loads(x) for x in (raw/'actual.jsonl').read_text().splitlines() if x];launch=[x for x in tr if x['event']=='launch'];feedback=[x for x in tr if x['event']=='first_career_impact_feedback']
 ck(len(launch)==1 and launch[0]['data']['speed']==12 and abs(launch[0]['data']['aim'])<1e-8,'one genuine legal default launch')
 ck(len(feedback)>=1 and feedback[0]['data']['direct'] and feedback[0]['data']['new_scored_hit'] and feedback[0]['physics_tick']-launch[0]['physics_tick']<=300,'actual first solver-credited contact within2.5s')
except Exception as e:errors.append(str(e))
out={'source':source,'strict_native_still_source_green':not errors,'errors':errors,'five_actual_stills_only':True,'continuous_motion_claim':False,'physical_user_gpu_qualified':False,'editorial_accepted':False}
(raw/'independent.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2));sys.exit(bool(errors))
