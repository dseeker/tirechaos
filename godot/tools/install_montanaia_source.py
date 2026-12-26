#!/usr/bin/env python3
"""Stage optional measured Montanaia resources by verified hashes.
Use Python with GDAL 3.10.3, numpy 2.2.4 and Pillow 11.1.0 to regenerate.
An archived exact source package avoids network/version variability.
"""
import argparse, hashlib, json, pathlib, shutil, subprocess, sys, tempfile, tarfile, urllib.request, zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets/elevation/dolomite_montanaia"
M = json.loads((ASSETS / "manifest.json").read_text())
A = json.loads((ASSETS / "montanaia-art-manifest.json").read_text())
FILES = {"montanaia_1m_f32.bin": M["compressed_sha256"]}
FILES.update({n: A[n]["sha256"] for n in ("montanaia-material-palette.jpg", "montanaia-material-mask.png", "montanaia-near-detail.png", "montanaia-vegetation-plan.json")})
def check(path, expected):
    got = hashlib.sha256(path.read_bytes()).hexdigest()
    if got != expected:
        raise ValueError(f"{path.name}: expected {expected}, got {got}")
def fetch(url, name, sha):
    with urllib.request.urlopen(url, timeout=100) as response, name.open("wb") as target:
        shutil.copyfileobj(response, target)
    check(name, sha)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=pathlib.Path, help="exact source archive; avoids network")
    parser.add_argument("--horizon-archive",type=pathlib.Path,help="verified optional exterior raw archive")
    parser.add_argument("--horizon",action="store_true",help="retrieve and verify official exterior raw data")
    parser.add_argument("--raw-dir", type=pathlib.Path, help="verified original DTM ZIP and WMS PNG source files")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="montanaia-source-") as directory:
        tmp = pathlib.Path(directory)
        if args.archive:
            with tarfile.open(args.archive) as source:
                for n, digest in FILES.items():
                    path = "godot/assets/elevation/dolomite_montanaia/" + n
                    member = source.getmember(path)
                    if not member.isfile(): raise ValueError(path)
                    with source.extractfile(member) as f, (tmp / n).open("wb") as out:
                        shutil.copyfileobj(f, out)
                    check(tmp / n, digest)
        else:
            zipname = "DTM01_PCR_047021_RDN2008_TM33.zip"
            sources = [(zipname, M["source_url"], M["source_sha256"])]
            sources += [(r["name"] + ".png", r["source_url"], r["sha256"]) for r in A["source_tile_records"]]
            sources += [("nw-2012-fallback.png", A["fallback_url"], A["fallback_sha256"])]
            for name, url, sha in sources:
                if args.raw_dir:
                    shutil.copyfile(args.raw_dir / name, tmp / name)
                    check(tmp / name, sha)
                else:
                    fetch(url, tmp / name, sha)
            (tmp / "dtm047021").mkdir()
            with zipfile.ZipFile(tmp / zipname) as z:
                for t in M["source_native_tiles"]:
                    matches = [n for n in z.namelist() if pathlib.PurePosixPath(n).name == t["name"]]
                    if len(matches) != 1: raise ValueError(t["name"])
                    p = tmp / "dtm047021" / t["name"]
                    p.write_bytes(z.read(matches[0])); check(p, t["sha256"])
            (tmp / "ortho-source-manifest.json").write_text(json.dumps(A["source_tile_records"]))
            for name in ("prepare_grid.py", "prepare_art.py"):
                shutil.copyfile(ROOT / "tools" / name, tmp / name)
                subprocess.run([sys.executable, str(tmp / name)], check=True)
            (tmp / "montanaia_1m_f32.deflate").rename(tmp / "montanaia_1m_f32.bin")
            for n, digest in FILES.items(): check(tmp / n, digest)
        # All files validated before installing any. No changes to production.
        for n in FILES: shutil.copyfile(tmp / n, ASSETS / n)
    if args.horizon or args.horizon_archive:
        H=json.loads((ASSETS / "montanaia-horizon.json").read_text())
        with tempfile.TemporaryDirectory(prefix="montanaia-exterior-") as directory:
            tmp=pathlib.Path(directory)
            sources=[("N46E012.tif",H["url"],H["source_sha256"]),("far-ortho.png",H["optical"]["url"],H["optical"]["source_sha256"])]
            for name,url,sha in sources:
                if args.horizon_archive:
                    with tarfile.open(args.horizon_archive) as source:
                        member=source.getmember(name)
                        if not member.isfile(): raise ValueError(name)
                        with source.extractfile(member) as f,(tmp/name).open("wb") as out: shutil.copyfileobj(f,out)
                    check(tmp/name,sha)
                else:fetch(url,tmp/name,sha)
            subprocess.run([sys.executable,str(ROOT/"tools/prepare_montanaia_horizon.py"),str(tmp),str(tmp)],check=True)
            generated={"montanaia_horizon_50m.bin":H["encoded_sha256"],"montanaia-horizon-optical.png":H["optical"]["processed_sha256"]}
            for n,sha in generated.items():check(tmp/n,sha)
            for n in generated:shutil.copyfile(tmp/n,ASSETS/n)
    print("PASS exact verified optional Montanaia assets")

if __name__ == "__main__": main()
