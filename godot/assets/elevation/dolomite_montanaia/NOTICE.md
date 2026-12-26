# Val Montanaia source attribution and limits

Elevation: Regione Autonoma Friuli Venezia Giulia – Protezione Civile della Regione,
DTM_01_PCRFVG first regional Civil Protection airborne laser survey (2006–2010);
downloaded native four 1 m ASCII grids named 2007_09, RDN2008 / UTM 33N EPSG:6708.
Original archive and each source grid checksums, native transforms, final common
grid and decoded checksums are recorded in manifest.json. The runtime 1 m common
grid is a bilinear registration of the native differently shifted 1 m grids,
not extra survey resolution. Datum is inherited from the source; no survey
elevation is authored, flattened, vertically stretched or offset relative to
the world origin except the ordinary common vertical datum translation.
Source: https://irdat.regione.fvg.it/cartogdownload/DTM_PCR/1M/6708/DTM01_PCR_047021_RDN2008_TM33.zip
Metadata: https://geodati.gov.it/geoportale/visualizzazione-metadati/scheda-metadati?metadataid=r_friuve%3Am10609-cc-i10659

Optical data: Regione Autonoma Friuli Venezia Giulia / IRDAT – True ortofoto
RAFVG 2017–2020 and Ortofoto 2012. Actual official WMS registered output
1 m/pixel, plus 20 cm/pixel request for one 400 × 400 m patch. WMS output pixel
size is not a verified native source GSD. Modern image coverage gaps were
filled only where the actual older image had usable source pixels. All source
URLs, hashes, transforms, coverage and derivatives recorded in
montanaia-art-manifest.json. These are modified source-only imagery derivatives
(registered, normalized chroma and bounded optical contrast), not measured
surface normals, depth or a photographic vertical rock facade.
Metadata: https://irdat.regione.fvg.it/consultatore-dati-ambientali-territoriali/detail/irdat/dataset/11641
Official services: https://www.regione.fvg.it/rafvg/cms/RAFVG/ambiente-territorio/conoscere-ambiente-territorio/FOGLIA5/

The Region's published open-data reuse policy (DGR 2626/2014, Art. 7) specifies
Italian Open Data License v2.0 as its default; older elevation metadata indicates
public data without special restrictions, and modern ortho metadata indicates
free access/no data restrictions. Preserve attribution to the Region and
identify these modifications.
Official regional policy: https://www.regione.fvg.it/rafvg/cms/RAFVG/ambiente-territorio/conoscere-ambiente-territorio/FOGLIA4/

Materials: reuse the exact original project Poly Haven CC0 PBR scan sets
Marble Cliff 03, Rock Ground 02 and Leafy Grass, and its original CC0 alpine
fir model derivatives, as tracked in the parent project's ASSET-SOURCES.md.
No new third-party model is packaged.

Geographic geological/photo reference (not a redistributed image):
https://www.parcodolomitifriulane.it/geositi/campanile-di-val-montanaia/
https://www.turismofvg.it/en/active/campanile-di-val-montanaia-and-bivacco-perugini
A separate real georeferenced 3D Campanile study is available under CC BY 4.0:
https://doi.org/10.6092/unibo/amsacta/7377
It is not bundled or fitted into this pilot. Heightfields do not reproduce
overhangs, narrow vertical walls or unsurveyed fine cliff fractures.
