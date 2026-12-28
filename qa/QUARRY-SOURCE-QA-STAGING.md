# Held quarry source QA data — not a shipping asset

This isolated ref contains only the approved four-file derived source ZIP at qa/quarry-runtime-qa-staging.zip, exact 5,777,608 bytes, SHA256 72d0a6e95bac62425e812b8f59ff3514a4305039e0acaa2b7a0461d6ca61a2f0, verified individual file SHA:
* quarry-measured-lod-vertices.f32 02bc50098cf0288f6bcd47351ae05ed93d6de759df7f852ebd833ee364cc37c5
* quarry-measured-lod-indices.u32 eeb8c50e501c71e2f559f1dfd35f7840cb2128101e91e53d0a39f534b8ad8214
* quarry-measured-lod-domain.u8 754bf6c9cd660c3d944cb1fd456cb94df7adac0a105deb82f65c607d678da1f0
* quarry-compact-yard-plan.json b11921a987c87f666b3c12c30eb6bbd934d4fbb73a65f3759e689b46ea70291e

Derived authorized official swisstopo data: [open data terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices), [2022 swissALTI3D 2m DTM](https://www.swisstopo.admin.ch/en/height-model-swissalti3d), [SwissALTIRegio 10m](https://www.swisstopo.admin.ch/en/height-model-swissaltiregio). Attribution Federal Office of Topography swisstopo. Full product credits: Bundesamt für Landestopografie swisstopo; Tarquini S., I. Isola, M. Favalli, A. Battistini, G. Dotta (2023). TINITALY, a digital elevation model of Italy with a 10 meters cell size (Version 1.1). Istituto Nazionale di Geofisica e Vulcanologia (INGV). https://doi.org/10.13127/tinitaly/1.1; DGM Österreich, geoland.at; DGM1, Bayerische Vermessungsverwaltung – www.geodaten.bayern.de; DGM1, Baden-Württemberg: LGL, www.lgl-bw.de, dl-de/by-2-0; RGEAlti, Institut National de l’information géographique et forestière, données originales téléchargées sur https://geoservices.ign.fr/rgealti#telechargement5m, mise à jour du juillet 2023.

Derived exterior geometry, original old physical playable source preserved, authored near transition explicit mask, six fictional compact modules are not actual survey building positions. Actual source geometry / physical parity documented in godot/docs/INDUSTRIAL-GUBER-MEASURED-LOD-REVIEW.md. No raw third-party data beyond approved source-derived files in ZIP, no private paths, credentials, signing tokens or personal data.

qa/quarry-hosted-matched-qa.yml is a **non-executable workflow draft** for later review. It is not in .github/workflows, no automatic or manual dispatch has been triggered by staging. Only separate approved activation on isolated QA ref, never merge it over production browser workflow. No public game asset, release or source/default change.
