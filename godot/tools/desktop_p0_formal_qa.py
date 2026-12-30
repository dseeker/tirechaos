#!/usr/bin/env python3
"""Actual formal desktop P0 logical/solver gate and exact ordinary Web seal.
No fake state, renderer claims, game writes or new public file. Python QA only.
"""
from __future__ import annotations
import argparse,hashlib,json,os,pathlib,re,shutil,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[2]
SIZES=("720x400","800x450","960x540","1280x720","1600x900","1920x810")
MODES=["bowling","curling","derby","ring","golf","artist","speed"]
UID_PATH_SHA="a12af9d3b120c87ea2f9af8920378b5114f743432bdaa886f33538fdfb5881da"
UID_SOURCE_SHA="ae976c68062fb6255c5fb46a16defb35fa393a4b22e0c9299439938a878b889a"
def require(ok,why):
    if not ok:raise AssertionError(why)
def git(*args):
    return subprocess.check_output(["git","-C",str(ROOT),*args])
def sha(b):return hashlib.sha256(b).hexdigest()
def identity():
    head=git("rev-parse","HEAD").decode().strip()
    require(head==os.environ.get("GITHUB_SHA"),"actual source matches official workflow")
    return {"source":head,"tree":git("rev-parse","HEAD^{tree}").decode().strip(),"run_id":os.environ["GITHUB_RUN_ID"],"run_attempt":os.environ["GITHUB_RUN_ATTEMPT"]}
def guard(out,phase):
    out.mkdir(parents=True,exist_ok=True)
    identity()
    require(not git("diff","--name-only","HEAD"),"tracked exact source unchanged")
    blobs={}
    for row in git("ls-tree","-r","-z","HEAD").split(b"\0"):
        if not row:continue
        meta,name=row.split(b"\t",1);mode,kind,blob=meta.decode().split()
        if kind=="blob":blobs[name.decode()]=(mode,blob)
    def ignored(n):
        return any(str(q/".gdignore") in blobs for q in pathlib.PurePosixPath(n).parents)
    expected=sorted(n+".uid" for n in blobs if n.startswith("godot/") and n.endswith((".gd",".gdshader",".gdshaderinc")) and n+".uid" not in blobs and not ignored(n))
    path_bytes="".join(n+"\n" for n in expected).encode()
    pins="".join(f"{n}\t{blobs[n[:-4]][1]}\n" for n in expected).encode()
    require(len(expected)==176 and sha(path_bytes)==UID_PATH_SHA and sha(pins)==UID_SOURCE_SHA,"exact reviewed current editor-visible missing sidecar inventory; review future source drift")
    rows=sorted(git("ls-files","--others","--exclude-standard").decode().splitlines())
    if phase=="pre":
        require(not rows,("unexpected untracked before import",rows))
        (out/"expected-uid-paths.txt").write_bytes(path_bytes)
        (out/"expected-uid-source-pins.tsv").write_bytes(pins)
        print("Exact reviewed 176 missing UID paths; no untracked pre-import")
        return
    require(rows==expected,("generated UID path set differs",sorted(set(rows)-set(expected)),sorted(set(expected)-set(rows))))
    results={}
    for name in rows:
        mode,blob=blobs[name[:-4]];r=ROOT/name[:-4];p=ROOT/name
        require(mode=="100644" and len(blob)==40 and r.is_file() and not r.is_symlink() and p.is_file() and not p.is_symlink(),("exact underlying regular tracked resource",name))
        require(git("hash-object","--no-filters",name[:-4]).decode().strip()==blob,("original tracked byte hash",name))
        data=p.read_bytes()
        require(re.fullmatch(rb"uid://[a-z0-9]+\n?",data) is not None,("actual generated UID syntax",name))
        results[name]={"source_blob":blob,"bytes":len(data),"sha256":sha(data)}
    packed=(json.dumps(results,sort_keys=True,indent=2)+"\n").encode()
    (out/f"generated-uid-{phase}.json").write_bytes(packed)
    if phase=="final":require(packed==(out/"generated-uid-post.json").read_bytes(),"actual editor UID sidecar bytes unchanged through routes")
    print("Exact actual 176 generated UID paths/bytes",phase,sha(packed))

def native(godot,out,sizes):
    out.mkdir(parents=True,exist_ok=True);identity()
    report={"identity":identity(),"native_raster_proven":False,"status":"RED_PENDING","sizes":{},"errors":[]}
    def arm(folder,script,args,prefix,profile=None):
        d=out/folder;d.mkdir(parents=True,exist_ok=False)
        env=os.environ.copy()
        for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","XDG_RUNTIME_DIR"):
            target=(profile or d)/key;target.mkdir(mode=0o700,parents=True,exist_ok=True);env[key]=str(target.resolve())
        cmd=[str(godot),"--headless","--path",str(ROOT/"godot"),"--fixed-fps","120","--script",f"res://tests/{script}.gd","--",*args,f"--trace={d.resolve()/'actual.jsonl'}"]
        (d/"command.json").write_text(json.dumps(cmd,indent=2)+"\n")
        rc=124
        with (d/"console.log").open("wb") as stream:
            try:rc=subprocess.run(cmd,env=env,stdout=stream,stderr=subprocess.STDOUT,timeout=300).returncode
            except subprocess.TimeoutExpired:pass
        (d/"exit.txt").write_text(str(rc)+"\n")
        log=(d/"console.log").read_text(errors="replace")
        try:rows=[json.loads(line[len(prefix):]) for line in log.splitlines() if line.startswith(prefix)]
        except (ValueError,TypeError) as e:
            report["errors"].append(f"{folder} malformed actual receipt: {e}");return None
        if rc!=0 or len(rows)!=1 or rows[0].get("failures",1)!=0 or re.search(r"SCRIPT ERROR|Parse Error|Failed to load script|^FAIL ",log,re.M|re.I):
            report["errors"].append(f"{folder} actual route RED");return None
        print("Actual route",folder,rows[0].get("checks"),flush=True)
        return rows[0]
    I="--career-launch-instrument";S="--career-stock-compact-ready";R="--ring-compact-loft-hud";T="--trial-run-hud-review"
    def safe_group(size):
        w,h=map(int,size.split("x"));result={"launch":{},"rail":{},"ring":{}}
        modes=[("instrument",True,False,[I]),("both",True,True,[I,S]),("instrument-negative",False,True,[I,"--no-career-launch-instrument",S]),("stock-negative",True,False,[I,S,"--no-career-stock-compact-ready"]),("stock",False,True,[S])]
        if w>=1280:modes += [("default",False,False,[]),("both-negative",False,False,[I,S,"--no-career-launch-instrument","--no-career-stock-compact-ready"])]
        # Original known narrow both-OFF layout is not described as fixed. Explicit
        # instrument negative plus stock ON is the qualified narrow fallback.
        x={}
        for name,i,s,flags in modes:
            x[name]=arm(f"{size}/launch-{name}","career_launch_combined_review_qa",["--v04-world-preview","--execute-career-combined-qa",f"--combined-width={w}",f"--combined-height={h}",f"--combined-expect-instrument={'on' if i else 'off'}",f"--combined-expect-stock={'on' if s else 'off'}",*flags],"CAREER COMBINED ACTUAL ")
        result["launch"]={k:v["checks"] if v else None for k,v in x.items()}
        if all(x.values()):
            first=x[modes[0][0]]
            try:
                for v in x.values():
                    require(v["initial"]["world_source"]=="res://scripts/irish_regional_terrain.gd" and len(v["samples"])==60 and v["initial"]==first["initial"] and v["samples"]==first["samples"],(size,"exact published Irish signed world and 60-row physical parity"))
            except Exception as e:report["errors"].append(f"{size} launch comparator: {e}")
        for name,flags in (("stock",[]),("positive",[T]),("negative",[T,"--no-trial-run-hud-review"])):
            result["rail"][name]=arm(f"{size}/rail-{name}","trial_run_hud_review_qa",["--execute-trial-live-hud-qa","--capture-mode",f"--trial-live-hud-width={w}",f"--trial-live-hud-height={h}",f"--trial-live-hud-expect={'on' if name=='positive' else 'off'}",R,*flags],"TRIAL HUD ACTUAL ")
            result["ring"][name]=arm(f"{size}/ring-{name}","ring_compact_loft_review_qa",["--execute-ring-compact-loft-qa","--capture-mode","--ring-compact-loft-qa-expect=on",f"--ring-compact-loft-qa-width={w}",f"--ring-compact-loft-qa-height={h}",R,*flags],"RING COMPACT ACTUAL ")
        r=result["rail"];t=result["ring"]
        if all(r.values()) and all(t.values()):
            def physical(row):return [(m["mode"],[z["physical"] for z in m["rows"]]) for m in row["modes"]]
            for profile_name,row in r.items():require(row["expected"]==(profile_name=="positive") and t[profile_name]["expected"] is True and [m["mode"] for m in row["modes"]]==MODES and all(m["same_scene_resume"] and len(m["rows"])==3 for m in row["modes"]),(size,"actual all seven same-scene mode and independent flag witnesses"))
            require(physical(r["stock"])==physical(r["positive"])==physical(r["negative"]),(size,"original exact actual rail physical sampled parity"))
            require(t["stock"]["actual_result"]==t["positive"]["actual_result"]==t["negative"]["actual_result"] and t["stock"]["actual_result"]["points"]==100 and t["stock"]["actual_result"]["landed"] is True,(size,"actual exact full Ring result parity"))
            result["rail"]={k:v["checks"] for k,v in r.items()};result["ring"]={k:v["checks"] for k,v in t.items()}
        else:
            result["rail"]={k:v["checks"] if v else None for k,v in r.items()};result["ring"]={k:v["checks"] if v else None for k,v in t.items()}
        return result
    try:
        for size in sizes:
            try:report["sizes"][size]=safe_group(size)
            except Exception as e:report["errors"].append(f"{size} strict comparator: {e}")
        if "1600x900" in sizes:
            # Existing real Atlas/recordless radial source fixture, no capture override.
            rad={}
            for name,on,flags in (("stock",False,[]),("positive",True,[I]),("negative",False,[I,"--no-career-launch-instrument"])):
                rad[name]=arm(f"radial/{name}","career_exploration_radial_instrument_qa",["--v04-world-preview","--execute-exploration-radial-instrument-qa",f"--exploration-radial-instrument-expect={'on' if on else 'off'}",*flags],"EXPLORATION RADIAL INSTRUMENT ACTUAL ")
            report["radial"]={k:v["checks"] if v else None for k,v in rad.items()}
            if all(rad.values()):
                try:
                    require(rad["stock"]["samples"]==rad["positive"]["samples"]==rad["negative"]["samples"] and rad["stock"]["proof"]==rad["positive"]["proof"]==rad["negative"]["proof"],"original actual radial placement, prelaunch and physical sample parity")
                except Exception as e:report["errors"].append(f"radial comparator: {e}")
            # Actual public setters/config/restarts, independent of ordinary Web real
            # checkbox click gate. No forced game settings or synthetic score.
            prefs=[]
            for script,prefix,execute,expect,save,flags in (
                ("career_launch_combined_review_qa","CAREER COMBINED PREF ","--execute-career-combined-qa",("--combined-expect-instrument","--combined-expect-stock"),"--combined-save",(I,S)),
                ("trial_run_hud_review_qa","TRIAL HUD PREF ","--execute-trial-live-hud-qa",("--trial-live-hud-expect",),"--trial-live-hud-save",(T,)),
                ("ring_compact_loft_review_qa","RING COMPACT PREF ","--execute-ring-compact-loft-qa",("--ring-compact-loft-qa-expect",),"--ring-compact-loft-qa-save",(R,))):
                profile=out/"preferences"/script/"profile"
                for name,on,set_value,extra in (("fresh-save-on",False,"on",[]),("reload-save-off",True,"off",[]),("reload-saved-off",False,"off",[]),("explicit-negative-save-off",False,"off",["--p0-expect-cli-lock",*flags,*["--no-"+f[2:] for f in flags]])):
                    row=arm(f"preferences/{script}/{name}",script,[execute,*[f"{a}={'on' if on else 'off'}" for a in expect],f"{save}={set_value}",*extra],prefix,profile)
                    prefs.append({"script":script,"arm":name,"checks":row["checks"] if row else None})
            report["preferences"]=prefs
        require(not report["errors"],report["errors"])
        report["status"]="GREEN"
    finally:
        (out/"native-result.json").write_text(json.dumps(report,indent=2)+"\n")
    print("ACTUAL DESKTOP P0 NATIVE LOGICAL PRIMARY GREEN",flush=True)

def files(dist):
    rows={}
    for f in sorted(dist.rglob("*")):
        require(not f.is_symlink(),("ordinary export cannot contain symlink",str(f)))
        if f.is_file():
            with f.open("rb") as stream:
                h=hashlib.sha256()
                for b in iter(lambda:stream.read(1024*1024),b""):h.update(b)
            rows[f.relative_to(dist).as_posix()]={"bytes":f.stat().st_size,"sha256":h.hexdigest()}
    require(set(("index.html","index.js","index.pck","index.wasm","build-manifest.json"))<=set(rows),"actual original ordinary package")
    expected=json.loads((dist/"build-manifest.json").read_text())
    require({k:v for k,v in rows.items() if k!="build-manifest.json"}==expected,"actual complete original Web build manifest")
    html=(dist/"index.html").read_text()
    require(html.count("const WORLD_PREVIEW_EXPORT = true;")==1 and "__tireChaosIpadFullQualityProfile" not in html and "__tireChaosTouchProfileRequested" not in html,"ordinary public WorldPreview profile, no iPad")
    return rows
def seal(dist,bundle):
    require(not bundle.exists(),"one fresh same-run internal package")
    before=files(dist);bundle.mkdir(parents=True);shutil.copytree(dist,bundle/"dist")
    require(files(bundle/"dist")==before,"exact same tested public export bytes")
    (bundle/"identity.json").write_text(json.dumps({"identity":identity(),"files":before,"ordinary_public_package":True},indent=2)+"\n")
def verify(bundle,out):
    expected=json.loads((bundle/"identity.json").read_text())
    require(expected["identity"]==identity() and expected["ordinary_public_package"] is True,"same exact current source/run/attempt package")
    require(files(bundle/"dist")==expected["files"],"all original exact public package bytes including manifest")
    out.mkdir(parents=True,exist_ok=True)
    (out/"actual-package-identity.json").write_text(json.dumps(expected,indent=2)+"\n")
    print("Actual same-run exact ordinary package",expected["files"]["index.pck"])

def main():
    p=argparse.ArgumentParser();sub=p.add_subparsers(dest="cmd",required=True)
    g=sub.add_parser("guard");g.add_argument("--out",type=pathlib.Path,required=True);g.add_argument("--phase",choices=("pre","post","final"),required=True)
    n=sub.add_parser("native");n.add_argument("--godot",type=pathlib.Path,required=True);n.add_argument("--out",type=pathlib.Path,required=True);n.add_argument("--sizes",nargs="+",choices=SIZES,required=True)
    s=sub.add_parser("seal");s.add_argument("--dist",type=pathlib.Path,required=True);s.add_argument("--bundle",type=pathlib.Path,required=True)
    v=sub.add_parser("verify");v.add_argument("--bundle",type=pathlib.Path,required=True);v.add_argument("--out",type=pathlib.Path,required=True)
    a=p.parse_args()
    if a.cmd=="guard":guard(a.out,a.phase)
    elif a.cmd=="native":native(a.godot,a.out,a.sizes)
    elif a.cmd=="seal":seal(a.dist,a.bundle)
    else:verify(a.bundle,a.out)
if __name__=="__main__":main()
