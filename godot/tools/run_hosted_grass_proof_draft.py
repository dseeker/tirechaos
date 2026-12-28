"""One inactive grass-only hosted native matched contact-frame proof draft.
Explicit reviewed source and actual display required; no workflow activation.
"""
import argparse,hashlib,json,os,pathlib,re,subprocess,sys
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--godot',required=True);p.add_argument('--expected-revision',required=True);p.add_argument('--output',required=True,type=pathlib.Path);p.add_argument('--execute-native',action='store_true');a=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[2];os.chdir(root)
manifest=json.loads((root/'godot/tools/hosted_grass_proof_manifest.json').read_text())
revision=subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip()
assert revision==a.expected_revision and len(revision)==40,'exact reviewed revision mismatch'
assert not subprocess.check_output(['git','status','--porcelain','--untracked-files=no'],text=True).strip(),'tracked checkout edits'
for path,digest in {**manifest['runtime_git_blobs'],**manifest['qa_git_blobs']}.items():assert subprocess.check_output(['git','hash-object',path],text=True).strip()==digest,f'unreviewed source {path}'
for path,digest in manifest['source_asset_sha256'].items():assert hashlib.sha256((root/path).read_bytes()).hexdigest()==digest,f'unreviewed source asset {path}'
assert hashlib.sha256(pathlib.Path(a.godot).read_bytes()).hexdigest()==manifest['godot_binary_sha256'],'Godot executable hash mismatch'
assert subprocess.check_output([a.godot,'--version'],text=True).strip()=='4.8.stable.official.6b1d9928d'
base=[a.godot,'--path','godot','--verbose','--rendering-method','forward_plus','--rendering-driver','vulkan','--audio-driver','Dummy','--resolution','1920x1080','--fixed-fps','120','--script','res://tests/solver_grass_flatten_native_frame_qa.gd','--','--capture-mode','--capture-stage=0','--irish-mapped-foothills','--regional-ground-ecology','--no-stable-regional-ground-stream','--no-solver-earth-track','--no-snow-photographic-rut','--no-surface-fx-textured',f'--review-revision={revision}']
flags={'positive':['--solver-grass-flatten'],'default':[],'negative':['--solver-grass-flatten','--no-solver-grass-flatten']}
print(json.dumps({'revision':revision,'strict_frame_only':True,'native_recovery_pending':True,'arms':{k:base+v for k,v in flags.items()},'timeout_per_arm_s':300},indent=2))
if not a.execute_native:sys.exit(0)
if not (os.environ.get('DISPLAY') or os.environ.get('WAYLAND_DISPLAY')):raise SystemExit('RED: actual native display unavailable')
out=a.output.resolve();out.mkdir(parents=True,exist_ok=True)
if any(out.iterdir()):raise SystemExit('refuse overwrite: native evidence dir must be empty')
trigger_tick=None;capture_tick=None;physical={};roots={}
for arm in ('positive','default','negative'):
 folder=out/arm;folder.mkdir();profile=folder/'isolated-profile';profile.mkdir()
 env=os.environ.copy();env['XDG_DATA_HOME']=str(profile)
 args=base+flags[arm]+[f'--capture-dir={folder}']
 if arm!='positive':args += [f'--capture-trigger-solver-tick={trigger_tick}',f'--capture-solver-tick={capture_tick}']
 (folder/'command.json').write_text(json.dumps(args,indent=2)+'\n')
 with (folder/'actual-full.log').open('wb') as log:
  try:run=subprocess.run(['/usr/bin/time','-v','-o',str(folder/'process-time.txt'),*args],env=env,stdout=log,stderr=subprocess.STDOUT,timeout=300)
  except subprocess.TimeoutExpired:raise SystemExit(f'RED {arm}: actual native timed out, raw retained')
 if run.returncode:raise SystemExit(f'RED {arm}: actual native returncode {run.returncode}, raw retained')
 lines=(folder/'actual-full.log').read_text(errors='replace').splitlines()
 if any(re.search(r'(^|\s)(ERROR:|SCRIPT ERROR:|SHADER ERROR:|FAIL )',line) for line in lines):raise SystemExit(f'RED {arm}: actual engine error or failed QA, raw retained; no whitelist')
 if not any(x.startswith('NATIVE GRASS FRAME QA ') and x.endswith('0 failures') for x in lines):raise SystemExit(f'RED {arm}: missing actual native QA summary')
 evidence=[json.loads(line[len('NATIVE CAPTURE GATE '):]) for line in lines if line.startswith('NATIVE CAPTURE GATE ')]
 if len(evidence)!=1 or evidence[0]['role']!='grass' or not evidence[0]['ok']:raise SystemExit(f'RED {arm}: missing actual native capture proof, raw retained')
 if arm=='positive':trigger_tick=evidence[0]['trigger_tick'];capture_tick=evidence[0]['capture_tick']
 elif (evidence[0]['trigger_tick'],evidence[0]['capture_tick'])!=(trigger_tick,capture_tick):raise SystemExit(f'RED {arm}: actual trigger/capture tick differs')
 physical[arm]=[x for x in lines if x.startswith('PHYSICAL ')];roots[arm]=[x.split()[2] for x in lines if x.startswith('ROOT SOURCE ')]
 if len(physical[arm])!=108 or len(roots[arm])!=1:raise SystemExit(f'RED {arm}: missing complete actual source/solver trace')
if not (physical['positive']==physical['default']==physical['negative']):raise SystemExit('RED: actual native 108-row solver parity differs')
if not (roots['positive']==roots['default']==roots['negative']):raise SystemExit('RED: actual native source root packet differs')
for view in ['fixed_contact_skate','fixed_contact_overview']:
 n='grass-'+view
 subprocess.run([sys.executable,str(root/'godot/tools/verify_native_contact_review.py'),'--on',str(out/'positive'/(n+'-on.json')),'--off',str(out/'positive'/(n+'-off.json')),'--restore',str(out/'positive'/(n+'-restored.json')),'--default',str(out/'default'/(n+'.json')),'--negative',str(out/'negative'/(n+'.json'))],check=True)
(out/'review-pending.json').write_text(json.dumps({'revision':revision,'gate':'grass_contact_frame_only','trigger_tick':trigger_tick,'capture_tick':capture_tick,'native_physical_rows':108,'native_physical_sha256':hashlib.sha256(('\n'.join(physical['positive'])+'\n').encode()).hexdigest(),'root_source_sha256':roots['positive'][0],'native_frame_integrity_pass':True,'human_visual_review_pending':True,'prolonged_native_recovery_pending':True,'production_promotion':False},indent=2)+'\n')
