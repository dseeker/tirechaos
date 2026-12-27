#!/usr/bin/env python3
"""Measure actual floor shadow contribution using same-camera native readbacks."""
from pathlib import Path
import argparse,json,math
import numpy as np
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('capture_dir');p.add_argument('--out',required=True);a=p.parse_args();root=Path(a.capture_dir);out=Path(a.out);out.mkdir(parents=True,exist_ok=True)
report=json.loads((root/'human-eye-report.json').read_text());rows=report['rows'];assert len(rows)==15 and not report['failures']
results=[]
for i,r in enumerate(rows):
 name=f"{i+1:02d}-{r['id']}";visible=np.array(Image.open(root/f'{name}.png').convert('RGBA'),dtype=np.float64);background=np.array(Image.open(root/f'background-{name}.png').convert('RGBA'),dtype=np.float64);no_shadow=np.array(Image.open(root/f'no-shadows-{name}.png').convert('RGBA'),dtype=np.float64);assert visible.shape==background.shape==no_shadow.shape
 lum=lambda im:im[:,:,:3]@np.array([.2126,.7152,.0722]);v,b,n=map(lum,(visible,background,no_shadow));cx,cy=r['floor_contact_px'];Y,X=np.indices(v.shape);roi=((X-cx)**2+(Y-cy)**2)<max(18.,min(120.,r['projected_diameter_px']*.45))**2
 # Only floor pixels where the visible model with shadows disabled is
 # practically equal to the empty floor reference; excludes actual silhouette.
 floor=roi&(background[:,:,3]>250)&(np.abs(no_shadow-background).max(axis=2)<=7)
 delta=n-v;cast=floor&(delta>3.);shade=delta[cast];results.append({'id':r['id'],'floor_pixels':int(floor.sum()),'contact_shadow_pixels':int(cast.sum()),'median_cast_darkening':float(np.median(shade)) if shade.size else 0.,'peak_cast_darkening':float(shade.max()) if shade.size else 0.})
assert all(r['contact_key']==rows[0]['contact_key'] and r['contact_key_lumens']==rows[0]['contact_key_lumens'] and r['floor_color']==rows[0]['floor_color'] and r['eye']==rows[0]['eye'] and r['fov']==rows[0]['fov'] for r in rows)
assert sum(r['contact_shadow_pixels']>0 for r in results)>=8,results
result={'fixed_contact_key':rows[0]['contact_key'],'lumens':rows[0]['contact_key_lumens'],'floor':rows[0]['floor_color'],'rows':results};(out/'actual-shadow-report.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
