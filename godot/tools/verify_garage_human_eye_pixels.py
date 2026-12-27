#!/usr/bin/env python3
"""Measure actual renderer pixel silhouettes from same-camera diagnostic backgrounds."""
from pathlib import Path
import argparse,json,math
import numpy as np
from PIL import Image,ImageDraw,ImageFont
p=argparse.ArgumentParser();p.add_argument('capture_dir');p.add_argument('--out',required=True);a=p.parse_args();root=Path(a.capture_dir);out=Path(a.out);out.mkdir(parents=True,exist_ok=True)
report=json.loads((root/'human-eye-report.json').read_text());rows=report['rows'];assert len(rows)==15 and not report['failures']
visual=[]
for i,r in enumerate(rows):
 name=f"{i+1:02d}-{r['id']}";image=Image.open(root/f'{name}.png').convert('RGBA');background=Image.open(root/f'background-{name}.png').convert('RGBA');assert image.size==background.size==tuple(r['viewport'])
 v=np.asarray(image,dtype=np.int16);b=np.asarray(background,dtype=np.int16);diff=np.abs(v-b).max(axis=2);x0,y0,x1,y1=r['projected_bounds'];x0,y0=max(0,math.floor(x0)),max(0,math.floor(y0));x1,y1=min(image.width,math.ceil(x1)),min(image.height,math.ceil(y1))
 region=diff[y0:y1,x0:x1]>6;yy,xx=np.nonzero(region);assert len(yy)>10
 pixels=int(yy.max()-yy.min()+1);visual.append({'id':r['id'],'measured_visible_height_px':pixels,'projected_diameter_px':r['projected_diameter_px'],'actual_diameter_m':r['actual_diameter_m'],'pitch_deg':r['pitch_deg'],'visible_pixels':int(len(yy))})
ratio=visual[-1]['measured_visible_height_px']/visual[0]['measured_visible_height_px'];assert 8.0<ratio<13.,ratio
assert all(r['eye']==rows[0]['eye'] and r['fov']==rows[0]['fov'] and r['mesh_scale']==[1.,1.,1.] and abs(r['floor_contact_y'])<1e-5 for r in rows)
assert rows[0]['pitch_deg']<0<rows[-1]['pitch_deg']
result={'actual_eye':rows[0]['eye'],'fixed_vertical_fov':rows[0]['fov'],'measured_child_to_ultra_ratio':ratio,'projected_child_to_ultra_ratio':report['child_to_ultra_projected_ratio'],'rows':visual};(out/'visible-pixel-report.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
board=Image.new('RGB',(1800,2320),'#14202b');d=ImageDraw.Draw(board);f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',28);small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20);d.text((24,12),'ACTUAL GARAGE HUMAN-EYE SHOWROOM • FIXED 1.65 m EYE / 46° FOV',font=f,fill='white');d.text((24,50),f"Actual visible child-to-ultra contrast {ratio:.2f}× • same horizontal distance, no model or lens normalization • 1 m world marker",font=small,fill='#d3cbbb')
for i,r in enumerate(visual):
 image=Image.open(root/f"{i+1:02d}-{r['id']}.png").convert('RGBA');image.thumbnail((584,410));x=i%3*600+8;y=88+i//3*445;board.paste(image,(x+(584-image.width)//2,y),image);d.text((x+10,y+414),f"{r['id'].replace('_',' ').upper()} • Ø {r['actual_diameter_m']:.3f}m • {r['pitch_deg']:+.1f}°",font=small,fill='white')
board.save(out/'actual-human-eye-all15.jpg',quality=94)
