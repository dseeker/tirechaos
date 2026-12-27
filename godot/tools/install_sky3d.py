#!/usr/bin/env python3
"""Install the exact unmodified Sky3D release; fail closed on mismatched bytes."""
import argparse, hashlib, io, json, pathlib, shutil, tempfile, urllib.request, zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
PIN = json.loads((ROOT / "vendor/sky3d/PIN.json").read_text())
TARGET = ROOT / "addons/sky_3d"
PREFIX = "addons/sky_3d/"
def digest(data):
    return hashlib.sha256(data).hexdigest()
def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=pathlib.Path, help="Local copy of official release ZIP")
    args = parser.parse_args()
    if args.archive:
        payload = args.archive.read_bytes()
    else:
        with urllib.request.urlopen(PIN["release_url"], timeout=60) as response:
            payload = response.read(PIN["archive_bytes"] + 1)
    if len(payload) != PIN["archive_bytes"] or digest(payload) != PIN["archive_sha256"]:
        raise SystemExit("Sky3D pinned archive length/digest mismatch")
    with zipfile.ZipFile(io.BytesIO(payload)) as archive:
        files = {}
        for member in archive.infolist():
            if not member.filename.startswith(PREFIX) or member.is_dir():
                continue
            rel = pathlib.PurePosixPath(member.filename[len(PREFIX):])
            if rel.is_absolute() or ".." in rel.parts or rel in files or (member.external_attr >> 16) & 0o170000 == 0o120000:
                raise SystemExit("Unsafe or duplicate addon member")
            files[rel] = archive.read(member)
        if len(files) != PIN["addon_file_count"]:
            raise SystemExit("Unexpected addon tree count")
        for path, expected in PIN["required_sha256"].items():
            if digest(files[pathlib.PurePosixPath(path)]) != expected:
                raise SystemExit("Sky3D required source digest mismatch: " + path)
        if TARGET.exists():
            if all((TARGET / rel).is_file() and digest((TARGET / rel).read_bytes()) == digest(data) for rel, data in files.items()):
                print("Verified existing exact upstream Sky3D addon")
                return
            raise SystemExit("Existing Sky3D addon differs; refusing overwrite")
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=TARGET.parent) as tmp:
            staging = pathlib.Path(tmp) / "sky_3d"
            for rel, data in files.items():
                dest = staging / rel
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(data)
            shutil.move(staging, TARGET)
        print("Installed exact upstream Sky3D", PIN["version"], digest(payload))
if __name__ == "__main__":
    main()
