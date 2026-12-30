#!/usr/bin/env python3
"""Actual independent native startup/persistence fixture; no platform emulation."""
import argparse,hashlib,json,os,pathlib,re,shutil,subprocess
p=argparse.ArgumentParser();p.add_argument("--godot",required=True);p.add_argument("--project",type=pathlib.Path,required=True);p.add_argument("--fixture",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=False)
flags=("--career-launch-instrument","--career-stock-compact-ready","--trial-run-hud-review","--ring-compact-loft-hud")
negative=tuple("--no-"+x[2:] for x in flags)
cases=[
 ("fresh-default","fresh","off","off","off","",()),
 ("cli-positive","positive","on","off","on","",flags),
 ("cli-negative","negative","off","off","on","off",flags+negative),
 ("persist-save-on","persist","off","off","off","on",()),
 ("persist-reload-on-save-off","persist","on","on","off","off",()),
 ("persist-reload-off","persist","off","off","off","",()),
 ("persist-negative-lock","persist","off","off","on","off",flags+negative),
 ("persist-final-off","persist","off","off","off","",()),
]
receipt=[]
def require(v,label):
    if not v:raise AssertionError(label)
def persist():
    (a.out/"actual.json").write_text(json.dumps(receipt,indent=2)+"\n")
# GDScript outside tracked project: never generate a tracked/hidden fixture file.
fixture=a.out/"native_policy.gd";shutil.copyfile(a.fixture,fixture)
try:
    for label,profile,active,saved,locked,set_value,args in cases:
        out=a.out/label;out.mkdir();env=os.environ.copy()
        for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","XDG_RUNTIME_DIR"):
            path=a.out/"profiles"/profile/key;path.mkdir(parents=True,exist_ok=True,mode=0o700);env[key]=str(path.resolve())
        command=[a.godot,"--headless","--path",str(a.project.resolve()),"--fixed-fps","120","--script",str(fixture.resolve()),"--",f"--expect-active={active}",f"--expect-saved={saved}",f"--expect-locked={locked}",f"--set-preference={set_value}",*args]
        (out/"command.json").write_text(json.dumps(command,indent=2)+"\n")
        with (out/"actual.log").open("wb") as stream:r=subprocess.run(command,env=env,stdout=stream,stderr=subprocess.STDOUT,timeout=60)
        log=(out/"actual.log").read_text(errors="replace");rows=[json.loads(line[len("NATIVE WEB RESPONSIVE POLICY ACTUAL "):]) for line in log.splitlines() if line.startswith("NATIVE WEB RESPONSIVE POLICY ACTUAL ")]
        receipt.append({"arm":label,"exit":r.returncode,"actual":rows});persist()
        require(r.returncode==0 and len(rows)==1 and rows[0]["failures"]==0 and rows[0]["native"] and not rows[0]["owner_exists"] and not re.search(r"SCRIPT ERROR|Parse Error|Failed to load script|^FAIL ",log,re.M|re.I),label+" actual native owner/policy")
    first=receipt[0]["actual"][0]
    require(all((x["actual"][0]["logical"],x["actual"][0]["mode"],x["actual"][0]["aspect"],x["actual"][0]["scale_3d"])==(first["logical"],first["mode"],first["aspect"],first["scale_3d"]) for x in receipt),"all actual native viewport/quality witnesses unchanged")
    require(receipt[4]["actual"][0]["after_hash"]==receipt[5]["actual"][0]["before_hash"]==receipt[6]["actual"][0]["before_hash"]==receipt[6]["actual"][0]["after_hash"]==receipt[7]["actual"][0]["before_hash"],"actual persisted OFF file byte parity across ordinary/locked/native restart")
    print("ACTUAL NATIVE WEB OWNER OFF GREEN")
finally:persist()
