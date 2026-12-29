#!/usr/bin/env python3
"""Held iPadOS full-3D staging policy. --check is read-only and needs no Apple account.
--apply only writes an explicitly marked isolated Git archive; never a source checkout.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

PRESET = "iPadOS Full 3D (unsigned review)"
BASELINE = "440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
MARKER = ".tire-chaos-ios-stage"
# Native Forward+ is intentionally not the default mobile renderer.
PROJECT_OVERRIDES = {
    "display": {
        "window/handheld/orientation": "4",  # both landscape orientations
    },
    "rendering": {
        "renderer/rendering_method.mobile": '"forward_plus"',
        "rendering_device/driver.ios": '"metal"',
        "rendering_device/fallback_to_opengl3": "false",
        "textures/vram_compression/import_etc2_astc": "true",
    },
    "input_devices": {
        "pointing/emulate_mouse_from_touch.ios": "true",
    },
}
# These are source invariants, not a claim of actual device renderer/power.
PROJECT_INVARIANTS = {
    "application": {"config/name": '"Tire Chaos: Reforged"',
                    "run/main_scene": '"res://scenes/descent_next_gen.tscn"'},
    "physics": {"3d/physics_engine": '"Jolt Physics"',
                "common/physics_ticks_per_second": "120",
                "common/max_physics_steps_per_frame": "8",
                "3d/default_gravity": "9.82"},
    "rendering": {"renderer/rendering_method": '"forward_plus"',
                  "renderer/rendering_method.web": '"gl_compatibility"',
                  "lights_and_shadows/use_physical_light_units": "true",
                  "lights_and_shadows/use_physical_light_units.web": "false",
                  "anti_aliasing/quality/use_taa": "true",
                  "anti_aliasing/quality/msaa_3d": "1"},
}
PRESET_INVARIANTS = {
    "platform": '"iOS"', "runnable": "false",
    "custom_features": '"tc_v04_world_preview"',
    "export_filter": '"all_resources"', "encrypt_pck": "false",
    "encrypt_directory": "false", "script_export_mode": "2",
}
OPTION_INVARIANTS = {
    "architectures/arm64": "true",
    "application/export_project_only": "true",
    "application/targeted_device_family": "1",
    "application/min_ios_version": '"16.0"',
    "application/code_sign_identity_release": '"-"',
    "application/delete_old_export_files_unconditionally": "false",
    "entitlements/increased_memory_limit": "false",
    "entitlements/game_center": "false",
    "modules/camera": "false",
}

def section(text, name):
    marker = re.compile(r'^\['+re.escape(name)+r'\][ \t]*$', re.M)
    starts = list(marker.finditer(text))
    if len(starts) != 1:
        raise ValueError(f"missing/ambiguous section {name}")
    start = starts[0].end()
    nxt = re.search(r'^\[[^\]\n]+\][ \t]*$', text[start:],re.M)
    end = start+nxt.start() if nxt else len(text)
    return start,end

def get(text, section_name, key):
    a,b=section(text,section_name)
    found=re.findall(r'^'+re.escape(key)+r'=(.*)$',text[a:b],re.M)
    if len(found)!=1:
        raise ValueError(f"missing/ambiguous {section_name}.{key}")
    return found[0]

def update(text, section_name, key, value, *, must_exist=False):
    a,b=section(text,section_name)
    old=text[a:b]
    new,n=re.subn(r'^'+re.escape(key)+r'=.*$',lambda _:key+"="+value,old,flags=re.M)
    if n>1 or (must_exist and n!=1):
        raise ValueError(f"missing/ambiguous {section_name}.{key}")
    if n==0:
        new=old.rstrip("\n")+"\n"+key+"="+value+"\n\n"
    return text[:a]+new+text[b:]

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def validate(project_text, preset_text):
    for group, values in PROJECT_INVARIANTS.items():
        for key,value in values.items():
            if get(project_text,group,key)!=value:
                raise ValueError(f"source invariant changed: {group}.{key}")
    if get(preset_text,"preset.4","name")!='"'+PRESET+'"':
        raise ValueError("unexpected iPad preset")
    for key,value in PRESET_INVARIANTS.items():
        if get(preset_text,"preset.4",key)!=value:
            raise ValueError(f"review preset drift: {key}")
    for key,value in OPTION_INVARIANTS.items():
        if get(preset_text,"preset.4.options",key)!=value:
            raise ValueError(f"review option drift: {key}")
    for key in ("include_filter","exclude_filter","export_filter","custom_features"):
        if get(preset_text,"preset.4",key)!=get(preset_text,"preset.3",key):
            raise ValueError(f"native asset policy drift: {key}")
    for key in ("application/app_store_team_id","application/bundle_identifier",
                "application/version","application/provisioning_profile_uuid_debug",
                "application/provisioning_profile_uuid_release",
                "application/provisioning_profile_specifier_debug",
                "application/provisioning_profile_specifier_release"):
        if get(preset_text,"preset.4.options",key)!='""':
            raise ValueError(f"committed iPad identity/build must remain blank: {key}")
    if set(re.findall(r'^\[preset\.(\d+)\]$',preset_text,re.M))!={"0","1","2","3","4"}:
        raise ValueError("unexpected preset inventory")
    # Keep all ordinary Web/Windows/Linux/macOS sections byte-for-byte unchanged.
    return preset_text[:preset_text.index("[preset.4]")]

def identity(team,bundle,build):
    if not re.fullmatch(r"[A-Z0-9]{10}",team or ""):
        raise ValueError("actual TC_IOS_TEAM_ID required (nonsecret Apple team identity)")
    if not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+){2,}",bundle or "") or bundle.lower().startswith(("com.example.","org.example.","test.")):
        raise ValueError("actual owner-chosen TC_IOS_BUNDLE_ID required; no placeholder")
    if not re.fullmatch(r"[1-9][0-9]{0,3}(?:\.[0-9]{1,2}){0,2}",build or ""):
        raise ValueError("TC_IOS_BUILD_NUMBER required: Apple numeric build version, verify monotonicity before signed upload")

def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--project",type=Path,required=True)
    p.add_argument("--source",required=True)
    p.add_argument("--team",default="")
    p.add_argument("--bundle",default="")
    p.add_argument("--build",default="")
    p.add_argument("--apply",action="store_true",help="apply only in marked Git-archive staging directory")
    args=p.parse_args(argv)
    if not re.fullmatch(r"[0-9a-f]{40}",args.source):
        raise ValueError("source must be immutable full Git commit SHA")
    project=args.project.resolve()
    raw_project=(project/"project.godot").read_bytes()
    raw_presets=(project/"export_presets.cfg").read_bytes()
    project_text=raw_project.decode("utf-8")
    presets=raw_presets.decode("utf-8")
    prefix=validate(project_text,presets)
    version=(project/"VERSION").read_text().strip()
    m=re.fullmatch(r"v([0-9]+\.[0-9]+\.[0-9]+)(?:[-.][A-Za-z0-9.]+)?",version)
    if not m:raise ValueError("invalid project VERSION")
    report={"source":args.source,"baseline_release_source":BASELINE,"version":m[1],
            "mode":"staged_unsigned_project" if args.apply else "static_read_only",
            "identity_configured":False,"actual_xcode_build":False,"signed_ipa":False,
            "source_project_sha256":digest(raw_project),"source_presets_sha256":digest(raw_presets),
            "unchanged_old_presets_prefix_sha256":digest(prefix.encode()),
            "native_filter_parity":True,"planned_project_overrides":PROJECT_OVERRIDES,
            "source_invariants":PROJECT_INVARIANTS,"review_option_invariants":OPTION_INVARIANTS}
    if not args.apply:
        print(json.dumps(report,indent=2,sort_keys=True));return
    if not (project/MARKER).is_file() or (project/MARKER).read_text().strip()!=args.source:
        raise ValueError("refusing to alter unmarked or wrong-source project")
    if any((parent/".git").exists() for parent in (project,*project.parents)):
        raise ValueError("refusing to alter a Git working tree; use an isolated archive outside it")
    identity(args.team,args.bundle,args.build)
    for group,values in PROJECT_OVERRIDES.items():
        for key,value in values.items():
            project_text=update(project_text,group,key,value)
    for key,value in {"application/app_store_team_id":args.team,
                      "application/bundle_identifier":args.bundle,
                      "application/short_version":m[1],
                      "application/version":args.build}.items():
        presets=update(presets,"preset.4.options",key,json.dumps(value),must_exist=True)
    if not presets.startswith(prefix):
        raise ValueError("ordinary presets altered")
    for group,values in PROJECT_INVARIANTS.items():
        for key,value in values.items():
            if get(project_text,group,key)!=value:raise ValueError(f"staging changed {key}")
    (project/"project.godot").write_bytes(project_text.encode())
    (project/"export_presets.cfg").write_bytes(presets.encode())
    # Team ID is a nonsecret owner configuration, not certificate/profile.
    report.update({"identity_configured":True,"build_number":args.build,
                   "staged_project_sha256":digest(project_text.encode()),
                   "staged_presets_sha256":digest(presets.encode())})
    print(json.dumps(report,indent=2,sort_keys=True))

if __name__=="__main__":
    try:main()
    except (ValueError,OSError) as exc:raise SystemExit(str(exc))
