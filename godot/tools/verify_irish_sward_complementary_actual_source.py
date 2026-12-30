#!/usr/bin/env python3
"""Independent source-route comparison; no native pixels or art claim."""
import argparse
import json
from pathlib import Path

ARMS = ("lush", "complementary", "complementary-negative")
ORIGINAL = "res://shaders/regional_ground_ecology.gdshader"
COMPLEMENT = "res://shaders/regional_ground_ecology_complementary.gdshader"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    parser.add_argument("source")
    parser.add_argument("--require-native-resource-readback", action="store_true")
    args = parser.parse_args()
    errors = []

    def check(ok, label):
        if not ok:
            errors.append(label)

    reports = {}
    for arm in ARMS:
        path = args.raw / arm / "route.json"
        if not path.is_file():
            errors.append(f"{arm} missing raw report")
            continue
        r = json.loads(path.read_text())
        reports[arm] = r
        check(r["revision"] == args.source and r["arm"] == arm, f"{arm} exact source and arm")
        check(r["checks"] > 0 and r["failures"] == 0, f"{arm} all actual source checks")
        check(r["render_loop_disabled"] and not r["native_raster_claim"], f"{arm} no raster claim")
        check(r["stable_stream"] and r["common_changed"] == 0, f"{arm} stable actual roots")
        check(len(r["rows"]) == 120 and [p["tick"] for p in r["rows"]] == list(range(1,121)), f"{arm} exact 120 physics rows")
        check([q["tick"] for q in r["samples"]] == [40,80,120], f"{arm} sample times")
        if args.require_native_resource_readback:
            check(r["display"] != "headless" and r["renderer"] == "forward_plus" and r["driver"] == "vulkan", f"{arm} native actual renderer resource context")
        for q in r["samples"]:
            tag = f"{arm}/{q['tick']}"
            m, legacy, mask, s = q["mats"], q["legacy"], q["mask"], q["sward"]
            check(m["valid"] and legacy["valid"] and legacy["root_errors"] == 0, f"{tag} actual legacy geometry and shader identity")
            check(legacy["records"] == legacy["actual_instances"] > 0, f"{tag} actual record/instance parity")
            check(s["contact"]["contacts"] > 0 and s["contact"]["airborne_writes"] == 0 or q["tick"] == 40, f"{tag} actual ground pressure source")
            check(s["refused"] == 0 and len(s["root_hashes"]) == s["resident_cells"], f"{tag} root identity/residency")
            if arm == "complementary":
                check(mask["valid"] and mask["actual_roots"] == s["roots"] and mask["cell_mismatch"] == mask["root_errors"] == 0 and mask["pixel_exact"], f"{tag} independently reconstructed actual root counts and source-qualified mask")
                check(mask["dense_bins"] > 0 and mask["source_qualified_bins"] >= mask["dense_bins"] and len(mask["image_sha256"]) == 64, f"{tag} positive bounded mask evidence")
                check(mask["uploads"] > 0 and m["variant_count"] > 0, f"{tag} true material upload")
                if args.require_native_resource_readback:
                    check(mask["native_texture_readback"] and not mask["headless"], f"{tag} exact actual native texture resource bytes")
                check(m["untouched"] > 0 and legacy["far_untouched"] > 0, f"{tag} distant and other source retained")
                for w in legacy["witnesses"]:
                    check(w["actual_count"] >= 8 and w["old_coverage"] > .75 and w["attenuation"] > .5 and w["distance"] < 12.5, f"{tag} actual qualifying old-root witness")
            else:
                check(not mask and m["variant_count"] == 0, f"{tag} no optional masks or shader allocation")
            for row in m["rows"]:
                expected = COMPLEMENT if arm == "complementary" and row["kind"] in ("grass", "turf") else ORIGINAL
                check(row["shader"] == expected, f"{tag} source material scope {row['role']}/{row['lod']}/{row['surface']}")
    if len(reports) == 3:
        baseline = reports["lush"]
        positive = reports["complementary"]
        negative = reports["complementary-negative"]
        check(positive["meaningful_overlap"] >= 3 and positive["meaningful_far"] > 0 and positive["meaningful_zero"] > 0, "actual overlap and positive far/zero preservation")
        for arm, r in (("complementary",positive),("complementary-negative",negative)):
            check(r["rows"] == baseline["rows"], f"{arm} exact full original solver/manifold/score rows")
            for before, after in zip(baseline["samples"], r["samples"], strict=True):
                tag = f"{arm}/{after['tick']}"
                check(before["appearance"] == after["appearance"], f"{tag} exact original source art and mesh")
                check(before["sward"] == after["sward"], f"{tag} exact original pressure, root hashes, residency, and source")
                for key in ("original_record_hash","actual_transform_hash","records","actual_instances","root_errors","other_botanical"):
                    check(before["legacy"][key] == after["legacy"][key], f"{tag} exact legacy {key}")
                strip = lambda data: [{k:v for k,v in row.items() if k != "shader"} for row in data["rows"]]
                check(strip(before["mats"]) == strip(after["mats"]), f"{tag} unchanged original material source identities/uniforms")
        check([q["mats"] for q in negative["samples"]] == [q["mats"] for q in baseline["samples"]], "explicit negative complete original material identity")
    else:
        errors.append("all three actual source arms required")
    result = {
        "source": args.source, "actual_source_pass": not errors,
        "arms": {a:{"rows":len(r["rows"]),"checks":r["checks"],"failures":r["failures"],
                   "overlap":r["meaningful_overlap"],"far":r["meaningful_far"],"zero":r["meaningful_zero"],
                   "samples":[{"tick":q["tick"],"legacy_instances":q["legacy"]["actual_instances"],"mask":q["mask"],
                               "overlap":q["legacy"]["near_overlap"],"witnesses":q["legacy"]["witnesses"]} for q in r["samples"]]}
                 for a,r in reports.items()},
        "failures":errors, "native_raster_claim":False, "editorial_accepted":False}
    (args.raw/"independent-source-review.json").write_text(json.dumps(result, indent=2)+"\n")
    print(json.dumps(result))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
