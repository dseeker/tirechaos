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

# These are shader data, not ordinary color photographs. The sidewall atlas
# uses independent RGB masks in thirty exact 64px rows; the Everest map
# encodes three measured visibility/relief channels. Lossy compression and
# resampling change the represented data, so keep these tiny assets exact.
EXACT_DATA_TEXTURES = (
    "assets/career_tires/livery/sidewall_livery_masks.png",
    "assets/career_tires/career_tread.png",
    "assets/career_tires/career_sidewall.png",
    "assets/career_tires/source_art/rubber_photo_residual.png",
    "assets/career_tires/source_art/rubber_class_photo_residual.png",
    "assets/elevation/everest/everest_survey_relief.png",
)
EXACT_SOURCE_WETBED = (
    "assets/terrain/highland_survey/wet_mud_albedo.jpg",
    "assets/terrain/highland_survey/wet_mud_normal.jpg",
    "assets/terrain/highland_survey/wet_mud_orm.jpg",
)
EXACT_AFTERNOON_HDR = "assets/skies/rustig_koppie_puresky.hdr"
EXACT_ALPHA_SPRITES = (
    "assets/surface_fx/contact_atlas.png",
    "assets/impact_fx/contact_chips.png",
)
EXACT_DATA_PARAMS = {
    "compress/mode": "0",
    "mipmaps/generate": "false",
    "process/size_limit": "0",
    "process/fix_alpha_border": "false",
    "process/premult_alpha": "false",
    "process/normal_map_invert_y": "false",
    "process/hdr_as_srgb": "false",
    "process/channel_remap/red": "0",
    "process/channel_remap/green": "1",
    "process/channel_remap/blue": "2",
    "process/channel_remap/alpha": "3",
    "detect_3d/compress_to": "0",
}

def run(command):
    print("+", *map(str, command), flush=True)
    subprocess.run([str(x) for x in command], check=True)

def adjust_import(path: Path, exact_data: bool = False, exact_alpha: bool = False):
    # Source files, .import files and resource UIDs in the desktop project
    # are not changed. The staged import still uses the original photogrammetry.
    s = path.read_text()
    if 'importer="texture"' not in s:
        if exact_data or exact_alpha:
            raise RuntimeError(f"Exact shader data does not have a texture importer: {path}")
        return
    if exact_data or exact_alpha:
        params = dict(EXACT_DATA_PARAMS)
        # True source sprite alpha silhouette and mip chain are important for
        # fine contact particles. Keep lossless source-size RGBA and mips;
        # unlike data maps, allow RGB edge padding, never change the alpha.
        if exact_alpha: params.update({"mipmaps/generate":"true","process/fix_alpha_border":"true"})
        for key, value in params.items():
            s, count = re.subn(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", s)
            if count != 1:
                raise RuntimeError(f"Missing or ambiguous exact data parameter {key}: {path}")
        path.write_text(s)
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
    # OpenGrass is pure GDScript/shader MIT source and required even when
    # its experimental runtime flag is OFF: the adapter's source preload
    # must resolve. Never stage native GDExtensions or other addons.
    open_grass_source = ROOT / "addons" / "open_grass"
    for name in ("open_grass_3d.gd", "open_grass_horizon.gd", "open_grass_presets.gd",
                 "open_grass_trails.gd", "grass.gdshader", "LICENSE"):
        if not (open_grass_source / name).is_file():
            raise RuntimeError(f"Missing pinned OpenGrass MIT source: {name}")
    addon_root = stage / "addons"
    if addon_root.is_symlink() or (addon_root.exists() and not addon_root.is_dir()):
        raise RuntimeError("Unexpected addon staging path; refuse ambiguous Web stage")
    if addon_root.exists():
        unexpected = [p.name for p in addon_root.iterdir() if p.name != "open_grass"]
        if unexpected:
            raise RuntimeError(f"Unexpected native or unapproved addons in Web staging: {unexpected}")
    addon_target = addon_root / "open_grass"
    if addon_target.exists() or addon_target.is_symlink():
        if not (reuse and marker.is_file()) or addon_target.is_symlink() or not addon_target.is_dir():
            raise RuntimeError("Refuse to replace an unmarked OpenGrass staging directory")
        # Replace this generated vendor subtree on explicit marked reuse so
        # retired source files cannot persist into future browser exports.
        shutil.rmtree(addon_target)
    shutil.copytree(open_grass_source, addon_target)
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
    # The WebAssembly template strips RenderingDevice and its RD native
    # types entirely. Even an uninstantiated native compositor script
    # would emit browser parser errors if exported as a global class.
    # Preserve the typed gameplay-facing class contract but explicitly
    # replace only its unsupported renderer implementation in the isolated
    # Web staging tree. Native source and all ordinary grade/optics stay.
    film_native = stage / "scripts/film_velocity_blur.gd"
    if film_native.is_file():
        source = film_native.read_text()
        if "class_name FilmVelocityBlur" not in source or "get_velocity_layer" not in source:
            raise RuntimeError("Unexpected native film velocity class; refuse ambiguous Web staging")
        film_native.write_text("""class_name FilmVelocityBlur
extends CompositorEffect
# Explicit Compatibility/Web stub: no RenderingDevice, no temporal blur.
func configure(_value:float,_cap:float)->void:
	pass
func snapshot()->Dictionary:
	return {"actual_velocity_dispatches":0,"span":0.0,"failure":"native velocity blur unsupported by Web Compatibility"}
""")
    configure_texture_imports(stage)

def configure_texture_imports(stage: Path):
    # A checked-in .import sidecar is mandatory for each data texture; if a
    # newly added one is omitted, fail before export instead of silently
    # letting Godot auto-select GPU compression.
    exact_sidecars = {stage / (name + ".import") for name in EXACT_DATA_TEXTURES}
    alpha_sidecars = {stage / (name + ".import") for name in EXACT_ALPHA_SPRITES}
    for path in exact_sidecars | alpha_sidecars:
        if not path.is_file() or not path.with_suffix("").is_file():
            raise RuntimeError(f"Missing exact shader data / import policy: {path}")
    wetbed_sidecars = {stage / (name + ".import") for name in EXACT_SOURCE_WETBED}
    for path in wetbed_sidecars:
        if not path.is_file() or not path.with_suffix("").is_file():
            raise RuntimeError(f"Missing exact CC0 wetbed PBR source / import policy: {path}")
    afternoon = stage / (EXACT_AFTERNOON_HDR + ".import")
    if not afternoon.is_file() or not afternoon.with_suffix("").is_file():
        raise RuntimeError(f"Missing exact CC0 afternoon HDR source: {afternoon}")
    for path in (stage/"assets").rglob("*.import"):
        if path in wetbed_sidecars:
            # Only these existing source PBRs are newly made Web-visible.
            # Preserve authored 2K pixel data, mip chain and normal/ORM
            # semantics; prevent automatic GPU re-encoding.
            s = path.read_text()
            expected = {"compress/mode": "0", "mipmaps/generate": "true",
                        "process/size_limit": "0", "process/normal_map_invert_y": "false",
                        "compress/normal_map": "1" if "_normal." in path.name else "0"}
            for key, value in expected.items():
                if len(re.findall(rf"(?m)^{re.escape(key)}={re.escape(value)}$", s)) != 1:
                    raise RuntimeError(f"Invalid exact wetbed source policy {key}: {path}")
            s, count = re.subn(r"(?m)^detect_3d/compress_to=.*$", "detect_3d/compress_to=0", s)
            if count != 1:
                raise RuntimeError(f"Missing or ambiguous wetbed detect policy: {path}")
            path.write_text(s)
        elif path == afternoon:
            # Keep the optional clear sky original 2048×1024 linear RGBE
            # source; no resize, gamma reinterpretation or lossy compression.
            s = path.read_text()
            expected = {"compress/mode": "0", "mipmaps/generate": "false",
                        "process/size_limit": "0", "process/hdr_as_srgb": "false",
                        "process/hdr_clamp_exposure": "false"}
            for key, value in expected.items():
                if len(re.findall(rf"(?m)^{re.escape(key)}={re.escape(value)}$", s)) != 1:
                    raise RuntimeError(f"Invalid exact afternoon source import {key}: {path}")
            s, count = re.subn(r"(?m)^detect_3d/compress_to=.*$", "detect_3d/compress_to=0", s)
            if count != 1:
                raise RuntimeError(f"Missing or ambiguous afternoon detect policy: {path}")
            path.write_text(s)
        else:
            adjust_import(path, exact_data=path in exact_sidecars, exact_alpha=path in alpha_sidecars)

def build(stage: Path, output: Path, godot: str, reuse: bool, world_preview: bool = False):
    if stage == ROOT.resolve() or ROOT.resolve() in stage.parents:
        raise RuntimeError("Stage must be outside the original Godot source")
    configure_stage(stage, reuse, world_preview)
    if output.exists() and any(output.iterdir()) and not reuse:
        raise RuntimeError(f"Choose an empty export directory: {output}")
    output.mkdir(parents=True, exist_ok=True)
    run([godot, "--headless", "--path", stage, "--editor", "--import", "--quit"])
    # Check the imported Texture2D bytes against the actual staged PNG
    # bytes; checking only sidecar settings would miss importer regressions.
    run([godot, "--headless", "--path", stage, "--script",
         ROOT / "tests/web_exact_data_texture_qa.gd", "--",
         *("--exact-data-texture=res://" + name for name in EXACT_DATA_TEXTURES)])
    run([godot, "--headless", "--path", stage, "--script", ROOT / "tests/web_contact_alpha_qa.gd"])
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
    for source, name in [(ROOT / "LICENSE","LICENSE"),(ROOT / "assets/ASSET-SOURCES.md","ASSET-SOURCES.md"),(ROOT / "assets/fonts/OFL.txt","FONT-OFL.txt"),(ROOT / "assets/fonts/OFL-UI-SYMBOLS.txt","FONT-UI-SYMBOLS-OFL.txt"),(ROOT / "assets/voxel/VOXEL-TOOLS-LICENSE.md","VOXEL-TOOLS-LICENSE.md"),(ROOT / "addons/open_grass/LICENSE","OPEN-GRASS-LICENSE.txt")]:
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
