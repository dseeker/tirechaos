#!/usr/bin/env python3
"""Build a browser-only staged copy. Desktop originals remain untouched."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ASSET_LIMIT = 1024
MAX_PACK_BYTES = 160 * 1024 * 1024

def run(command):
    print("+", *map(str, command), flush=True)
    subprocess.run([str(x) for x in command], check=True)

def adjust_import(path: Path):
    # Source files, .import files and resource UIDs in the desktop project
    # are not changed. The staged import still uses the original photogrammetry.
    s = path.read_text()
    if 'importer="texture"' not in s:
        return
    s = re.sub(r"(?m)^process/size_limit=.*$", f"process/size_limit={ASSET_LIMIT}", s)
    # Lossy WebP is efficient on loading and avoids reliance on optional
    # GPU texture compression extensions. HDR panorama stays lossless.
    if not path.name.endswith(".hdr.import"):
        s = re.sub(r"(?m)^compress/mode=.*$", "compress/mode=1", s)
        s = re.sub(r"(?m)^compress/lossy_quality=.*$", "compress/lossy_quality=0.82", s)
    s = re.sub(r"(?m)^detect_3d/compress_to=.*$", "detect_3d/compress_to=0", s)
    path.write_text(s)

def configure_stage(stage: Path, reuse: bool, world_preview: bool = False):
    marker = stage / ".tire-chaos-web-staging"
    if stage.exists() and any(stage.iterdir()) and not (reuse and marker.is_file()):
        raise RuntimeError(f"Staging path is not a blank/marked web workspace: {stage}")
    stage.mkdir(parents=True, exist_ok=True)
    for name in ("scripts", "shaders", "scenes", "assets", "web"):
        # Existing cached .godot only on explicit local development reuse;
        # production CI always starts in a fresh staging directory.
        shutil.copytree(ROOT / name, stage / name, dirs_exist_ok=True)
    for name in ("project.godot", "export_presets.cfg", "LICENSE"):
        shutil.copy2(ROOT / name, stage / name)
    if (stage / "addons/zylann.voxel").exists():
        raise RuntimeError("Native Voxel Tools addon is not supported by Web exports")
    marker.write_text("Browser build only; source is preserved.\n")
    shell = stage / "web/shell.html"
    shell_text = shell.read_text()
    default_marker = "const WORLD_PREVIEW_EXPORT = false;"
    if shell_text.count(default_marker) != 1:
        raise RuntimeError("The fixed world preview export marker is missing or ambiguous")
    if world_preview:
        shell.write_text(shell_text.replace(default_marker, "const WORLD_PREVIEW_EXPORT = true;"))
    project = stage / "project.godot"
    s = project.read_text()
    s = s.replace('config/features=PackedStringArray("4.8", "Forward Plus")',
                  'config/features=PackedStringArray("4.8", "GL Compatibility")')
    s = s.replace('renderer/rendering_method="forward_plus"','renderer/rendering_method="gl_compatibility"')
    s = s.replace('lights_and_shadows/use_physical_light_units=true',
                  'lights_and_shadows/use_physical_light_units=false')
    s = s.replace('textures/vram_compression/import_etc2_astc.web=true',
                  'textures/vram_compression/import_etc2_astc=true')
    project.write_text(s)
    for path in (stage/"assets").rglob("*.import"):
        adjust_import(path)

def build(stage: Path, output: Path, godot: str, reuse: bool, world_preview: bool = False):
    if stage == ROOT.resolve() or ROOT.resolve() in stage.parents:
        raise RuntimeError("Stage must be outside the original Godot source")
    configure_stage(stage, reuse, world_preview)
    if output.exists() and any(output.iterdir()) and not reuse:
        raise RuntimeError(f"Choose an empty export directory: {output}")
    output.mkdir(parents=True, exist_ok=True)
    run([godot, "--headless", "--path", stage, "--editor", "--import", "--quit"])
    run([godot, "--headless", "--path", stage, "--export-release", "Web", output / "index.html"])
    for filename in ("index.html", "index.js", "index.wasm", "index.pck"):
        artifact = output / filename
        if not artifact.is_file() or artifact.stat().st_size == 0:
            raise RuntimeError(f"Missing exported game file: {artifact}")
    html = (output / "index.html").read_text()
    expected = f"const WORLD_PREVIEW_EXPORT = {str(world_preview).lower()};"
    if html.count(expected) != 1:
        raise RuntimeError("Exported game shell does not match explicit build profile")
    pack = output / "index.pck"
    if pack.stat().st_size > MAX_PACK_BYTES:
        raise RuntimeError(f"Web PCK exceeds {MAX_PACK_BYTES//(1024*1024)} MiB budget: {pack.stat().st_size}")
    (output / ".nojekyll").touch()
    for source, name in [(ROOT / "LICENSE","LICENSE"),(ROOT / "assets/ASSET-SOURCES.md","ASSET-SOURCES.md"),(ROOT / "assets/fonts/OFL.txt","FONT-OFL.txt"),(ROOT / "assets/voxel/VOXEL-TOOLS-LICENSE.md","VOXEL-TOOLS-LICENSE.md")]:
        shutil.copy2(source, output / name)
    manifest = {}
    for artifact in sorted(output.iterdir()):
        if artifact.is_file():
            with artifact.open("rb") as f:
                digest=hashlib.sha256()
                for chunk in iter(lambda: f.read(1024*1024), b""):
                    digest.update(chunk)
                manifest[artifact.name] = {"bytes": artifact.stat().st_size, "sha256":digest.hexdigest()}
    (output/"build-manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    print(f"Web export validated: PCK {pack.stat().st_size / (1024*1024):.1f} MiB, total {sum(v['bytes'] for v in manifest.values())/(1024*1024):.1f} MiB",flush=True)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--output",type=Path,required=True)
    p.add_argument("--stage-dir",type=Path)
    p.add_argument("--godot",default="godot")
    p.add_argument("--reuse-staging",action="store_true",help="local iteration only (never used in release CI)")
    p.add_argument("--world-preview",action="store_true",help="separate experimental v0.4 build; never a stable release default")
    args=p.parse_args()
    if args.stage_dir:
        build(args.stage_dir.resolve(),args.output.resolve(),args.godot,args.reuse_staging,args.world_preview)
    else:
        with tempfile.TemporaryDirectory(prefix="tire-chaos-web-") as temp:
            build(Path(temp),args.output.resolve(),args.godot,args.reuse_staging,args.world_preview)
