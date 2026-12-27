from pathlib import Path
import json,sys,hashlib,math
from PIL import Image,ImageChops,ImageStat,ImageDraw
p=Path(sys.argv[1])
a=json.loads((p/'base/take.json').read_text());b=json.loads((p/'film/take.json').read_text())
assert a['initial']==b['initial'] and a['staged'] and b['staged'] and a['film_arm']=='base' and b['film_arm']=='film'
assert len(a['rows'])==len(b['rows'])==60
keys=['tire','velocity','spin','score','state','camera','camera_direction','simulation_s','hits','target_hit','fragments','actual_iso']
for ra,rb in zip(a['rows'],b['rows']):
    assert all(ra[k]==rb[k] for k in keys),(ra['frame'],[(k,ra[k],rb[k]) for k in keys if ra[k]!=rb[k]])
    assert abs(ra['physical_lens']['ev100']-rb['physical_lens']['ev100'])<.00001
    assert abs(ra['physical_lens']['focal_mm']-rb['physical_lens']['focal_mm'])<.0001
    for side,row in [('base',ra),('film',rb)]:
        path=p/side/f'frame_{row["frame"]:04d}.png'
        assert hashlib.sha256(path.read_bytes()).hexdigest()==row['sha256']
assert any(r['target_hit'] and r['score']>0 and len(r['fragments'])>=6 for r in b['rows'])
assert max(r['film_fx'].get('film_grade_strength',0) for r in b['rows'])>.9
assert max(r['film_fx'].get('film_motion',{}).get('actual_velocity_dispatches',0) for r in b['rows'])>4
assert all(not r['film_fx'].get('film_motion',{}).get('failure','') for r in b['rows'])
focus_changes=[(r['frame'],r['physical_lens']['aperture_f'],s['physical_lens']['aperture_f']) for r,s in zip(a['rows'],b['rows']) if abs(r['physical_lens']['aperture_f']-s['physical_lens']['aperture_f'])>.01]
assert focus_changes
idx=[1,8,18,30,45,59]
board=Image.new('RGB',(960,6*292),'#171b20');pen=ImageDraw.Draw(board)
pixel=[]
for i,n in enumerate(idx):
    ims=[Image.open(p/side/f'frame_{n:04d}.png').convert('RGB') for side in ['base','film']]
    for j,(im,side) in enumerate(zip(ims,['base','film'])):
        assert im.size==(1280,720)
        small=im.copy();small.thumbnail((480,270));board.paste(small,(j*480,i*292))
        pen.text((j*480+4,i*292+272),f'{side} | frame {n} | real score {a["rows"][n]["score"]}',fill='white')
    diff=sum(ImageStat.Stat(ImageChops.difference(*ims)).mean)/3
    pixel.append({'frame':n,'mean_change':diff})
assert max(q['mean_change'] for q in pixel)>.3
board.save(p/'actual-game-film-comparison.jpg',quality=96)
summary={'physical_exact_60_frames':True,'real_hit_score':b['rows'][-1]['score'],'focus_changes':focus_changes,'pixel_changes':pixel,'max_real_velocity_dispatches':max(r['film_fx'].get('film_motion',{}).get('actual_velocity_dispatches',0) for r in b['rows'])}
(p/'actual-motion-comparison.json').write_text(json.dumps(summary,indent=2));print(summary)
