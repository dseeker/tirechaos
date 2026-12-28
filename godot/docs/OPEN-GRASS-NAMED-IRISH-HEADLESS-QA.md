# Actual named Irish mapped source contact — local headless review

This is a **headless-only** real gameplay/source-binding check, not a rendered review or photoreal claim. The named native `--irish-mapped-foothills` option selects the actual existing Copernicus GLO30 30 m **DSM** and mapped 2018 2 m land cover. It is not bare-earth lidar/ground surveying and does not imply individual surveyed grass plants. The named route is intentionally unavailable in the Web export. The source branch uses the previously corrected active solver-observation clock (`ea2083a90e21b526b355bc3cece55d8fbfeb6f56`), not the separate photographed leaf follow-up.

## Reproduction

Use Godot 4.8 Standard, an imported project, and fresh local test profile storage. The existing actual child bike is selected by the normal scene entry; the QA sets no progression stars or score, leaves actual source default compass heading intact and uses the ordinary maximum public launch power. The candidate additionally pauses the actual state for 65 global engine physics frames without moving the tire or advancing game/atlas time.

```bash
mkdir -p review/{baseline,candidate}
for arm in baseline candidate; do
  extra=()
  if [[ "$arm" == baseline ]]; then
    extra+=(--no-open-grass-ground-contact)
  else
    extra+=(--grass-clock-pause)
  fi
  godot --headless --path godot --script res://tests/open_grass_tread_qa.gd -- \
    --v04-world-preview --irish-mapped-foothills --grass-mapped-review \
    --stable-regional-ground-stream --grass-stage=0 --open-grass-tread \
    --open-grass-ground-contact "${extra[@]}" 2>&1 | tee "review/$arm/run.log"
done
python3 godot/tools/verify_open_grass_ab.py --review review --ground-contact
```

## Actual local result (28 Dec 2026)

- Baseline explicit negative 21/21, candidate 26/26, no failures; exact paired verifier succeeded. Actual native `irish_mapped_landcover.gdshader` selected and same actual atlas bound in candidate.
- Actual compass default world heading 117.734516°, slider displayed 207.7°; actual 0.36 kg child bike, mapped start class 1. Physical map bounds X −2642…238, Z −270…2610 m, `2.88 × 2.88 km`.
- Every one of 24 sampled actual physical records was identical through actual first real hit and 320 score at 18.59 m. All 161 early actual contact samples class 1. Later actual positive contact/stamps 1374, pixels 10133, actual page index 364×364, zero airborne writes and page denials. Actual sampled loaded width 5.397 cm, compression .384314 → .119376 after 12.4833s. The normalized compression is optical grass/material response, not terrain collision deformation.
- Raw entire actual RGBA source atlas identical SHA-256 `6c6230c7dbb2cff5d7a920a722756af4619304499acc7f48405fbf78e23be9d7` and entire source page index identical SHA-256 `1c91579b27cc21acd16ed4ccee94f65d578c98484c70ec92ed2a88cc27d5128a` in both arms. Paired report SHA-256 `e0cb2afb41fa37b9a5968cda6d5ed59e2f9f3a695060f7adfd5fa1cfdfd21a97`.
- Actual source loader checks compressed and de-compressed bytes. Independently verified raw source hashes: height `bcc0898bbfe5c1bc0b65e5fb70b89fceb54aa8b759ccd15387bd4db58664dffd`, classes `0ef4235e4f24a007803ef4c002854de7db480ce3ff0a496f35bd7991e3c23f90`, weights `3248a5a65175eedc710bb4613db26cf75a472c1c404974c499a2054515111d45`.

No hosted workflow was added. This evidence validates actual mapped source selection, material binding, grass habitat/contact and deterministic physical/state behavior. It does **not** substitute for actual rendered mapped source before/after, mapped source geographic art quality, or a hardware performance test.
