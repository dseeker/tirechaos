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
TOUCH_CORE = "3c4fc7aa2193b837d82b3c7935ec0987ffb85644"
TOUCH_PREF = "e218a1211b62502367349b20d7f31b55342420f4"
TOUCH_UPDATE = "360c66d9d7b9d2ff9a774dbef7dfc6c8d4887914"
OLD_PRESETS_PREFIX_SHA256 = "28d424eaad35afa7cf7e7c3a22ca25db74139506b61d74c358e9f0e00957f54c"
BASE_PROJECT_SHA256 = "ee3536e20431934c61ba4b422f9cf80914db169d077e174d70a3eafb2fa3f9e5"
# Exact reviewed runtime source pins, not proof this composition ran on device.
TOUCH_RUNTIME_PINS = {
    "scripts/advanced_trials.gd": "815698445cdb42670d304a658a7f8c12d02edb7c",
    "scripts/avalanche.gd": "3b39a4a879451c239c1adba3b2b79e6dd3f48b6d",
    "scripts/chaos_creator.gd": "81c1072c2db49f424b807925b23d4c90bd1773f7",
    "scripts/descent.gd": "a7ec10742a98cc2fc6f6f79fe92c41c4c810feb5",
    "scripts/everest/everest_nextgen_stage.gd": "bad244ffdf61c3162d410605c28836f02fc332ab",
    "scripts/experimental_features.gd": "fb02d9d78caa42b6c82040bd7e3dc4352a877d9e",
    "scripts/golf_timing_hud.gd": "f4a6404aee4b27ed59d93324a363b64ad5c6617c",
    "scripts/mode_hub.gd": "7f4e27291cdc014dd1fc979b7350236d5b868b5a",
    "scripts/mode_navigation.gd": "026b2681323dde84662b197d10329b8c9dfeed2c",
    "scripts/swiss/swiss_nextgen_stage.gd": "9bc5592de2d0347c8d3180da3765d2e0b1f85b94",
    "scripts/tire_lab.gd": "2fa2aeb9896f1785a9f63112aea569b92efcf28c",
    "scripts/tire_trials.gd": "10bb26f398ea4f00633dfb0026f789c89e45a572",
    "scripts/touch_first_controls.gd": "5e8e15d426f872de5f0ac6efec11618941946964",
    "scripts/touch_first_profile.gd": "76bb0ed47c401ba67867a70d2cbf024b0e0194b6",
    "scripts/native_touch_safe_area_policy.gd": "c14ab50fadeca57250fc88f2eaced27dc782c19b",
    "scripts/native_touch_safe_area_owner_review.gd": "cad6d9b67929bd3104b6bbc1ed3f95e0b1eed021",
    "scripts/player_settings.gd": "b4b14f8d558152cffeb309394cc18e30d4ddd5cd",
    "scripts/touch_preference_provenance.gd": "2b93da9cd560dda102c73b54be7cd06a0a1edb87",
    "scripts/free_explore_map.gd": "b33aa82845483e7ea07fb01c6ebebc73f0ee5806",
    "scripts/free_explore_panel.gd": "8183e4140caba583243cdd54e0db082c14f1e249",
    "scripts/career_garage.gd": "496f3247c37494d2e1186f5b3aa9289fb13c9722",
    "scripts/touch_copy_review.gd": "43d1065301333bd6d027571ac190528ffad7a22b",
    "scripts/everest/everest_launch_panel.gd": "4c37af3e80d0f48ef8f4245c4a1ba93f1404f408",
    "scripts/everest/everest_compact_touch_launch_panel.gd": "c5bb9125a03800f28a6717b907460fb273faa788",
    "scripts/swiss/swiss_career_touch_launch_panel.gd": "d4e0dda33b79f7c7266eb58a2785abdeac57ff84",
}
# Exact held previous/native paths; no full-quality Web or terrain policy
# receives the 360c Web-only modifications in this independent composition.
NATIVE_UNCHANGED_SCOPE_PINS = {
    "scripts/irish_meadow_art.gd": "8b80366b91fb7498c2c485e01a37b87d6afe2d86",
    "scripts/mountain_world.gd": "6db035cc462b42630703e2e515ae81fa8862624d",
    "scripts/regional_ground_ecology.gd": "919aeb671f048a27efdc67fd8961d519a9f98eea",
    "scripts/regional_upland_landscape.gd": "a1410e3d7bfef9d24e124808a7a30af5d149a9f2",
    "scripts/web_profile.gd": "b9910829aafa0ce8214987e39acb0bfda73ffe07",
    "scripts/web_status.gd": "960f0bf7c5d8d530f510d62d0e4738f9f5ab9928",
    "tools/build_web.py": "20cefcf549dee2ccb92eb12132e252af0d6aa4b0",
    "scripts/desktop_visual_quality.gd": "b036e35da4a8729d4eeb0e7f6dbe70337b4d50ae",
}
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
    "custom_features": '"tc_v04_world_preview,tc_touch_first"',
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
    for key in ("include_filter","exclude_filter","export_filter"):
        if get(preset_text,"preset.4",key)!=get(preset_text,"preset.3",key):
            raise ValueError(f"native asset policy drift: {key}")
    # iPad-only touch tag is independent from shared native resource policy.
    if get(preset_text,"preset.3","custom_features")!='"tc_v04_world_preview"':
        raise ValueError("desktop native feature policy drift")
    for number in range(4):
        features=json.loads(get(preset_text,f"preset.{number}","custom_features"))
        if "tc_touch_first" in {x.strip() for x in features.split(",")}:
            raise ValueError("touch feature leaked to an ordinary export preset")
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
    prefix=preset_text[:preset_text.index("[preset.4]")]
    if digest(prefix.encode())!=OLD_PRESETS_PREFIX_SHA256:
        raise ValueError("ordinary Web/desktop preset prefix changed")
    return prefix

def identity(team,bundle,build):
    if not re.fullmatch(r"[A-Z0-9]{10}",team or ""):
        raise ValueError("actual TC_IOS_TEAM_ID required (nonsecret Apple team identity)")
    if not re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+){2,}",bundle or "") or bundle.lower().startswith(("com.example.","org.example.","test.")):
        raise ValueError("actual owner-chosen TC_IOS_BUNDLE_ID required; no placeholder")
    if not re.fullmatch(r"[1-9][0-9]{0,3}(?:\.[0-9]{1,2}){0,2}",build or ""):
        raise ValueError("TC_IOS_BUILD_NUMBER required: Apple numeric build version, verify monotonicity before signed upload")

def verify_reviewed_runtime(project):
    for group,pins in (("reviewed touch runtime",TOUCH_RUNTIME_PINS),
                       ("unchanged native/Web scope",NATIVE_UNCHANGED_SCOPE_PINS)):
        for relative,expected in pins.items():
            raw=(project/relative).read_bytes()
            blob=hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\x00"+raw).hexdigest()
            if blob!=expected:
                raise ValueError(f"{group} source drift: {relative}")
    for relative in ("scripts/web_touch_cancel_bridge.gd", "scripts/ipad_web_portrait_viewport_review.gd",
                     "scripts/legacy_tablet_settings_layout.gd"):
        if (project/relative).exists():
            raise ValueError(f"unapproved Web-only helper in native composition: {relative}")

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
    if digest(raw_project)!=BASE_PROJECT_SHA256:
        raise ValueError("original unmodified public project settings changed")
    verify_reviewed_runtime(project)
    prefix=validate(project_text,presets)
    version=(project/"VERSION").read_text().strip()
    m=re.fullmatch(r"v([0-9]+\.[0-9]+\.[0-9]+)(?:[-.][A-Za-z0-9.]+)?",version)
    if not m:raise ValueError("invalid project VERSION")
    report={"source":args.source,"baseline_release_source":BASELINE,"version":m[1],
            "mode":"staged_unsigned_project" if args.apply else "static_read_only",
            "identity_configured":False,"actual_xcode_build":False,"signed_ipa":False,
            "touch_core_source":TOUCH_CORE,"touch_preference_source":TOUCH_PREF,
            "touch_settings_map_update_source":TOUCH_UPDATE,
            "unchanged_native_web_scope_git_blobs":NATIVE_UNCHANGED_SCOPE_PINS,
            "web_cancel_sidecar_excluded":True,
            "reviewed_touch_runtime_git_blobs":TOUCH_RUNTIME_PINS,
            "ipad_only_export_features":["tc_v04_world_preview","tc_touch_first"],
            "actual_touch_device_qualification":False,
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
