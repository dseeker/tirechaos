from pathlib import Path
import json,sys,hashlib
from PIL import Image,ImageDraw
p=Path(sys.argv[1]);a=json.loads((p/'chase/take.json').read_text());b=json.loads((p/'skate/take.json').read_text())
assert a['initial']==b['initial'] and a['normal_legal_run'] and b['normal_legal_run']
assert len(a['rows'])==len(b['rows'])==60
keys=['tire','velocity','spin','score','time','state']
for ra,rb in zip(a['rows'],b['rows']):
    assert all(ra[k]==rb[k] for k in keys),(ra['frame'],[(k,ra[k],rb[k]) for k in keys if ra[k]!=rb[k]])
    for side,row in [('chase',ra),('skate',rb)]:
        path=p/side/f'frame_{row["frame"]:04d}.png'
        assert hashlib.sha256(path.read_bytes()).hexdigest()==row['sha256']
assert sum(r['framed'] for r in b['rows'])>=57
valid=[r for r in b['rows'] if r['ground']]
assert len(valid)>=55 and all(r['ground']['camera_sphere_clear'] for r in valid)
low=sum(.27<=r['ground']['ground_eye_m']<1.3 for r in valid)
assert low>len(valid)*.75
assert b['rows'][-1]['fov']>65 and a['rows'][-1]['fov']<55
board=Image.new('RGB',(960,4*292),'#172027');d=ImageDraw.Draw(board)
for i,n in enumerate([8,20,40,59]):
    for j,side in enumerate(['chase','skate']):
        im=Image.open(p/side/f'frame_{n:04d}.png').convert('RGB');im.thumbnail((480,270));board.paste(im,(j*480,i*292))
        r=(a if side=='chase' else b)['rows'][n]
        eye=r['ground'].get('ground_eye_m',r['ground'].get('eye_m',0))
        d.text((j*480+4,i*292+272),f'{side} | actual same frame {n} | eye {eye:.2f}m | FOV {r["fov"]:.1f}',fill='white')
board.save(p/'actual-skate-chase-comparison.jpg',quality=96)
summary={'same_actual_60_frame_physics':True,'initial':a['initial'],'skate_samples':len(valid),'near_ground':low,'all_skate_sphere_safe':True,'skate_framed':sum(r['framed'] for r in b['rows'])}
(p/'same-physics-review.json').write_text(json.dumps(summary,indent=2));print(summary)
