# Combined class visual source review, all fifteen classes (source only)

The combined base includes the earlier four individual art-card classes (motorcycle, mini car, performance car, heavy truck). Eight classes use the existing independent pair source branches, and three giant classes use the existing separately attributed giant art and exact fitting-radius correction. One class uses one authored tread texture and at most one class-specific observed photo texture; no class assets or source functions are resampled or replaced. The shared material has fifteen sampler declarations. The giant atlas retains its exact 768-row mapping; each pair retains its exact 512-row mapping and original shader gains.

Independent default-off flags, explicit negative always wins:
- `--tire-bike-source-v1` / `--no-tire-bike-source-v1`
- `--tire-industrial-source-v1` / `--no-tire-industrial-source-v1`
- `--tire-loader-suv-source-v1` / `--no-tire-loader-suv-source-v1`
- `--tire-farm-source-v1` / `--no-tire-farm-source-v1`
- `--tire-class-source-v3` / `--no-tire-class-source-v3`

The shared earlier four-class review base is not yet a complete rollback to released art: the measured motorcycle tread atlas and new stock/livery cards were replaced in that review base. Road and heavy-truck photo negatives exist, but true per-class legacy atlas/card switching needs the separate reversible source gate. This is intentionally a source-only equivalence composition, NOT a public release or a change to public defaults.

All geometry is visual only, original nominal specs/collider/mass/inertia/scoring/career and physical fitting modifiers stay untouched. The exact previously reviewed giant visual fitting query clamp bounds interpolated position by existing nominal radii to avoid a nanometer float roundoff; no solver change. The independent stock source and licensing notices remain the authoritative attribution. Real native/Web rendered gameplay and full original fitting/livery/stock/negative contracts are still needed on this combined source; not a claim of photoreal individual PBR scans or released quality.

Local source probe: `tests/pair_source_probe.gd` supports the new `giant` historical prefix as well as previous four. Run all 13 named combinations (baseline, five independent, all, five individual negatives with all positives, all-negative), and five historical independent source branch probes. Save each as the -probe.log suffix. The giant flag names above differ from others; use those exact flags. Also run `tests/all_source_fitting_positions_probe.gd` on baseline/all/all-negative, preserving their original actual 30-batch/4180-instance output and saving -all_source_fitting_positions_probe.log. Run `python godot/tools/validate_tire_all_sources.py <log-directory>` to verify exact prior-source equivalence and negative restoration. This direct fitting probe does not replace full original fitting/gameplay suite.

