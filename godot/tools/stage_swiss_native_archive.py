#!/usr/bin/env python3
"""Regenerate/cache/install exact complete Swiss 2m native build input only.

The canonical ZIP is ZIP_STORED (terrain residuals are already compressed);
fixed metadata makes the entire archive SHA reproducible cross-runner. The
runtime has no downloader. An absent archive in a normal build stays pilot.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

from verify_swiss_full_2m_detail import verify, FULL_PREFIX

MANIFEST_SHA="2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3"
ARCHIVE_SHA="0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f"
NOTICE_SHA="e6a7dac2b1ebe568e1b450d19372787b82e08c80cfe852ea0ec50bff4bb1f716"
ARCHIVE_SIZE=26237764

def digest(b):return hashlib.sha256(b).hexdigest()
def entries(m):return sorted(["NOTICE.md","manifest.json"]+[r["file"] for r in m["chunks"] if r["location"]=="full"])
def canonicalize(read,path,pilot):
    m=json.loads(read("manifest.json"));names=entries(m)
    assert len(names)==216 and len(set(names))==216
    assert digest(read("NOTICE.md"))==NOTICE_SHA
    verify(pilot,read,MANIFEST_SHA)
    with zipfile.ZipFile(path,"w",compression=zipfile.ZIP_STORED) as out:
        for name in names:
            info=zipfile.ZipInfo(FULL_PREFIX+name,date_time=(1980,1,1,0,0,0))
            info.create_system=3;info.external_attr=0o100644<<16;info.compress_type=zipfile.ZIP_STORED
            out.writestr(info,read(name))
    assert path.stat().st_size==ARCHIVE_SIZE and digest(path.read_bytes())==ARCHIVE_SHA

def verified_install(archive,swiss):
    assert archive.stat().st_size==ARCHIVE_SIZE and digest(archive.read_bytes())==ARCHIVE_SHA,"Canonical native archive SHA mismatch"
    folder=swiss/"detail_full"
    with zipfile.ZipFile(archive) as z:
        read=lambda name:z.read(FULL_PREFIX+name)
        names=entries(json.loads(read("manifest.json")))
        assert z.namelist()==[FULL_PREFIX+name for name in names]
        verify(swiss/"detail",read,MANIFEST_SHA)
        assert digest(read("NOTICE.md"))==NOTICE_SHA
        # Build stages only. Stale or partial previous generated data cannot
        # survive a second build; no path from archive is ever extracted blindly.
        folder.mkdir(parents=True,exist_ok=True)
        assert all(p.is_file() and (p.name in names) for p in folder.iterdir()),"Unexpected file in full archive staging folder"
        marker=folder/"manifest.json"
        if marker.exists():marker.unlink()
        for name in names:
            if name!="manifest.json":(folder/name).write_bytes(read(name))
        marker.write_bytes(read("manifest.json"))
        verify(swiss/"detail",lambda name:(folder/name).read_bytes(),MANIFEST_SHA)
    print("CONTIGUOUS_SWISS_NATIVE_SOURCE",json.dumps({"archive_sha256":ARCHIVE_SHA,"manifest_sha256":MANIFEST_SHA,"archive_bytes":ARCHIVE_SIZE,"total_chunks":256,"web_included":False,"runtime_download":False,"default_enabled":False},sort_keys=True),flush=True)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",type=Path,required=True,help="isolated native project staging checkout")
    parser.add_argument("--archive",type=Path,required=True,help="canonical ZIP cache; exact SHA is always required")
    parser.add_argument("--source-cache",type=Path,required=True,help="official checksummed COG cache")
    parser.add_argument("--from-verified-review-zip",type=Path,help="optional offline input: previous exact source content; canonicalize and verify")
    parser.add_argument("--godot",default="godot")
    parser.add_argument("--source-python",default="/usr/bin/python3",help="Python with GDAL and NumPy")
    args=parser.parse_args()
    root=args.project.resolve();swiss=root/"assets/elevation/swiss"
    archive=args.archive.resolve();archive.parent.mkdir(parents=True,exist_ok=True)
    if archive.exists():
        print("Checking cached canonical full2m source",archive,flush=True)
    else:
        with tempfile.TemporaryDirectory(prefix="swiss-native-source-",dir=archive.parent) as tmp:
            temp=Path(tmp);candidate=temp/"native-data.zip"
            if args.from_verified_review_zip:
                with zipfile.ZipFile(args.from_verified_review_zip) as previous:
                    assert len(previous.namelist())==216 and len(set(previous.namelist()))==216
                    canonicalize(lambda name:previous.read(FULL_PREFIX+name),candidate,swiss/"detail")
            else:
                base=temp/"base.f32";generated=temp/"detail_full"
                subprocess.run([args.godot,"--headless","--path",str(root),"--script","res://tools/export_swiss_source_posts.gd","--",f"--out={base}"],check=True)
                subprocess.run([args.source_python,str(root/"tools/prepare_swiss_full_2m_detail.py"),"--base-posts",str(base),"--cache",str(args.source_cache.resolve()),"--out",str(generated),"--swiss-assets",str(swiss)],check=True)
                shutil.copyfile(swiss/"detail_full/NOTICE.md",generated/"NOTICE.md")
                canonicalize(lambda name:(generated/name).read_bytes(),candidate,swiss/"detail")
            candidate.replace(archive)
    verified_install(archive,swiss)

if __name__=="__main__":main()
