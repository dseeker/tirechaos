#!/usr/bin/env python3
"""Install the exact official Voxel Tools GDExtension for native builds.

The native binary is intentionally not vendored in Git. Browser staging
does not copy addons and uses the committed native-baked mesh states.
"""
from __future__ import annotations
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import shutil
import stat
import tempfile
import urllib.request
import zipfile

VERSION = "v1.7x"
URL = f"https://github.com/Zylann/godot_voxel/releases/download/{VERSION}/GodotVoxelExtension.zip"
SHA256 = "600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8"
SIZE = 54_457_774
PREFIX = PurePosixPath("addons/zylann.voxel")
REQUIRED = (
    "LICENSE.md", "voxel.gdextension",
    "bin/libvoxel.linux.editor.x86_64.so",
    "bin/libvoxel.linux.template_release.x86_64.so",
    "bin/libvoxel.windows.template_release.x86_64.dll",
    "bin/libvoxel.macos.template_release.universal.framework/libvoxel.macos.template_release.universal",
)

def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def verify(path: Path) -> None:
    if path.stat().st_size != SIZE or digest(path) != SHA256:
        raise RuntimeError("Official Voxel Tools release archive SHA-256/size mismatch; refusing to install")

def install(project: Path, archive: Path) -> None:
    project = project.resolve()
    if not (project / "project.godot").is_file():
        raise RuntimeError(f"Not a Godot project: {project}")
    verify(archive)
    target = project / Path(PREFIX)
    marker = target / ".tire-chaos-voxel-release"
    if target.exists():
        if marker.is_file() and marker.read_text().strip() == SHA256 and all((target / name).is_file() for name in REQUIRED):
            print(f"Voxel Tools {VERSION} already installed ({SHA256})")
            return
        raise RuntimeError(f"Existing addon is not the pinned Tire Chaos install; refusing to overwrite {target}")
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent, prefix=".voxel-install-") as directory:
        extracted = Path(directory) / "zylann.voxel"
        extracted.mkdir()
        with zipfile.ZipFile(archive) as z:
            for info in z.infolist():
                name = PurePosixPath(info.filename)
                if name.is_absolute() or ".." in name.parts or not name.is_relative_to(PREFIX):
                    raise RuntimeError(f"Unexpected release archive path: {name}")
                if stat.S_ISLNK((info.external_attr >> 16) & 0xFFFF):
                    raise RuntimeError(f"Unexpected symlink in release archive: {name}")
                local = extracted / Path(name.relative_to(PREFIX))
                if info.is_dir():
                    local.mkdir(parents=True, exist_ok=True)
                    continue
                local.parent.mkdir(parents=True, exist_ok=True)
                with z.open(info) as src, local.open("wb") as dst:
                    shutil.copyfileobj(src, dst)
                if "bin/" in local.as_posix():
                    local.chmod(0o755)
        for name in REQUIRED:
            if not (extracted / name).is_file():
                raise RuntimeError(f"Official archive missing required platform file: {name}")
        (extracted / ".tire-chaos-voxel-release").write_text(SHA256 + "\n")
        extracted.rename(target)
    print(f"Installed official Voxel Tools {VERSION} at {target}; sha256={SHA256}")

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--archive", type=Path, help="Use an already downloaded verified official release archive")
    args = parser.parse_args()
    if args.archive is not None:
        install(args.project, args.archive.resolve())
    else:
        with tempfile.TemporaryDirectory(prefix="voxel-tools-release-") as directory:
            archive = Path(directory) / "GodotVoxelExtension.zip"
            request = urllib.request.Request(URL, headers={"User-Agent": "TireChaos-VoxelTools-Installer/1.0"})
            with urllib.request.urlopen(request, timeout=120) as source, archive.open("wb") as dst:
                shutil.copyfileobj(source, dst)
            install(args.project, archive)

if __name__ == "__main__":
    main()
