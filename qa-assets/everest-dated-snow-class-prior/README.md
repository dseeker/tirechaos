# Held development-only dated snow QA pack (not game/export data)

This immutable external QA pack is copied from the exact already qualified
terrain source review. It is not a new acquisition and contains no raw
satellite RGB, radiometric albedo, restricted Pléiades imagery or new geometry.
Keep outside the Godot project and do not package it in player releases.

**Contains modified Copernicus Sentinel data [2024].**
Selected S2A_T45RVL_20240401T045819_L2A (April 1, 2024), independent
S2B_T45RVL_20240317T045840_L2A (March 17, 2024) class crosscheck. Actual native
20m SCL class data sampled on registered 10m posts; retain only hard SCL11
snow/ice class, qualified source coverage and no conflicting March class.
Original source policy: https://dataspace.copernicus.eu/terms-and-conditions
and https://www.copernicus.eu/en/access-data/copernicus-services-catalogue

Relative geometric qualification uses modified 4m DEM source:
Étienne Berthier (2022), *Pléiades DEM of 23 March 2017 – Khumbu region,
Nepal*, https://doi.org/10.5281/zenodo.6979691, CC BY 4.0
(https://creativecommons.org/licenses/by/4.0/). Actual native 4m relative
geometry qualification, not absolute datum or current runtime geometry.
Exact original source SHA256
33d2a79bcf2e20bb7bf502ac6abaa4f818ecaf4c737992d008d7a4ee6c5bec30;
held derived relative qualification array SHA256
5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab.
Current terrain remains exact GLO-30 sampled at 30m. No claim of geographically
precise snow depth, subpixel fraction, universal date, source photograph
brightness, or displaced terrain. The mask is a derived class/coverage-only
RGBA source prior, not a color texture. Modifications and exact source array
hashes are recorded in original unmodified manifest and derivation script.

Transport source exact prior QA archive:
EVEREST-DATED-SNOW-SOURCE-AND-ACTUAL-PHYSICAL-PARITY.zip, SHA256
e7e0a1246d68f39b43bd9a37b36803a22c8de0c681e56fab18f13c1fb1b82233.
Exact derived PNG 67,947 bytes SHA256
8a3df0453da3e1558938ea280d5874299943f694208ed0b3c3bde4343308fc95.
Original source manifest SHA256
c930128a0c502065046e7be78b9579581a9979ee5132ea3438f8dc9e256ad344.
The original generation python file preserves exact scientific transformations
and source input hashes for provenance; the original large local source
arrays are not redistributed here or needed by QA renderer. This is a
development-only candidate requiring exact existing PNG bytes and source
provenance, not a player asset, public release, or photorealism claim.
