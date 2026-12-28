#!/usr/bin/env python3
"""Strict actual readback manifest gate; never invent or recolor frames."""
import argparse
import hashlib
import json
import re
import struct
from pathlib import Path


def close(a, b):
    return abs(float(a) - float(b)) < 1e-5


def static_settings(settings):
    # Only the ambient scalar and directional allocation may differ.
    s = json.loads(json.dumps(settings))
    s.pop("ambient")
    for light in s["lights"]:
        light.pop("lux")
    return s


def png_dimensions(path):
    with path.open("rb") as f:
        header = f.read(24)
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError(f"{path} not a real PNG container")
    return list(struct.unpack(">II", header[16:24]))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--gpu-report", type=Path, required=True)
    args = parser.parse_args()
    if not re.fullmatch(r"[a-f0-9]{40}", args.source_sha):
        raise SystemExit("Exact reviewed source SHA required")
    report = args.gpu_report.read_text()
    if not re.search(r"llvmpipe|lavapipe|PHYSICAL_DEVICE_TYPE_CPU", report, re.I):
        raise SystemExit("Software-native gate requires observed Mesa CPU Vulkan device identity; not a user GPU claim")
    expected = {
        "A": ("baseline", .82, [3500., 2200., 1400.]),
        "B": ("ambient-only", .54, [3500., 2200., 1400.]),
        "C": ("key-rim", .54, [4300., 2600., 200.]),
    }
    subjects = ("child_bike", "luxury_car", "ultra_mining_truck")
    expected_files = {
        f"{subject}{variant}{suffix}.png"
        for subject in subjects
        for variant in ("-stock", "-custom-fitting-01")
        for suffix in ("", "-background-diagnostic")
    }
    first = None
    manifests = {}
    for key, (arm, ambient, lux) in expected.items():
        leaf = args.root / key
        m = json.loads((leaf / "studio-bracket-native-manifest.json").read_text())
        assert m["source_sha"] == args.source_sha and m["arm"] == arm, key
        assert m["actual_renderer"] == "forward_plus" and m["actual_display"] != "headless", key
        assert m["physical_light_units"] is True and m["native_readback_only"] is True, key
        assert re.fullmatch(r"[a-f0-9]{64}", m["hdr_source_sha256"]), key
        settings = m["settings"]
        assert close(settings["ambient"], ambient), key
        assert [x["lux"] for x in settings["lights"]] == lux, key
        assert close(settings["aperture"], 8.) and close(settings["shutter"], 100.) and close(settings["iso"], 280.), key
        assert settings["contact_shadows"] and settings["lights"][0]["shadows"], key
        geometry = m["geometry"]
        assert len(geometry) == 6 and {(r["id"], r["design"], r["fitting_level"]) for r in geometry} == {(s, v, v) for s in subjects for v in (0, 1)}, key
        for row in geometry:
            assert all(close(x, y) for x, y in zip(row["camera_eye"], [0., 1.65, 7.25])), key
            assert row["fov"] == 46. and row["mesh_scale"] == [1., 1., 1.] and row["viewport"] == [960, 540], key
            assert abs(row["support_floor_contact_y"]) < 1e-5, key
            assert len(row["material_state"]["parameters"]) >= 30, key
            if row["fitting_level"]:
                assert row["fitting_instance_count"] > 0 and row["preview_pose_signatures"], "Required reviewed fitting-support composition absent"
        if first:
            assert geometry == first["geometry"], f"{key} geometry/camera/material changed"
            assert static_settings(settings) == static_settings(first["settings"]), f"{key} uncontrolled lighting change"
            assert m["hdr_source_sha256"] == first["hdr_source_sha256"], key
        else:
            first = m
        captures = m["captures"]
        assert len(captures) == 12 and {c["file"] for c in captures} == expected_files, key
        for c in captures:
            path = leaf / c["file"]
            assert c["status"] == 0 and c["size"] == [960, 540] and png_dimensions(path) == c["size"], path
            assert hashlib.sha256(path.read_bytes()).hexdigest() == c["sha256"], path
        manifests[key] = {"arm": arm, "captures": len(captures), "verified_geometry_material_camera": True}
    out = {"source_sha": args.source_sha, "actual_software_native_vulkan": True, "actual_user_gpu": False,
           "raw_images": 36, "arms": manifests, "review_required_before_card_changes": True}
    (args.root / "exact-native-bracket-validation.json").write_text(json.dumps(out, indent=2) + "\n")
    print(json.dumps(out))


if __name__ == "__main__":
    main()
