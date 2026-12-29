#!/usr/bin/env python3
"""Actual current runner source/engine platform identity, no synthetic flags."""
import argparse,hashlib,json,os,pathlib,subprocess
p=argparse.ArgumentParser()
p.add_argument("--godot",type=pathlib.Path,required=True)
p.add_argument("--out",type=pathlib.Path,required=True)
a=p.parse_args()
def run(cmd):return subprocess.check_output(cmd)
def sha(b):return hashlib.sha256(b).hexdigest()
raw_cpu=run(["lscpu","--json"])
raw_uname=run(["uname","-a"])
entries={v["field"].rstrip(":"):v["data"] for v in json.loads(raw_cpu)["lscpu"]}
engine=a.godot.resolve(strict=True)
engine_version=run([str(engine),"--version"]).decode().strip()
identity={"architecture":entries["Architecture"],"vendor":entries["Vendor ID"],"model":entries["Model name"],"family":entries.get("CPU family"),"stepping":entries.get("Stepping"),"cpu_count":entries.get("CPU(s)"),"cpu_flags":entries.get("Flags"),"kernel":raw_uname.decode().strip(),"os_release":pathlib.Path("/etc/os-release").read_text(),"godot_version":engine_version,"godot_executable_sha256":sha(engine.read_bytes()),"github_run_id":os.environ["GITHUB_RUN_ID"],"github_run_attempt":int(os.environ["GITHUB_RUN_ATTEMPT"]),"github_sha":os.environ["GITHUB_SHA"],"github_ref":os.environ["GITHUB_REF"],"runner_name":os.environ["RUNNER_NAME"]}
assert identity["github_run_attempt"]==1
a.out.write_text(json.dumps(identity,indent=2,sort_keys=True)+"\n")
a.out.with_suffix(".lscpu.json").write_bytes(raw_cpu);a.out.with_suffix(".uname.txt").write_bytes(raw_uname)
print(json.dumps({"identity_sha256":sha(a.out.read_bytes()),"architecture":identity["architecture"],"vendor":identity["vendor"],"model":identity["model"],"godot_version":identity["godot_version"],"godot_executable_sha256":identity["godot_executable_sha256"],"run_id":identity["github_run_id"],"attempt":identity["github_run_attempt"]}))
