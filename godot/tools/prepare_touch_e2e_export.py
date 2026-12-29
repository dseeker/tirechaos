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
READBACK_SOURCE="godot/tests/web_touch_e2e_readback_qa.gd"
READBACK_RUNTIME="godot/scripts/web_touch_e2e_readback_qa.gd"
AUTOLOAD='WebTouchE2EReadback="*res://scripts/web_touch_e2e_readback_qa.gd"'
REQUIRED_PINS={
 "godot/project.godot","godot/export_presets.cfg","godot/scripts/web_status.gd",
 "godot/scripts/web_profile.gd","godot/tools/build_web.py",
 "godot/scripts/player_settings.gd","godot/scripts/mode_navigation.gd",
 "godot/scripts/touch_first_controls.gd","godot/scripts/touch_first_profile.gd","godot/scripts/web_touch_cancel_bridge.gd",
 "godot/scripts/experimental_features.gd","godot/scripts/descent.gd",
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
 assert exact_hex(ref) and exact_hex(tree)
 assert git(root,"rev-parse","HEAD")==ref and git(root,"rev-parse","HEAD^{tree}")==tree
 assert git(root,"rev-parse",PUBLIC+"^{tree}")==PUBLIC_TREE
 subprocess.run(["git","-C",str(root),"merge-base","--is-ancestor",PUBLIC,ref],check=True)
 assert ref!=PUBLIC and REQUIRED_PINS<=set(pins), sorted(REQUIRED_PINS-set(pins))
 for path,sha in pins.items():
  assert exact_hex(sha) and not pathlib.PurePosixPath(path).is_absolute() and ".." not in pathlib.PurePosixPath(path).parts
  assert git(root,"rev-parse",ref+":"+path)==sha,(path,sha)
  if path!="godot/project.godot":assert git_blob((root/path).read_bytes())==sha,path
def prepare(a):
 root=a.checkout.resolve();record=a.record.resolve();assert a.authorize_scratch_instrumentation and outside(record,root)
 assert not record.exists() and not (root/READBACK_RUNTIME).exists()
 assert git(root,"status","--porcelain","--untracked-files=all")=="","scratch checkout must be clean"
 pins=json.loads(a.runtime_pins.read_text());assert isinstance(pins,dict)
 check_runtime(root,a.runtime_commit,a.runtime_tree,pins)
 assert exact_hex(a.qa_commit) and exact_hex(a.readback_blob)
 assert git(root,"rev-parse",a.qa_commit+":"+READBACK_SOURCE)==a.readback_blob
 raw=subprocess.check_output(["git","-C",str(root),"show",a.qa_commit+":"+READBACK_SOURCE])
 assert git_blob(raw)==a.readback_blob
 project=root/"godot/project.godot";before=project.read_bytes();assert git_blob(before)==pins["godot/project.godot"]
 text=before.decode();assert text.count("[autoload]\n")==1 and AUTOLOAD not in text
 start=text.index("[autoload]\n");match=re.search(r"(?m)^\[.+\]\s*$",text[start+len("[autoload]\n"):]);assert match is not None
 end=start+len("[autoload]\n")+match.start();after=(text[:end]+AUTOLOAD+"\n"+text[end:]).encode()
 # Exactly one new autoload line, all old project bytes preserved.
 assert after.replace((AUTOLOAD+"\n").encode(),b"",1)==before
 script=root/READBACK_RUNTIME;script.write_bytes(raw);project.write_bytes(after)
 assert git(root,"diff","--name-only","HEAD")=="godot/project.godot" and git(root,"diff","--cached","--name-only","HEAD")==""
 assert git(root,"status","--porcelain","--untracked-files=all").splitlines()==[" M godot/project.godot","?? "+READBACK_RUNTIME]
 result={"public_base":PUBLIC,"public_base_tree":PUBLIC_TREE,"runtime_commit":a.runtime_commit,"runtime_tree":a.runtime_tree,"runtime_pins":pins,"qa_commit":a.qa_commit,"qa_readback_blob":a.readback_blob,"qa_readback_sha256":sha_bytes(raw),"original_project_sha256":sha_bytes(before),"instrumented_project_sha256":sha_bytes(after),"only_overlay_paths":["godot/project.godot",READBACK_RUNTIME],"qa_only":True,"public_media_eligible":False}
 record.parent.mkdir(parents=True,exist_ok=True);record.write_text(json.dumps(result,indent=2)+"\n")
 print("QA SCRATCH PREPARED ONLY",record)
def seal(a):
 root=a.checkout.resolve();record=a.record.resolve();dist=a.dist.resolve();out=a.out.resolve()
 assert outside(record,root) and outside(dist,root) and outside(out,root) and outside(out,dist) and not out.exists()
 q=json.loads(record.read_text());assert q["qa_only"] and not q["public_media_eligible"]
 check_runtime(root,q["runtime_commit"],q["runtime_tree"],q["runtime_pins"])
 assert sha_file(root/"godot/project.godot")==q["instrumented_project_sha256"] and sha_file(root/READBACK_RUNTIME)==q["qa_readback_sha256"]
 assert git(root,"diff","--name-only","HEAD")=="godot/project.godot" and not git(root,"diff","--cached","--name-only","HEAD")
 actual=set(git(root,"status","--porcelain","--untracked-files=all").splitlines());required={" M godot/project.godot","?? "+READBACK_RUNTIME}
 uid=root/(READBACK_RUNTIME+".uid");allowed=required|({"?? "+READBACK_RUNTIME+".uid"} if uid.is_file() else set());assert actual==allowed,(actual,allowed)
 if uid.is_file():assert re.fullmatch(r"uid://[a-z0-9]+\s*",uid.read_text())
 files={}
 for f in sorted(dist.rglob("*")):
  assert not f.is_symlink(),f
  if f.is_file():files[f.relative_to(dist).as_posix()]={"bytes":f.stat().st_size,"sha256":sha_file(f)}
 assert {"index.html","index.js","index.pck","index.wasm","build-manifest.json"}<=set(files)
 m=json.loads((dist/"build-manifest.json").read_text())
 for name,value in m.items():assert name in files and value==files[name],(name,value,files.get(name))
 result={**q,"actual_qa_overlay_status":sorted(actual),"qa_generated_uid_sha256":sha_file(uid) if uid.is_file() else None,"files":files,"package_kind":"instrumented_qa_web_export_not_public","artifact_manifest_verified":True}
 out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(result,indent=2)+"\n")
 print("EXACT QA EXPORT SEALED ONLY",len(files),out)
p=argparse.ArgumentParser();sub=p.add_subparsers(dest="action",required=True)
x=sub.add_parser("prepare");x.add_argument("--checkout",type=pathlib.Path,required=True);x.add_argument("--runtime-commit",required=True);x.add_argument("--runtime-tree",required=True);x.add_argument("--runtime-pins",type=pathlib.Path,required=True);x.add_argument("--qa-commit",required=True);x.add_argument("--readback-blob",required=True);x.add_argument("--record",type=pathlib.Path,required=True);x.add_argument("--authorize-scratch-instrumentation",action="store_true")
x=sub.add_parser("seal");x.add_argument("--checkout",type=pathlib.Path,required=True);x.add_argument("--record",type=pathlib.Path,required=True);x.add_argument("--dist",type=pathlib.Path,required=True);x.add_argument("--out",type=pathlib.Path,required=True)
a=p.parse_args();(prepare if a.action=="prepare" else seal)(a)
