"""Preserve original Poly Haven photographed blade alpha and valid RGB.
Replace only completely transparent or very dark atlas-padding RGB with
nearest actual photographed nonblack texel to prevent dark mip fringes.
The original meshes and original source textures remain unchanged."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
import hashlib,json
root=Path(__file__).resolve().parents[1]
src=root/'assets/irish_surface';out=root/'assets/models/upland_ground'
report=[]
for name in ['grass_medium_01','grass_medium_02']:
 path=src/(name+'_color.png')
 im=np.asarray(Image.open(path).convert('RGBA')).copy()
 rgb=im[:,:,:3];alpha=im[:,:,3].copy();high=rgb.max(axis=2)
 valid=(alpha>=128)&(high>=32)
 invalid=(alpha<112)|(high<22)
 _,nearest=distance_transform_edt(~valid,return_indices=True)
 im[invalid,:3]=rgb[nearest[0][invalid],nearest[1][invalid]]
 assert np.array_equal(im[:,:,3],alpha)
 target=out/(name+'_padded_color.png');Image.fromarray(im,'RGBA').save(target)
 sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
 report.append({'source':str(path.relative_to(root)),'source_sha256':sha(path),'derivative':target.name,'sha256':sha(target),'alpha_bytes_unchanged':True,'valid_rgb_unchanged':True,'replaced_rgb_fraction':float(invalid.mean())})
(out/'GRASS-ATLAS.json').write_text(json.dumps(report,indent=2)+'\n')
