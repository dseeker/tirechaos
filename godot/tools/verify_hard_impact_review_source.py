"""Detached exact tracked source and one export identity; no build/host actions."""
import argparse,hashlib,json,os,re,subprocess
from pathlib import Path
from validate_web_legal_launch_route import check as require
from web_hard_impact_export_provenance import verify_export
ROOT=Path(__file__).resolve().parents[1]
PINS_FILE=ROOT/"docs/WEB-V046-SCOPED-MATERIAL-LEGAL-ROUTE-PINS.json"
ENGINE="4.8.stable.official.6b1d9928d"
ENGINE_FILES={"index.js":"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16","index.wasm":"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0"}
HASH=re.compile(r"[0-9a-f]{40}")
def canonical(obj):return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(",",":"),allow_nan=False).encode()).hexdigest()
def git(root,*args):return subprocess.check_output(["git","-C",str(root),*args])
def blob_sha(path):
    size=path.stat().st_size;h=hashlib.sha1(b"blob "+str(size).encode()+b"\0")
    with path.open("rb") as f:
        for chunk in iter(lambda:f.read(1<<20),b""):h.update(chunk)
    return h.hexdigest()
def source(root,expected_sha,expected_tree,expected_godot_tree):
    require(all(HASH.fullmatch(x) for x in (expected_sha,expected_tree,expected_godot_tree)),"root-reviewed exact source/tree pins")
    actual_sha=git(root,"rev-parse","HEAD").decode().strip();actual_tree=git(root,"rev-parse","HEAD^{tree}").decode().strip();actual_godot_tree=git(root,"rev-parse","HEAD:godot").decode().strip()
    require((actual_sha,actual_tree,actual_godot_tree)==(expected_sha,expected_tree,expected_godot_tree),"exact detached checkout")
    require(not git(root,"status","--porcelain","--untracked-files=no").strip(),"no tracked source drift")
    entries={}
    for row in git(root,"ls-tree","-r","-z","HEAD:godot").split(b"\0"):
        if not row:continue
        meta,path=row.split(b"\t",1);mode,kind,sha=meta.decode().split();rel=path.decode()
        require(kind=="blob" and mode in ("100644","100755"),"ordinary tracked source blob")
        f=root/"godot"/rel
        require(f.is_file() and not f.is_symlink() and blob_sha(f)==sha and ("100755" if f.stat().st_mode&0o111 else "100644")==mode,"actual exact tracked bytes/mode "+rel)
        entries[rel]={"sha":sha,"mode":mode}
    pins=json.loads(PINS_FILE.read_text())
    require(all(entries.get(k)==v for k,v in pins["actual_source_pins"].items()),"actual exact scoped legal material runtime/QA source pins")
    require(len(entries)>=pins["composition_tracked_godot_blobs"],"all source blobs retained")
    untracked=sorted(str(p.relative_to(root/"godot")) for p in (root/"godot").rglob("*") if p.is_file() and ".godot" not in p.parts and str(p.relative_to(root/"godot")) not in entries)
    return {"source_sha":actual_sha,"tree_sha":actual_tree,"godot_tree_sha":actual_godot_tree,"tracked_paths":len(entries),"tracked_blob_manifest_sha256":canonical(entries),"source_pins":pins["actual_source_pins"],"inherited_untracked":untracked,"tracked_exact":True}
def export_identity(pre,post,dist,engine):
    for k in ("source_sha","tree_sha","godot_tree_sha","tracked_paths","tracked_blob_manifest_sha256","source_pins","tracked_exact"):
        require(pre[k]==post[k],"exact pre/post build tracked source "+k)
    require(pre["tracked_exact"] is post["tracked_exact"] is True and engine==ENGINE,"actual official editor version")
    prov=verify_export(dist)
    require((Path(dist)/"index.html").read_bytes().count(b"const WORLD_PREVIEW_EXPORT = true;")==1,"actual world-preview export")
    require(all(prov["files"][k]["sha256"]==v for k,v in ENGINE_FILES.items()),"same exact official Web template JS/wasm")
    return {"source_pre":pre,"source_post":post,"actual_editor_version":engine,"export_profile":"world-preview","export_provenance":prov,"pck_sha256":prov["files"]["index.pck"]["sha256"]}
def verify_identity(identity,expected_source,expected_tree,expected_godot_tree,dist,expected_pck):
    require(set(identity)=={"source_pre","source_post","actual_editor_version","export_profile","export_provenance","pck_sha256"},"actual source/export receipt fields")
    for x in (identity["source_pre"],identity["source_post"]):
        require((x["source_sha"],x["tree_sha"],x["godot_tree_sha"])==(expected_source,expected_tree,expected_godot_tree) and x["tracked_exact"] is True,"root-reviewed actual source receipt")
        require(x["source_pins"]==json.loads(PINS_FILE.read_text())["actual_source_pins"],"exact persisted actual runtime source pins")
    require(identity==export_identity(identity["source_pre"],identity["source_post"],dist,identity["actual_editor_version"]),"independent full export rehash and source receipt")
    require(identity["pck_sha256"]==expected_pck,"exact one shared PCK")
    return identity

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--checkout",type=Path,required=True);p.add_argument("--source-sha",required=True);p.add_argument("--source-tree",required=True);p.add_argument("--godot-tree",required=True)
    p.add_argument("--out",type=Path,required=True);p.add_argument("--precheck",type=Path);p.add_argument("--dist",type=Path);p.add_argument("--godot",default="godot")
    a=p.parse_args()
    require((a.precheck is None)==(a.dist is None),"both checked pre-source and actual exported dist required")
    post=source(a.checkout.resolve(),a.source_sha,a.source_tree,a.godot_tree)
    if a.precheck is None:result=post
    else:
        version=subprocess.check_output([a.godot,"--version"],text=True).strip()
        result=export_identity(json.loads(a.precheck.read_text()),post,a.dist,version)
    a.out.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
if __name__=="__main__":main()
