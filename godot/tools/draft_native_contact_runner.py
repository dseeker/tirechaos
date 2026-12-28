"""Inactive, manually reviewed actual native gate runner; no workflow/dispatch.
Default prints the plan. --execute-native is intentionally required and must
only be used on approved exact source/native display after root review.
"""
import argparse,hashlib,json,os,pathlib,subprocess,sys
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--gate',choices=['grass','snow','mixed'],required=True)
p.add_argument('--godot',default='godot')
p.add_argument('--output',type=pathlib.Path,required=True)
p.add_argument('--execute-native',action='store_true')
p.add_argument('--expected-revision',help='exact root-reviewed test/source commit; required with --execute-native')
p.add_argument('--timeout-s',type=int,default=300)
a=p.parse_args();root=pathlib.Path(__file__).resolve().parents[2];os.chdir(root)
manifest=json.loads((root/'godot/tools/native_contact_review_manifest.json').read_text())
sha=lambda p:hashlib.sha256((root/p).read_bytes()).hexdigest()
for path,digest in {**manifest['runtime_git_blobs'],**manifest['qa_git_blobs']}.items():
 assert subprocess.check_output(['git','hash-object',path],text=True).strip()==digest,f'unreviewed runtime source {path}'
for path in manifest['assets_by_gate'][a.gate]:assert sha(path)==manifest['source_asset_sha256'][path],f'unreviewed source asset {path}'
revision=subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip();assert len(revision)==40
if a.expected_revision is not None and revision!=a.expected_revision:raise SystemExit('RED: exact reviewed revision mismatch')
if a.execute_native and (not a.expected_revision or len(a.expected_revision)!=40):raise SystemExit('RED: explicit exact root-reviewed revision required')
if a.execute_native and subprocess.check_output(['git','status','--porcelain','--untracked-files=no'],text=True).strip():raise SystemExit('RED: tracked source checkout has edits')
# Exact source gate independent from unqualified high-slip earth route.
if a.gate=='grass':
 script='solver_grass_flatten_qa.gd';role='grass';stage=0;shared=['--irish-mapped-foothills','--regional-ground-ecology','--no-stable-regional-ground-stream','--no-solver-earth-track'];flags=['--solver-grass-flatten']
elif a.gate=='snow':
 script='snow_photographic_rut_qa.gd';role='snow';stage=4;shared=[];flags=['--snow-photographic-rut']
else:
 script='contact_mixed_soil_grass_qa.gd';role='mixed_ordinary_roll';stage=0;shared=['--irish-mapped-foothills','--regional-ground-ecology','--no-stable-regional-ground-stream'];flags=['--solver-grass-flatten','--solver-earth-track']
shared+=['--no-surface-fx-textured'] # keep existing particle tier isolated
base=[a.godot,'--path','godot','--rendering-method','forward_plus','--rendering-driver','vulkan','--resolution','1920x1080','--fixed-fps','120','--script','res://tests/'+script,'--','--capture-mode',f'--capture-stage={stage}',*shared,f'--review-revision={revision}']
neg=[x for f in flags for x in (f,'--no-'+f[2:])]
plan={'revision':revision,'composed_runtime_parent':manifest['composed_runtime_parent'],'gate':a.gate,'actual_native_required':True,'highest_native_no_low_quality':True,'positive':base+flags,'default':base,'negative':base+neg,'positive_trigger_capture_ticks':'actual native JSON gate record; not fabricated','earth_high_slip_dependency':False,'visual_acceptance':'human review pending'}
print(json.dumps(plan,indent=2))
if not a.execute_native:sys.exit(0)
# No artificial display startup or fallback. Actual approved native session only.
if sys.platform.startswith('linux') and not (os.environ.get('DISPLAY') or os.environ.get('WAYLAND_DISPLAY')):raise SystemExit('RED: no actual native display; do not retry headless/display emulation')
if a.timeout_s<1 or a.timeout_s>300:raise SystemExit('bounded timeout 1..300 seconds per actual arm')
out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
if any(out.iterdir()):raise SystemExit('refuse overwrite; choose empty evidence output')
(out/'plan.json').write_text(json.dumps(plan,indent=2)+'\n')
trigger_tick=None;capture_tick=None
for arm,extra in [('positive',flags),('default',[]),('negative',neg)]:
 folder=out/arm;folder.mkdir();profile=folder/'isolated-profile';profile.mkdir()
 env=os.environ.copy();env['XDG_DATA_HOME']=str(profile)
 args=base+extra+[f'--capture-dir={folder}']
 if arm!='positive':args += [f'--capture-trigger-solver-tick={trigger_tick}',f'--capture-solver-tick={capture_tick}']
 (folder/'command.json').write_text(json.dumps(args,indent=2)+'\n')
 with (folder/'actual-full.log').open('wb') as log:
  try:run=subprocess.run(args,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=a.timeout_s)
  except subprocess.TimeoutExpired:raise SystemExit(f'RED {arm}: actual native timed out, raw retained')
 if run.returncode:raise SystemExit(f'RED {arm}: actual native returncode {run.returncode}, raw retained')
 rows=[json.loads(line[len('NATIVE CAPTURE GATE '):]) for line in (folder/'actual-full.log').read_text(errors='replace').splitlines() if line.startswith('NATIVE CAPTURE GATE ')]
 if len(rows)!=1 or rows[0]['role']!=role or not rows[0]['ok']:raise SystemExit(f'RED {arm}: missing actual native capture proof, raw retained')
 if arm=='positive':trigger_tick=rows[0]['trigger_tick'];capture_tick=rows[0]['capture_tick']
 elif (rows[0]['trigger_tick'],rows[0]['capture_tick'])!=(trigger_tick,capture_tick):raise SystemExit(f'RED {arm}: actual trigger/capture tick differs')
for view in ['fixed_contact_skate','fixed_contact_overview']:
 n=role+'-'+view
 subprocess.run([sys.executable,str(root/'godot/tools/verify_native_contact_review.py'),'--on',str(out/'positive'/(n+'-on.json')),'--off',str(out/'positive'/(n+'-off.json')),'--restore',str(out/'positive'/(n+'-restored.json')),'--default',str(out/'default'/(n+'.json')),'--negative',str(out/'negative'/(n+'.json'))],check=True)
(out/'review-pending.json').write_text(json.dumps({'revision':revision,'gate':a.gate,'trigger_tick':trigger_tick,'capture_tick':capture_tick,'native_frame_integrity_pass':True,'human_visual_review_pending':True,'production_promotion':False},indent=2)+'\n')
