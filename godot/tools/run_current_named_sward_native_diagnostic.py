"""INACTIVE six-arm named OpenGrass photographed leaf 720p diagnostic; no automatic workflow activation."""
import argparse, hashlib, json, os, pathlib, re, subprocess, sys
from select_current_named_grass_software_vulkan import assert_selected_summary, assert_godot_adapter
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--godot',required=True);p.add_argument('--expected-revision',required=True);p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--appearance-arm',choices=('stock','pasture','tillers','tillers-floor','floor-only','negative'),required=True);p.add_argument('--execute-native',action='store_true');p.add_argument('--gpu-selection',type=pathlib.Path,required=True);p.add_argument('--gpu-summary',type=pathlib.Path,required=True);a=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[2];os.chdir(root)
manifest=json.loads((root/'godot/tools/current_named_sward_native_manifest.json').read_text());revision=subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip()
assert revision==a.expected_revision and len(revision)==40,'exact reviewed revision mismatch'
def verify_sources():
 assert not subprocess.check_output(['git','status','--porcelain','--untracked-files=no'],text=True).strip(),'tracked checkout edits'
 for path,digest in manifest['git_blobs'].items():assert subprocess.check_output(['git','hash-object',path],text=True).strip()==digest,f'unreviewed source {path}'
 for path,digest in manifest['source_asset_sha256'].items():assert hashlib.sha256((root/path).read_bytes()).hexdigest()==digest,f'unreviewed source asset {path}'

def tracked_snapshot(folder,label):
 status=subprocess.check_output(['git','status','--porcelain','--untracked-files=no'])
 (folder/f'{label}-tracked-status.txt').write_bytes(status)
 patch=subprocess.check_output(['git','diff','--binary','HEAD','--'])
 (folder/f'{label}-tracked.patch').write_bytes(patch)
 staged=subprocess.check_output(['git','diff','--cached','--binary','HEAD','--'])
 (folder/f'{label}-staged.patch').write_bytes(staged)
 return not (status or patch or staged)

selection=json.loads(a.gpu_selection.read_text());selected_actual=assert_selected_summary(selection,a.gpu_summary.read_text(errors='replace'))
assert os.environ.get('VK_DRIVER_FILES')==selection['icd'] and os.environ.get('VK_ICD_FILENAMES')==selection['icd'],'native process ICD not exactly selected observed software adapter'
verify_sources()
assert hashlib.sha256(pathlib.Path(a.godot).read_bytes()).hexdigest()==manifest['godot_binary_sha256'],'Godot executable hash mismatch'
assert subprocess.check_output([a.godot,'--version'],text=True).strip()=='4.8.stable.official.6b1d9928d'
out=a.output.resolve();cmd=[a.godot,'--path','godot','--verbose','--rendering-method','forward_plus','--rendering-driver','vulkan','--gpu-index',str(selection['index']),'--audio-driver','Dummy','--resolution','1280x720','--fixed-fps','120','--script','res://tests/open_grass_current_sward_native_diagnostic.gd','--','--capture-mode','--v04-world-preview','--irish-mapped-foothills','--regional-ground-ecology','--stable-regional-ground-stream','--open-grass-tread','--open-grass-mapped-population','--open-grass-exact-corner-cache','--trailer-fixed-clock','--expect-open-current',f'--review-revision={revision}',f'--capture-dir={out}']
cmd.append(f'--leaf-review-arm={a.appearance_arm}')
if a.appearance_arm not in ('stock','floor-only'):cmd.extend(['--open-grass-leaf-albedo','--open-grass-natural-form','--open-grass-pasture-sward'])
if a.appearance_arm in ('tillers','tillers-floor','negative'):cmd.append('--open-grass-sward-tillers')
if a.appearance_arm in ('tillers-floor','floor-only','negative'):cmd.append('--irish-pasture-photographic-floor')
if a.appearance_arm=='negative':cmd.extend(['--no-open-grass-sward-tillers','--no-irish-pasture-photographic-floor'])
print(json.dumps({'revision':revision,'diagnostic_only':True,'native_recovery_and_default_negative_frames_pending':True,'arm':cmd,'timeout_per_arm_s':300,'selected_software_device':selected_actual},indent=2),flush=True)
if not a.execute_native:sys.exit(0)
if not (os.environ.get('DISPLAY') or os.environ.get('WAYLAND_DISPLAY')):raise SystemExit('RED: actual native display unavailable')
out.mkdir(parents=True,exist_ok=True)
if any(out.iterdir()):raise SystemExit('refuse overwrite: native evidence dir must be empty')
assert tracked_snapshot(out,'native-before'),'RED tracked mutation before actual native process'
profile=out/'isolated-profile';profile.mkdir();env=os.environ.copy()
for key,sub in (('XDG_DATA_HOME','data'),('XDG_CONFIG_HOME','config'),('XDG_CACHE_HOME','cache')):
 path=profile/sub;path.mkdir();env[key]=str(path)
(out/'command.json').write_text(json.dumps(cmd,indent=2)+'\n')
(out/'selected-vulkan-device.json').write_text(json.dumps(selection,indent=2)+'\n')
process_result={'returncode':None,'timed_out':False,'exception':None};post_clean=False
try:
 with (out/'actual-full.log').open('wb') as log:
  try:
   run=subprocess.run(['/usr/bin/time','-v','-o',str(out/'process-time.txt'),*cmd],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=300);process_result['returncode']=run.returncode
  except subprocess.TimeoutExpired:process_result['timed_out']=True
  except OSError as exc:process_result['exception']=str(exc)
finally:
 # Retain exact tracked state and process exit even if actual native fails
 # or times out. A mutation is RED, never repaired/restored here.
 try:post_clean=tracked_snapshot(out,'native-after')
 except (OSError,subprocess.CalledProcessError) as exc:process_result['after_snapshot_exception']=str(exc)
 process_result['tracked_clean_after']=post_clean
 (out/'native-process-exit.json').write_text(json.dumps(process_result,indent=2)+'\n')
raw=(out/'actual-full.log').read_text(errors='replace');actual_gpu=None;gpu_error=None
try:actual_gpu=assert_godot_adapter(selection,raw)
except AssertionError as exc:gpu_error=str(exc)
(out/'actual-godot-vulkan-device.json').write_text(json.dumps({'actual_verified':actual_gpu is not None,'actual':actual_gpu,'error':gpu_error},indent=2)+'\n')
assert post_clean,'RED tracked source changed during native, raw patch retained'
verify_sources()
if process_result['timed_out']:raise SystemExit('RED native diagnostic timed out, raw retained')
if process_result['exception'] or process_result['returncode']!=0:raise SystemExit(f'RED native diagnostic process {process_result}, raw retained')
assert actual_gpu is not None,f'RED actual Godot GPU selection not verified: {gpu_error}'
lines=raw.splitlines()
if any(re.search(r'(^|\s)(ERROR:|SCRIPT ERROR:|SHADER ERROR:|FAIL )',line) for line in lines):raise SystemExit('RED actual engine error or failed QA, raw retained; no whitelist')
rows=[x for x in lines if x.startswith('CURRENT PHYSICAL ')];digest=hashlib.sha256(('\n'.join(rows)+'\n').encode()).hexdigest()
assert len(rows)==43 and digest==manifest['expected_exact_43_native_prefix_sha256'],'RED native actual solver/score/contact rows differ from independently observed current exact 120-row legal headless prefix'
res=[json.loads(x.split(' ',4)[4]) for x in lines if x.startswith('CURRENT EARLY NATIVE RESULT ')];assert len(res)==1 and res[0]['fails']==0 and res[0]['candidate'] and res[0]['physical_rows']==43,'RED actual native result missing/fail'
ready=[json.loads(x.split(' ',3)[3]) for x in lines if x.startswith('CURRENT RESIDENCY ready_rejected_eye ')];assert len(ready)==1 and ready[0]['hash']==manifest['ready_rejected_eye_root_sha256'] and ready[0]['count']==manifest['ready_rejected_eye_root_count'],'RED actual named source READY resident cohort differs'
assert ready[0]['all_allocated_counts_match'] and ready[0]['ecology']['blocked_near']==0,'RED actual named source READY residency'
paired=[json.loads(x.split(' ',3)[3]) for x in lines if x.startswith('NATIVE MATCHED RESULT ')];assert len(paired)==1 and paired[0]['ok'] and paired[0]['actual_gpu_proof'] and paired[0]['invariant'],'RED actual native matched result missing/fail'
metas=[]
for label,state in [('on','pressure_on'),('off','same_state_uploaded_pages_masked_off'),('restored','pressure_restored')]:
 path=out/f'grass-current-{label}.png';m=json.loads((out/f'grass-current-{label}.json').read_text());metas.append(m)
 assert m['revision']==revision and m['visual_state']==state and m['image_size']==[1280,720] and m['renderer']=='forward_plus' and m['driver']=='vulkan','RED native frame scope mismatch'
 appearance=m['leaf_appearance'];stock=a.appearance_arm in ('stock','floor-only');positive=not stock;tiller=a.appearance_arm in ('tillers','tillers-floor');floor=a.appearance_arm in ('tillers-floor','floor-only')
 assert appearance['valid'] and appearance['arm']==a.appearance_arm and appearance['leaf_active']==positive and appearance['form_active']==positive and appearance['pasture_active']==positive and appearance['tillers_active']==tiller and appearance['floor_active']==floor
 core='res://shaders/regional_open_grass.gdshader' if stock else 'res://shaders/regional_open_grass_leaf_form.gdshader'
 close=core if stock else ('res://shaders/regional_open_grass_sward_tillers.gdshader' if tiller else 'res://shaders/regional_open_grass_pasture.gdshader')
 expected_counts={core:46993} if stock else {core:5590,close:41403}
 assert appearance['actual_core_shader_path']==core and appearance['actual_close_shader_path']==close and m['occupancy']['allocated_shader_counts']==expected_counts
 assert [x['triangles'] for x in appearance['models']]==([3,5,6,8] if tiller else ([3,5,7] if positive else [3,5,5]))
 expected_meshes=sorted(x['geometry_sha256'] for x in appearance['models'][2:])
 gpu=m['native_gpu_backed_multimesh_samples']
 assert gpu['actual_close_mesh_hashes']==expected_meshes and gpu['actual_group_allocations']==gpu['expected_group_allocations'],'RED actual committed mesh group/root evidence'
 assert appearance['actual_floor_shader']==('res://shaders/irish_mapped_landcover_sward_floor.gdshader' if floor else 'res://shaders/irish_mapped_landcover.gdshader')
 assert appearance['actual_floor_source']=={'color_1':'res://assets/terrain/leafy_grass_albedo.jpg','normal_1':'res://assets/terrain/leafy_grass_normal.jpg','orm_1':'res://assets/irish_surface/leafy_grass_orm.jpg'}
 assert appearance['actual_texture_base_rgb_sha256']==('' if stock else 'dcd7516a1855aa78880ff49835adff0d8b26a6d2dcce88877abdba0bb519e89e')
 if positive:assert appearance['actual_pasture_alpha_base_l8_sha256']=='5ee298e36ccf43cea91ccc15a7d3d370b6d0bb46807a0c5f24da0189a2d4afa4' and appearance['actual_pasture_alpha_mips']==8
 else:assert not appearance['actual_pasture_alpha_base_l8_sha256'] and appearance['actual_pasture_alpha_mips']==0

 assert m['gpu']==selection['deviceName'],'RED actual native runtime GPU adapter differs from observed software Vulkan index/name'
 assert hashlib.sha256(path.read_bytes()).hexdigest()==m['png_sha256'],'RED actual PNG hash mismatch'
 assert m['source_contact']['solver']['solver_tick']==34 and m['atlas_sha']==manifest['early_cpu_atlas_sha256'] and m['index_sha']==manifest['early_cpu_index_sha256'],'RED actual source contact/CPU atlas differs from observed exact headless early witness'
 assert m['physics']['game_tick']==44 and m['native_gpu_backed_multimesh_samples']['samples']>=4 and m['native_gpu_backed_multimesh_samples']['mismatches']==0 and m['uploaded_amount']>.05,'RED actual native source contact/renderer buffer proof'
 assert all(m['renderer_counters'][k]>0 for k in ('objects','primitives','draw_calls')),'RED actual renderer counters missing'
 assert m['occupancy']['count']==24996 and m['occupancy']['hash']==manifest['early_cpu_root_sha256'] and m['occupancy']['all_allocated_counts_match'],'RED actual fixed view source root packet'
keys=('leaf_appearance','driver','physics','camera_transform','camera_eye','camera_target','camera_fov','contact_screen_uv','logical_viewport','source_contact','atlas_sha','index_sha','uploaded_gpu_atlas_sha','uploaded_gpu_index_sha','atlas','occupancy','native_gpu_backed_multimesh_samples','viewport_scale','viewport_msaa','viewport_taa','window_size')
assert all(m[k]==metas[0][k] for m in metas for k in keys),'RED actual matched native fixed state differs'
assert metas[0]['shader_pages_sha']==metas[2]['shader_pages_sha']!=metas[1]['shader_pages_sha'],'RED actual shader mask/restore proof'
coverage=[]
for label,mainmeta in zip(('on','off','restored'),metas):
 path=out/f'grass-coverage-{label}.png';m=json.loads((out/f'grass-coverage-{label}.json').read_text());coverage.append(m)
 assert m['revision']==revision and m['visual_state']==label and m['image_size']==[1280,720] and m['shared_world'] and m['gameplay_camera_still_current'] and m['actual_grass_nodes']>0 and not m['actual_inspection_taa'] and m['actual_root_taa_unchanged'] and m['actual_inspection_neutral_background'] and m['viewport_taa']
 assert m['actual_inspection_camera']==m['camera_transform'] and m['actual_inspection_fov']==m['camera_fov'] and m['shader_pages_sha']==mainmeta['shader_pages_sha']
 assert all(m[k]==mainmeta[k] for k in keys),'RED actual grass-only same source/camera/physical/atlas differs'
 assert hashlib.sha256(path.read_bytes()).hexdigest()==m['png_sha256'] and all(m['renderer_counters'][k]>0 for k in ('objects','primitives','draw_calls'))
assert all(m[k]==coverage[0][k] for m in coverage for k in ('actual_grass_nodes','actual_inspection_camera','actual_inspection_fov','actual_inspection_near','actual_inspection_far','shared_world','gameplay_camera_still_current','actual_inspection_taa','actual_root_taa_unchanged','actual_inspection_neutral_background'))
(out/'review-pending.json').write_text(json.dumps({'revision':revision,'scope':'actual named child early tick44 720p source contact and real grass-only alpha triads; full120 headless separate; six-arm review, not native release acceptance','appearance_arm':a.appearance_arm,'physical_rows':43,'physical_sha256':digest,'full_120_headless_sha256':manifest['full_120_headless_reference_sha256'],'actual_native_frame_integrity_pass':True,'actual_grass_coverage_frame_integrity_pass':True,'human_visual_review_pending':True,'independent_png_decode_pending':True,'actual_selected_software_vulkan':actual_gpu,'full_native_default_negative_recovery_pending':True,'production_promotion':False},indent=2)+'\n')
