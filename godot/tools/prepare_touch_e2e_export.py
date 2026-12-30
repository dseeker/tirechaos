#!/usr/bin/env python3
"""Prepare/seal ONLY an isolated scratch Web touch QA export, never publish.

The actual runtime/profile combination is supplied as immutable reviewed pins;
this QA branch is deliberately direct public v0.4.6 and contains no runtime
changes. No clone, export, browser, checkout mutation outside scratch, or
workflow activation is performed here.
"""
import argparse, hashlib, json, pathlib, re, subprocess

PUBLIC="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
PUBLIC_TREE="c29caf6c41eddaafee537fb3eb3ff2480bffb953"
RUNTIME="1e68cca89e59e87dab9ff0f1462e967f7d7f3942"
RUNTIME_TREE="670eeddc85307123d7fb4d472418e55b08ac379f"
READBACK_SOURCE="godot/tests/web_touch_e2e_readback_qa.gd"
READBACK_RUNTIME="godot/scripts/web_touch_e2e_readback_qa.gd"
# Actual build_web stages scripts but not tests. Exact tracked passive
# test source is copied byte-for-byte into one additional QA-only script.
LEGACY_PROBE_SOURCE="godot/tests/legacy_tablet_settings_actual_probe.gd"
LEGACY_PROBE_RUNTIME="godot/scripts/web_touch_legacy_settings_actual_probe_qa.gd"
ATLAS_PROBE_SOURCE="godot/tests/web_atlas_modal_layout_probe_qa.gd"
ATLAS_PROBE_RUNTIME="godot/scripts/web_atlas_modal_layout_probe_qa.gd"
ATLAS_PROBE_BLOB="c4cb3dec491a90c5c3e898ea6491b02748308644"
AUTOLOAD='WebTouchE2EReadback="*res://scripts/web_touch_e2e_readback_qa.gd"'
REQUIRED_PINS={
 "godot/assets/ASSET-SOURCES.md",
 "godot/docs/CURRENT-TOUCH-FIRST-COPY-REVIEW.md",
 "godot/export_presets.cfg",
 "godot/project.godot",
 "godot/scenes/everest_nextgen_stage.tscn",
 "godot/scenes/swiss_nextgen_stage.tscn",
 "godot/scripts/advanced_trials.gd",
 "godot/scripts/avalanche.gd",
 "godot/scripts/career_garage.gd",
 "godot/scripts/career_progress.gd",
 "godot/scripts/career_tire_art.gd",
 "godot/scripts/chaos_creator.gd",
 "godot/scripts/cinematic_hud_art.gd",
 "godot/scripts/descent.gd",
 "godot/scripts/descent_hud_art.gd",
 "godot/scripts/everest/everest_launch_panel.gd",
 "godot/scripts/everest/everest_nextgen_stage.gd",
 "godot/scripts/everest_scale_director.gd",
 "godot/scripts/experimental_features.gd",
 "godot/scripts/free_explore_choice.gd",
 "godot/scripts/free_explore_map.gd",
 "godot/scripts/free_explore_panel.gd",
 "godot/scripts/golf_timing_hud.gd",
 "godot/scripts/ipad_web_portrait_layout_policy.gd",
 "godot/scripts/ipad_web_portrait_viewport_review.gd",
 "godot/scripts/ipad_web_responsive_layout_policy.gd",
 "godot/scripts/legacy_tablet_settings_layout.gd",
 "godot/scripts/mode_hub.gd",
 "godot/scripts/mode_navigation.gd",
 "godot/scripts/player_settings.gd",
 "godot/scripts/swiss/swiss_career_touch_launch_panel.gd",
 "godot/scripts/swiss/swiss_nextgen_stage.gd",
 "godot/scripts/tire_lab.gd",
 "godot/scripts/tire_trials.gd",
 "godot/scripts/touch_copy_review.gd",
 "godot/scripts/touch_first_controls.gd",
 "godot/scripts/touch_first_profile.gd",
 "godot/scripts/touch_preference_provenance.gd",
 "godot/scripts/web_profile.gd",
 "godot/scripts/web_status.gd",
 "godot/scripts/web_touch_cancel_bridge.gd",
 "godot/tests/experimental_features_native_qa.gd",
 "godot/tests/legacy_tablet_settings_actual_probe.gd",
 "godot/tests/swiss_career_touch_launch_qa.gd",
 "godot/tests/tire_reference_copy_review_qa.gd",
 "godot/tests/touch_copy_review_source_qa.gd",
 "godot/tests/touch_preference_provenance_qa.gd",
 "godot/tools/build_web.py",
 "godot/tools/ipad_web_full_quality_review.py",
 "godot/tools/ipad_webkit_compat_review.py",
 "godot/tools/test_experimental_earned_career_web.py",
 "godot/tools/test_experimental_features_web.py",
 "godot/tools/test_ipad_webkit_compat_review.py",
 "godot/web/shell.html",
}
def git(root,*args):
 return subprocess.check_output(["git","-C",str(root),*args],stderr=subprocess.STDOUT).decode().strip()
def sha_bytes(data):return hashlib.sha256(data).hexdigest()
def git_blob(data):return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
def sha_file(path):
 h=hashlib.sha256()
 with path.open("rb") as f:
  for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
 return h.hexdigest()
def outside(path,root):
 return not path.resolve().is_relative_to(root.resolve())
def exact_hex(x):return isinstance(x,str) and re.fullmatch(r"[a-f0-9]{40}",x) is not None
def check_runtime(root,ref,tree,pins):
 assert ref==RUNTIME and tree==RUNTIME_TREE
 assert git(root,"rev-parse","HEAD")==ref and git(root,"rev-parse","HEAD^{tree}")==tree
 assert git(root,"rev-parse",PUBLIC+"^{tree}")==PUBLIC_TREE
 subprocess.run(["git","-C",str(root),"merge-base","--is-ancestor",PUBLIC,ref],check=True)
 assert ref!=PUBLIC and REQUIRED_PINS==set(pins), sorted(REQUIRED_PINS-set(pins))
 for path,sha in pins.items():
  assert exact_hex(sha) and not pathlib.PurePosixPath(path).is_absolute() and ".." not in pathlib.PurePosixPath(path).parts
  assert git(root,"rev-parse",ref+":"+path)==sha,(path,sha)
  if path!="godot/project.godot":assert git_blob((root/path).read_bytes())==sha,path
def verify_all_tracked(root,ref,original_project=None):
 # Independently rehash every tracked file byte, including source assets;
 # git status/stat cache alone cannot prove runtime inputs.
 entries=subprocess.check_output(["git","-C",str(root),"ls-tree","-rz",ref]).split(b"\0")
 rows=[];total=0
 for record in entries:
  if not record:continue
  meta,path=record.split(b"\t",1);mode,kind,sha=meta.decode().split();name=path.decode();file=root/name
  assert kind=="blob" and mode in ("100644","100755") and file.is_file() and not file.is_symlink(),(name,mode,kind)
  if name=="godot/project.godot" and original_project is not None:
   raw=original_project;actual=git_blob(raw);n=len(raw)
  else:
   n=file.stat().st_size;h=hashlib.sha1(b"blob "+str(n).encode()+b"\0")
   with file.open("rb") as f:
    for fragment in iter(lambda:f.read(1024*1024),b""):h.update(fragment)
   actual=h.hexdigest()
  assert actual==sha,(name,actual,sha)
  rows.append({"path":name,"git_blob":actual,"bytes":n});total+=n
 return {"tracked_files":len(rows),"tracked_bytes":total,"all_tracked_manifest_sha256":sha_bytes(json.dumps(rows,sort_keys=True,separators=(",",":")).encode())}
def prepare(a):
 root=a.checkout.resolve();record=a.record.resolve();assert a.authorize_scratch_instrumentation and outside(record,root)
 assert not record.exists() and not (root/READBACK_RUNTIME).exists() and not (root/LEGACY_PROBE_RUNTIME).exists() and not (root/ATLAS_PROBE_RUNTIME).exists()
 assert git(root,"status","--porcelain","--untracked-files=all")=="","scratch checkout must be clean"
 pins=json.loads(a.runtime_pins.read_text());assert isinstance(pins,dict)
 check_runtime(root,a.runtime_commit,a.runtime_tree,pins)
 source_inventory=verify_all_tracked(root,a.runtime_commit)
 assert exact_hex(a.qa_commit) and exact_hex(a.readback_blob)
 assert git(root,"rev-parse",a.qa_commit+":"+READBACK_SOURCE)==a.readback_blob
 raw=subprocess.check_output(["git","-C",str(root),"show",a.qa_commit+":"+READBACK_SOURCE])
 assert git_blob(raw)==a.readback_blob
 assert git(root,"rev-parse",a.qa_commit+":"+ATLAS_PROBE_SOURCE)==ATLAS_PROBE_BLOB
 atlas_probe=subprocess.check_output(["git","-C",str(root),"show",a.qa_commit+":"+ATLAS_PROBE_SOURCE]);assert git_blob(atlas_probe)==ATLAS_PROBE_BLOB
 probe=(root/LEGACY_PROBE_SOURCE).read_bytes();assert git_blob(probe)==pins[LEGACY_PROBE_SOURCE]
 project=root/"godot/project.godot";before=project.read_bytes();assert git_blob(before)==pins["godot/project.godot"]
 text=before.decode();assert text.count("[autoload]\n")==1 and AUTOLOAD not in text
 start=text.index("[autoload]\n");match=re.search(r"(?m)^\[.+\]\s*$",text[start+len("[autoload]\n"):]);assert match is not None
 end=start+len("[autoload]\n")+match.start();after=(text[:end]+AUTOLOAD+"\n"+text[end:]).encode()
 # Exactly one new autoload line, all old project bytes preserved.
 assert after.replace((AUTOLOAD+"\n").encode(),b"",1)==before
 script=root/READBACK_RUNTIME;script.write_bytes(raw);(root/LEGACY_PROBE_RUNTIME).write_bytes(probe);(root/ATLAS_PROBE_RUNTIME).write_bytes(atlas_probe);project.write_bytes(after)
 assert git(root,"diff","--name-only","HEAD")=="godot/project.godot" and git(root,"diff","--cached","--name-only","HEAD")==""
 assert set(git(root,"status","--porcelain","--untracked-files=all").splitlines())=={" M godot/project.godot","?? "+READBACK_RUNTIME,"?? "+LEGACY_PROBE_RUNTIME,"?? "+ATLAS_PROBE_RUNTIME}
 result={"public_base":PUBLIC,"public_base_tree":PUBLIC_TREE,"runtime_commit":a.runtime_commit,"runtime_tree":a.runtime_tree,"runtime_pins":pins,"qa_commit":a.qa_commit,"qa_readback_blob":a.readback_blob,"qa_readback_sha256":sha_bytes(raw),"qa_legacy_probe_source_blob":pins[LEGACY_PROBE_SOURCE],"qa_legacy_probe_sha256":sha_bytes(probe),"qa_atlas_probe_source_blob":ATLAS_PROBE_BLOB,"qa_atlas_probe_sha256":sha_bytes(atlas_probe),"original_project_sha256":sha_bytes(before),"instrumented_project_sha256":sha_bytes(after),"only_overlay_paths":["godot/project.godot",READBACK_RUNTIME,LEGACY_PROBE_RUNTIME,ATLAS_PROBE_RUNTIME],"qa_only":True,"public_media_eligible":False,"build_profile":a.profile,"tracked_source":source_inventory}
 record.parent.mkdir(parents=True,exist_ok=True);record.write_text(json.dumps(result,indent=2)+"\n")
 print("QA SCRATCH PREPARED ONLY",record)
def seal(a):
 root=a.checkout.resolve();record=a.record.resolve();dist=a.dist.resolve();out=a.out.resolve()
 assert outside(record,root) and outside(dist,root) and outside(out,root) and outside(out,dist) and not out.exists()
 q=json.loads(record.read_text());assert q["qa_only"] and not q["public_media_eligible"]
 check_runtime(root,q["runtime_commit"],q["runtime_tree"],q["runtime_pins"])
 assert sha_file(root/"godot/project.godot")==q["instrumented_project_sha256"] and sha_file(root/READBACK_RUNTIME)==q["qa_readback_sha256"] and q["qa_legacy_probe_source_blob"]==q["runtime_pins"][LEGACY_PROBE_SOURCE] and git_blob((root/LEGACY_PROBE_SOURCE).read_bytes())==q["qa_legacy_probe_source_blob"] and sha_file(root/LEGACY_PROBE_RUNTIME)==sha_file(root/LEGACY_PROBE_SOURCE)==q["qa_legacy_probe_sha256"] and q["qa_atlas_probe_source_blob"]==ATLAS_PROBE_BLOB and git_blob((root/ATLAS_PROBE_RUNTIME).read_bytes())==ATLAS_PROBE_BLOB and sha_file(root/ATLAS_PROBE_RUNTIME)==q["qa_atlas_probe_sha256"]
 original=(root/"godot/project.godot").read_bytes().replace((AUTOLOAD+"\n").encode(),b"",1)
 assert sha_bytes(original)==q["original_project_sha256"] and verify_all_tracked(root,q["runtime_commit"],original_project=original)==q["tracked_source"]
 assert git(root,"diff","--name-only","HEAD")=="godot/project.godot" and not git(root,"diff","--cached","--name-only","HEAD")
 actual=set(git(root,"status","--porcelain","--untracked-files=all").splitlines());required={" M godot/project.godot","?? "+READBACK_RUNTIME,"?? "+LEGACY_PROBE_RUNTIME,"?? "+ATLAS_PROBE_RUNTIME}
 uids=[name+".uid" for name in (READBACK_RUNTIME,LEGACY_PROBE_RUNTIME,ATLAS_PROBE_RUNTIME) if (root/(name+".uid")).is_file()];allowed=required|{"?? "+name for name in uids};assert actual==allowed,(actual,allowed)
 for name in uids:assert re.fullmatch(r"uid://[a-z0-9]+\s*",(root/name).read_text())
 files={}
 for f in sorted(dist.rglob("*")):
  assert not f.is_symlink(),f
  if f.is_file():files[f.relative_to(dist).as_posix()]={"bytes":f.stat().st_size,"sha256":sha_file(f)}
 assert {"index.html","index.js","index.pck","index.wasm","build-manifest.json"}<=set(files)
 html=(dist/"index.html").read_text()
 dedicated=q["build_profile"]=="dedicated-ipad"
 assert html.count("const WORLD_PREVIEW_EXPORT = "+str(dedicated).lower()+";")==1
 if dedicated:
  assert html.count("window.__tireChaosIpadFullQualityProfile = true;")==1 and html.count("window.__tireChaosTouchProfileRequested = true;")==1
 else:
  assert "window.__tireChaosIpadFullQualityProfile = true;" not in html and "window.__tireChaosTouchProfileRequested = true;" not in html
 m=json.loads((dist/"build-manifest.json").read_text())
 for name,value in m.items():assert name in files and value==files[name],(name,value,files.get(name))
 result={**q,"actual_qa_overlay_status":sorted(actual),"qa_generated_uid_sha256":{name:sha_file(root/name) for name in uids},"files":files,"package_kind":"instrumented_qa_web_export_not_public","artifact_manifest_verified":True}
 out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(result,indent=2)+"\n")
 print("EXACT QA EXPORT SEALED ONLY",len(files),out)
def archive_tree(path):
 raw=path.read_bytes();doc=json.loads(raw)
 assert doc["sha"]==RUNTIME_TREE and not doc["truncated"];entries=doc["tree"]
 records={r["path"]:r for r in entries};assert len(records)==len(entries)
 children={"":[]}
 for name,r in records.items():
  p=pathlib.PurePosixPath(name);assert not p.is_absolute() and ".." not in p.parts and exact_hex(r["sha"])
  par="" if str(p.parent)=="." else str(p.parent)
  children.setdefault(par,[]).append((p.name,r))
  if r["type"]=="tree":children.setdefault(name,[])
 for dirname in sorted(children,key=lambda x:len(pathlib.PurePosixPath(x).parts) if x else 0,reverse=True):
  parts=[]
  for name,r in sorted(children[dirname],key=lambda item:item[0].encode()+(b"/" if item[1]["type"]=="tree" else b"")):
   mode=r["mode"].lstrip("0");assert mode in ("40000","100644","100755") and r["type"] in ("tree","blob")
   parts.append(mode.encode()+b" "+name.encode()+b"\0"+bytes.fromhex(r["sha"]))
  data=b"".join(parts);actual=hashlib.sha1(b"tree "+str(len(data)).encode()+b"\0"+data).hexdigest()
  assert actual==(records[dirname]["sha"] if dirname else RUNTIME_TREE),(dirname,actual)
 godot={p:r for p,r in records.items() if p.startswith("godot/") and r["type"]=="blob"}
 assert REQUIRED_PINS<=set(godot)
 return godot,sha_bytes(raw)
def archive_verify(root,tracked,project_original=None):
 rows=[];total=0
 for name,r in sorted(tracked.items()):
  f=root/name;assert f.is_file() and not f.is_symlink(),name
  if name=="godot/project.godot" and project_original is not None:
   n=len(project_original);actual=git_blob(project_original)
  else:
   n=f.stat().st_size;h=hashlib.sha1(b"blob "+str(n).encode()+b"\0")
   with f.open("rb") as stream:
    for part in iter(lambda:stream.read(1024*1024),b""):h.update(part)
   actual=h.hexdigest()
  assert actual==r["sha"] and n==r["size"],(name,actual,r["sha"],n,r["size"])
  rows.append({"path":name,"git_blob":actual,"bytes":n});total+=n
 return {"tracked_files":len(rows),"tracked_bytes":total,"all_tracked_manifest_sha256":sha_bytes(json.dumps(rows,sort_keys=True,separators=(",",":")).encode())}
def archive_prepare(a):
 import shutil
 src=a.source.resolve();root=a.checkout.resolve();record=a.record.resolve();assert a.authorize_scratch_instrumentation and src!=root and outside(root,src) and outside(record,root) and not root.exists() and not record.exists()
 tracked,tree_sha=archive_tree(a.tree_manifest)
 pins=json.loads(a.runtime_pins.read_text());assert REQUIRED_PINS==set(pins)
 for path,sha in pins.items():assert tracked[path]["sha"]==sha,(path,sha)
 assert exact_hex(a.qa_commit) and exact_hex(a.readback_blob)
 raw=a.qa_readback.read_bytes();assert git_blob(raw)==a.readback_blob
 atlas_probe=a.qa_atlas_probe.read_bytes();assert git_blob(atlas_probe)==ATLAS_PROBE_BLOB
 probe=(src/LEGACY_PROBE_SOURCE).read_bytes();assert git_blob(probe)==pins[LEGACY_PROBE_SOURCE] and LEGACY_PROBE_RUNTIME not in tracked and READBACK_RUNTIME not in tracked and ATLAS_PROBE_RUNTIME not in tracked
 source=archive_verify(src,tracked)
 root.mkdir(parents=True)
 for name,r in tracked.items():
  dest=root/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(src/name,dest);dest.chmod(int(r["mode"][-3:],8))
 assert archive_verify(root,tracked)==source and archive_verify(src,tracked)==source
 project=root/"godot/project.godot";before=project.read_bytes();text=before.decode();assert AUTOLOAD not in text
 end=text.index("\n[",text.index("[autoload]")+len("[autoload]"))+1
 after=(text[:end]+AUTOLOAD+"\n"+text[end:]).encode();assert after.replace((AUTOLOAD+"\n").encode(),b"",1)==before
 project.write_bytes(after);(root/READBACK_RUNTIME).write_bytes(raw);(root/LEGACY_PROBE_RUNTIME).write_bytes(probe);(root/ATLAS_PROBE_RUNTIME).write_bytes(atlas_probe)
 result={"public_base":PUBLIC,"public_base_tree":PUBLIC_TREE,"runtime_commit":RUNTIME,"runtime_tree":RUNTIME_TREE,"runtime_pins":pins,"qa_commit":a.qa_commit,"qa_readback_blob":a.readback_blob,"qa_readback_sha256":sha_bytes(raw),"qa_legacy_probe_source_blob":pins[LEGACY_PROBE_SOURCE],"qa_legacy_probe_sha256":sha_bytes(probe),"qa_atlas_probe_source_blob":ATLAS_PROBE_BLOB,"qa_atlas_probe_sha256":sha_bytes(atlas_probe),"original_project_sha256":sha_bytes(before),"instrumented_project_sha256":sha_bytes(after),"only_overlay_paths":["godot/project.godot",READBACK_RUNTIME,LEGACY_PROBE_RUNTIME,ATLAS_PROBE_RUNTIME],"qa_only":True,"public_media_eligible":False,"build_profile":a.profile,"tracked_source":source,"archive_tree_sha256":tree_sha,"archive_source":str(src),"archive_tree_manifest":str(a.tree_manifest.resolve()),"source_scope":"all immutable tracked Godot inputs; nonruntime repository docs outside export"}
 record.parent.mkdir(parents=True,exist_ok=True);record.write_text(json.dumps(result,indent=2)+"\n")
 print("EXACT ARCHIVE QA SCRATCH PREPARED ONLY",record,source)
def archive_seal(a):
 root=a.checkout.resolve();record=a.record.resolve();dist=a.dist.resolve();out=a.out.resolve()
 assert outside(record,root) and outside(dist,root) and outside(out,root) and outside(out,dist) and not out.exists()
 q=json.loads(record.read_text());assert q["qa_only"] and not q["public_media_eligible"] and q["runtime_commit"]==RUNTIME and q["runtime_tree"]==RUNTIME_TREE
 tracked,tree_sha=archive_tree(pathlib.Path(q["archive_tree_manifest"]));assert tree_sha==q["archive_tree_sha256"]
 raw=(root/"godot/project.godot").read_bytes();original=raw.replace((AUTOLOAD+"\n").encode(),b"",1)
 assert sha_bytes(raw)==q["instrumented_project_sha256"] and sha_bytes(original)==q["original_project_sha256"] and sha_file(root/READBACK_RUNTIME)==q["qa_readback_sha256"] and q["qa_legacy_probe_source_blob"]==q["runtime_pins"][LEGACY_PROBE_SOURCE] and git_blob((root/LEGACY_PROBE_SOURCE).read_bytes())==q["qa_legacy_probe_source_blob"] and sha_file(root/LEGACY_PROBE_RUNTIME)==sha_file(root/LEGACY_PROBE_SOURCE)==q["qa_legacy_probe_sha256"] and q["qa_atlas_probe_source_blob"]==ATLAS_PROBE_BLOB and git_blob((root/ATLAS_PROBE_RUNTIME).read_bytes())==ATLAS_PROBE_BLOB and sha_file(root/ATLAS_PROBE_RUNTIME)==q["qa_atlas_probe_sha256"]
 assert archive_verify(root,tracked,original)==q["tracked_source"] and archive_verify(pathlib.Path(q["archive_source"]),tracked)==q["tracked_source"]
 actual={p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file()}
 required=set(tracked)|{READBACK_RUNTIME,LEGACY_PROBE_RUNTIME,ATLAS_PROBE_RUNTIME};assert actual==required,(sorted(actual-required),sorted(required-actual))
 files={}
 for f in sorted(dist.rglob("*")):
  assert not f.is_symlink(),f
  if f.is_file():files[f.relative_to(dist).as_posix()]={"bytes":f.stat().st_size,"sha256":sha_file(f)}
 assert {"index.html","index.js","index.pck","index.wasm","build-manifest.json"}<=set(files)
 m=json.loads((dist/"build-manifest.json").read_text())
 assert set(m)==set(files)-{"build-manifest.json"}
 for name,value in m.items():assert value==files[name],(name,value,files.get(name))
 html=(dist/"index.html").read_text();dedicated=q["build_profile"]=="dedicated-ipad"
 assert html.count("const WORLD_PREVIEW_EXPORT = "+str(dedicated).lower()+";")==1
 for mark in ("window.__tireChaosIpadFullQualityProfile = true;","window.__tireChaosTouchProfileRequested = true;"):
  assert html.count(mark)==int(dedicated),(mark,dedicated)
 result={**q,"actual_qa_overlay_status":["exact source bytes","only explicit QA autoload, readback script and both exact passive probe copies"],"files":files,"package_kind":"instrumented_qa_web_export_not_public","artifact_manifest_verified":True}
 out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(result,indent=2)+"\n")
 print("EXACT ARCHIVE QA EXPORT SEALED ONLY",len(files),out)
p=argparse.ArgumentParser();sub=p.add_subparsers(dest="action",required=True)
x=sub.add_parser("prepare");x.add_argument("--checkout",type=pathlib.Path,required=True);x.add_argument("--runtime-commit",required=True);x.add_argument("--runtime-tree",required=True);x.add_argument("--runtime-pins",type=pathlib.Path,required=True);x.add_argument("--qa-commit",required=True);x.add_argument("--readback-blob",required=True);x.add_argument("--record",type=pathlib.Path,required=True);x.add_argument("--authorize-scratch-instrumentation",action="store_true");x.add_argument("--profile",choices=["dedicated-ipad","ordinary-touch","ordinary-inherited"],required=True)
x=sub.add_parser("seal");x.add_argument("--checkout",type=pathlib.Path,required=True);x.add_argument("--record",type=pathlib.Path,required=True);x.add_argument("--dist",type=pathlib.Path,required=True);x.add_argument("--out",type=pathlib.Path,required=True)
x=sub.add_parser("prepare-archive");x.add_argument("--source",type=pathlib.Path,required=True);x.add_argument("--checkout",type=pathlib.Path,required=True);x.add_argument("--tree-manifest",type=pathlib.Path,required=True);x.add_argument("--runtime-pins",type=pathlib.Path,required=True);x.add_argument("--qa-commit",required=True);x.add_argument("--readback-blob",required=True);x.add_argument("--qa-readback",type=pathlib.Path,required=True);x.add_argument("--qa-atlas-probe",type=pathlib.Path,required=True);x.add_argument("--record",type=pathlib.Path,required=True);x.add_argument("--profile",choices=["dedicated-ipad","ordinary-touch","ordinary-inherited"],required=True);x.add_argument("--authorize-scratch-instrumentation",action="store_true")
x=sub.add_parser("seal-archive");x.add_argument("--checkout",type=pathlib.Path,required=True);x.add_argument("--record",type=pathlib.Path,required=True);x.add_argument("--dist",type=pathlib.Path,required=True);x.add_argument("--out",type=pathlib.Path,required=True)
a=p.parse_args();{"prepare":prepare,"seal":seal,"prepare-archive":archive_prepare,"seal-archive":archive_seal}[a.action](a)
