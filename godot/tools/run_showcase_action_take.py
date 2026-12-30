#!/usr/bin/env python3
"""Explicit local-only launcher for one held exact-release capture arm.
No workflow, export, release upload, retries, or automatic fallback.
"""
import argparse,json,os,pathlib,signal,subprocess,sys
from verify_showcase_action_takes import verify,SOURCE,TREE,TAG
ROOT=pathlib.Path(__file__).resolve().parents[2]
SCRIPTS={"everest":"showcase_everest_natural_action_take.gd","creator":"showcase_creator_action_take.gd","irish":"showcase_irish_stock_action_take.gd"}
ALLOWED={"docs/V046-SHOWCASE-ACTION-FIRST-SHOT-BOARD.md","docs/V046-SHOWCASE-ACTION-HARNESS-REVIEW.md",
"godot/tests/showcase_action_release_receipt.gd","godot/tests/showcase_everest_natural_action_take.gd","godot/tests/showcase_creator_action_take.gd","godot/tests/showcase_irish_stock_action_take.gd","godot/tests/showcase_irish_wildlife_orbit_route.gd","godot/tests/showcase_capture_clock.gd","godot/tests/showcase_lens_observer.gd","godot/tools/verify_showcase_action_takes.py","godot/tools/run_showcase_action_take.py"}
PROD=["godot/scripts","godot/assets","godot/scenes","godot/shaders","godot/project.godot","godot/export_presets.cfg","godot/web"]
def req(ok,label):
    if not ok:raise RuntimeError(label)
def git(*args):
    return subprocess.check_output(["git",*args],cwd=ROOT,text=True,timeout=30).strip()
def production_guard():
    req(git("rev-parse",SOURCE+"^{tree}")==TREE,"exact released tree")
    changed=set(git("diff","--name-only",SOURCE,"--").splitlines())
    req(changed<=ALLOWED,"only held capture QA/docs overlay paths, no runtime changes")
    req(not git("status","--porcelain","--untracked-files=all","--",*PROD),"no local modified/untracked production paths")
    req(not git("diff","--name-only",SOURCE,"--",*PROD),"exact production source")
    req(not git("diff","--name-only","HEAD","--"),"clean tracked QA and runtime source")
def api(path):
    return json.loads(subprocess.check_output(["gh","api","repos/dseeker/tirechaos/"+path],cwd=ROOT,text=True,timeout=30))
def receipt(config,arm_dir):
    release=api("releases/tags/"+TAG);ref=api("git/ref/tags/"+TAG)
    req(release["id"]==502908856 and release["tag_name"]==TAG and release["draft"] is False and release["published_at"]=="2026-12-29T19:26:29Z" and ref["object"]["type"]=="commit" and ref["object"]["sha"]==SOURCE,"actual public release/tag verified before capture")
    raw={"format":1,"source_commit":SOURCE,"source_tree":TREE,"release_tag":TAG,"release_id":release["id"],"draft":release["draft"],"published_at":release["published_at"],"tag_commit":ref["object"]["sha"],"production_paths_exact":True,"configuration":config,"qa_overlay_head":git("rev-parse","HEAD")}
    p=arm_dir/"public-release-receipt.json";p.write_text(json.dumps(raw,indent=2)+"\n");return p,raw
def run(args,env,log,timeout):
    with log.open("wb") as f:
        # Xvfb wrapper and its renderer descendants must be bounded too.
        # Preserve log and all partial evidence on timeout, no fallback.
        proc=subprocess.Popen(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,start_new_session=True)
        try:
            rc=proc.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            try:os.killpg(proc.pid,signal.SIGTERM)
            except ProcessLookupError:pass
            try:proc.wait(timeout=10)
            except subprocess.TimeoutExpired:
                try:os.killpg(proc.pid,signal.SIGKILL)
                except ProcessLookupError:pass
                proc.wait()
            # Even if the wrapper exited on TERM, its group may contain a
            # surviving renderer. Kill remaining members, not other jobs.
            try:os.killpg(proc.pid,signal.SIGKILL)
            except ProcessLookupError:pass
            raise
        if rc:raise subprocess.CalledProcessError(rc,args)
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--godot",required=True,type=pathlib.Path)
    p.add_argument("--kind",required=True,choices=SCRIPTS)
    p.add_argument("--mode",required=True,choices=["parse-only","headless-route","native"])
    p.add_argument("--out",required=True,type=pathlib.Path)
    p.add_argument("--camera",type=int)
    p.add_argument("--creator-layout",choices=["chain-v1","staggered-v2"],default="chain-v1")
    p.add_argument("--heading",type=float,default=90.)
    p.add_argument("--power",type=float,default=4.)
    p.add_argument("--headless-proof",type=pathlib.Path)
    p.add_argument("--approved-native-capture",action="store_true")
    a=p.parse_args();production_guard()
    a.godot=a.godot.resolve();req(a.godot.is_file(),"explicit exact Godot executable")
    banner=subprocess.check_output([str(a.godot),"--version"],text=True,timeout=15).strip()
    req(banner.startswith("4.8.stable") and "6b1d9928d" in banner,"exact expected actual Godot4.8 stable build")
    view=a.camera if a.camera is not None else (2 if a.kind=="everest" else 1)
    if a.kind=="everest":req(view in [2,3] and a.heading in [0.,90.,270.,330.] and a.power in [.5,4.],"predeclared original legal geographic choice")
    if a.kind=="creator":req(view in [0,1,2],"actual original Creator camera")
    else:req(a.creator_layout=="chain-v1","Creator recipe only applies to Creator")
    if a.kind=="irish":req(a.camera is None,"original automatic orbit only")
    cfg={"kind":a.kind,"view":view if a.kind!="irish" else "automatic","heading":a.heading if a.kind=="everest" else 0.,"power":a.power if a.kind=="everest" else "original legal config","engine":banner}
    if a.kind=="creator":cfg["recipe"]=a.creator_layout
    d=a.out.resolve();req(d!=ROOT and ROOT not in d.parents and not d.exists(),"new isolated output outside source")
    if a.mode=="native":
        req(a.approved_native_capture and a.headless_proof is not None,"separate native approval and actual prior qualified route")
        old,_,_,_,_,_=verify(a.headless_proof.resolve(),a.kind,True)
        req(old["release_receipt"]["configuration"]==cfg and old["release_receipt"]["qa_overlay_head"]==git("rev-parse","HEAD"),"prior exact same launch configuration and QA overlay")
    d.mkdir(parents=True,exist_ok=False)
    env=os.environ.copy()
    for key,name in [("XDG_DATA_HOME","data"),("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache")]:
        env[key]=str(d/name);(d/name).mkdir()
    proof,raw_receipt=receipt(cfg,d)
    gd=str(a.godot);common=[gd,"--headless","--path","godot"]
    script="res://tests/"+SCRIPTS[a.kind]
    if a.mode=="parse-only":
        run([gd,"--headless","--editor","--path","godot","--import","--quit"],env,d/"import.log",300)
        run(common+["--check-only","--script",script],env,d/"parser.log",30)
        production_guard();return
    req((ROOT/"godot/.godot/global_script_class_cache.cfg").exists(),"actual imported source prerequisite")
    run(common+["--check-only","--script",script],env,d/"parser.log",30)
    raw=d/"raw"
    flags=["--v04-world-preview","--capture-mode","--lens-effects","--film-look","--film-grade","--trace-stride=1"]
    if a.kind=="everest":flags += ["--true-scale-everest","--surveyed-cinema-lighting","--action-everest-camera="+str(view),"--action-everest-heading="+str(a.heading),"--action-everest-power="+str(a.power)]
    if a.kind=="creator":flags += ["--dev-trial-tires","--action-creator-camera="+str(view),"--action-creator-layout="+a.creator_layout]
    if a.kind=="irish":flags += ["--irish-scale","--desktop-outdoor-contact-look"]
    flags += ["--capture-dir="+str(raw),"--capture-source-sha="+SOURCE,"--capture-release-tag="+TAG,"--trace="+str(raw/"runtime.jsonl"),"--capture-release-receipt="+str(proof)]
    if a.mode=="headless-route":
        run(common+["--fixed-fps","30","--resolution","1280x720","--script",script,"--",*flags,"--showcase-headless-route-proof"],env,d/"route.log",240 if a.kind=="everest" else 90)
    else:
        preflight='set -euo pipefail; xdpyinfo > "$1" 2>&1; grep -Eq "dimensions:[[:space:]]+1280x720 pixels" "$1"; shift; env -u DISPLAY -u WAYLAND_DISPLAY vulkaninfo --summary > "$1" 2>&1; shift; exec "$@"'
        cmd=["xvfb-run","-a","-s","-screen 0 1280x720x24 -nolisten tcp","bash","-c",preflight,"bash",str(d/"xdpyinfo.log"),str(d/"vulkaninfo.log"),gd,"--path","godot","--rendering-method","forward_plus","--rendering-driver","vulkan","--gpu-index","0","--display-driver","x11","--audio-driver","Dummy","--resolution","1280x720","--fixed-fps","30","--script",script,"--",*flags]
        run(cmd,env,d/"native.log",480)
    production_guard()
    check=[sys.executable,str(ROOT/"godot/tools/verify_showcase_action_takes.py"),str(raw),"--kind",a.kind]
    if a.mode=="headless-route":check+=["--route-only"]
    else:check+=["--headless-proof",str(a.headless_proof.resolve())]
    run(check,env,d/"independent.log",60)
    production_guard()
if __name__=="__main__":main()
