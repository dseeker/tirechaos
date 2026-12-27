"""Lossless normal and compact photographic proxy from fully source-supported local crops.
These are material exemplars, not georeferenced imagery of any other cliff.
"""
import pathlib,hashlib,json,numpy as np
from PIL import Image,ImageDraw,ImageFont
p=pathlib.Path(__file__).parent;m=json.loads((p/'SOURCE-EXEMPLARS.json').read_text());source={r['name']:r for r in m}
L=np.array([.2126,.7152,.0722]);lut=np.where(np.arange(256)/255<=.04045,np.arange(256)/255/12.92,((np.arange(256)/255+.055)/1.055)**2.4)
rows=[]
for name in ['east','south']:
 i=(512-448)//2;box=(i,i,i+448,i+448)
 mask=np.asarray(Image.open(p/(name+'-coverage.png')).crop(box));assert np.all(mask==255)
 photo=Image.open(p/(name+'-source-photo.png')).crop(box);normal=Image.open(p/(name+'-actual-normal.png')).crop(box)
 ap=p/(name+'-dolostone-photo.jpg');npth=p/(name+'-dolostone-normal.png')
 photo.save(ap,quality=95,subsampling=0,optimize=True);normal.save(npth,compress_level=6)
 decoded=np.asarray(Image.open(ap).convert('RGB'));norm=np.asarray(Image.open(npth).convert('RGB'));assert np.array_equal(norm,np.asarray(normal))
 lum=lut[decoded]@L
 rows.append({'name':name,'source':source[name],'crop_box_pixels':list(box),'crop_extent_m':5.25,'pixels':448,'fully_source_supported':True,'photo_file':ap.name,'photo_sha256':hashlib.sha256(ap.read_bytes()).hexdigest(),'photo_decoded_rgb_sha256':hashlib.sha256(decoded.tobytes()).hexdigest(),'photo_linear_luminance_median':float(np.median(lum)),'normal_file':npth.name,'normal_sha256':hashlib.sha256(npth.read_bytes()).hexdigest(),'normal_decoded_rgb_sha256':hashlib.sha256(norm.tobytes()).hexdigest(),'normal_is_actual_source_geometry_tangent_projection':True,'photo_is_original_atlas_baked_illumination_not_measured_albedo':True})
manifest={'source_credit':'Tavasci, Lambertini, Donati, Girelli (2023), georeferenced Campanile di Val Montanaia 3D source, AMS Acta DOI/source https://amsacta.unibo.it/id/eprint/7377/ , CC BY 4.0','source_photo_sha256':'67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0','material_usage':'reusable actual local dolostone photo exemplars + actual geometry corner normals projected to local tangent; non-georeferenced on other cliffs, preserve broad physical PBR luminance and roughness, no synthetic relief/geometry','patches':rows}
(p/'MONTANAIA-LOCAL-SCAN-MATERIAL-MANIFEST.json').write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n')
o=Image.new('RGB',(1400,810),'#121923');d=ImageDraw.Draw(o);f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',26);s=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
d.text((20,12),'MONTANAIA • REAL LOCAL DOLOSTONE MATERIAL EXEMPLARS',font=f,fill='white')
d.text((20,48),'Source-only derivation • original photo atlas + measured geometry normals • real 5.25m crops • full source support',font=s,fill='#bec8d2')
for j,r in enumerate(rows):
 x=20+j*700;name=r['name'];im=Image.open(p/r['photo_file']);n=Image.open(p/r['normal_file']);o.paste(im.resize((336,336)),(x,110));o.paste(n.resize((336,336)),(x+344,110))
 d.text((x,465),f'{name.upper()} ACTUAL SOURCE PHOTO',font=s,fill='white');d.text((x+344,465),'MEASURED TANGENT NORMAL',font=s,fill='white')
 d.text((x,500),f'448×448 • 5.25m patch • 100% actual source support',font=s,fill='#bec8d2')
 d.text((x,535),f'Original source triangle count: {r["source"]["actual_projected_triangles_used"]}',font=s,fill='#bec8d2')
 d.text((x,570),f'Median linear photo luminance: {r["photo_linear_luminance_median"]:.3f}',font=s,fill='#bec8d2')
d.text((20,720),'Not a new survey of distant cliffs. Photographic luminance includes original lighting; material reuse is explicitly approximate.',font=s,fill='#cbd3df')
o.save(p/'MONTANAIA-REAL-LOCAL-SCAN-MATERIAL-BOARD.jpg',quality=94)
print(json.dumps(rows,indent=2))
