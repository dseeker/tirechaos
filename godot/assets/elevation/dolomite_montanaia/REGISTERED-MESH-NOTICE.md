# Optional Montanaia original source-mesh review

This native-only, explicitly opt-in review replaces **only** the measured 152 × 216 m inner source rectangle; the adjoining 24 m cross-survey collar is authored geometric joining, not surveyed photography. Outside, the existing independent regional measured terrain remains. This is not a survey of the entire Dolomites. It is not a shipping feature or an accepted gameplay/visual result until separately verified.

## Original credited source

Tavasci, L.; Lambertini, A.; Donati, D.; Girelli, V.A. (2023), University of Bologna. *CVM_mesh_textured_20220718*, [source DOI](https://doi.org/10.6092/unibo/amsacta/7377), [original file](https://amsacta.unibo.it/id/eprint/7377/1/CVM_mesh_textured_20220718.zip), licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Research paper](https://doi.org/10.3390/rs15194854). Original archive SHA-256 171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638; original unchanged 8192² texture SHA-256 67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0.

Changes: horizontal registration, empirical cross-survey vertical offset (not a declared official common vertical datum), geographic clipping, boundary-preserving near/far QEM simplification, exact UV-preserving glTF packing, collision query and authored transition collar. The original photograph is retained unchanged. The original public source and derivative credits remain CC BY4.0; underlying independent DTM attribution remains in the existing pilot documentation.

## Reproducible staging

The separately preserved verified source package has SHA-256 `0150d1dfa931a46711bc48b752bf3b60c6e7ec5067cb4256909cbb7c7876331b`. Verify/install it locally using `python godot/tools/install_montanaia_registered_mesh.py <verified-package.tar.gz>`. The installer verifies the complete package, exact runtime manifest, every glTF and buffer, unchanged original photo, compressed and decompressed collar and query bytes before writing. It does not retrieve any files externally. Stage the previously verified regional terrain and horizon as documented for the original Montanaia pilot. Native launch requires both `--dolomite-montanaia-pilot` and `--dolomite-montanaia-original-mesh`.

Independent source proof: near420,000 and far115,000 actual triangles; all 7,610 original cut open edges retained. 61,572 authored collar triangles join exact outer DTM perimeter. Exact coordinates, UVs and normals independently checked in packed file. Near original surface held-out geometric distance median 6.5mm/P90 17.0mm; far median21.4mm/P90 57.6mm. Actual source simplification retains 46 near and117 far coincident triangle pairs (mostly QEM-introduced). These are not claimed as original detail and are currently subject to separate actual native collision tests. The source manifest records all numeric audits, original data identity, exact derived hashes and authored collar coverage.
