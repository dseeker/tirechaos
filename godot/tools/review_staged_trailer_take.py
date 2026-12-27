"""Raw-frame provenance checks, not a substitute for human visual review."""
from pathlib import Path
import json,sys,hashlib
from PIL import Image,ImageChops,ImageStat,ImageDraw
p=Path(sys.argv[1]); shot=sys.argv[2]; frames=p/'frames'
files=sorted(frames.glob('frame_*.png'))
if not files:
    raise SystemExit('No actual frames')
doc=json.loads((frames/'take.json').read_text())
rows=doc['rows']
assert len(files)==len(rows)==150 and doc['fps']==30 and doc['physics_hz']==120
prev=None
means=[]
for i,(f,r) in enumerate(zip(files,rows)):
    assert r['frame']==i and hashlib.sha256(f.read_bytes()).hexdigest()==r['sha256']
    im=Image.open(f).convert('RGB'); assert im.size==(1280,720)
    small=im.resize((320,180))
    if prev is not None:means.append(sum(ImageStat.Stat(ImageChops.difference(prev,small)).mean)/3)
    prev=small
assert len(set(r['sha256'] for r in rows))>144
assert sum(x>.10 for x in means)>140
assert sum(bool(r['framed']) for r in rows)>135
assert rows[-1]['simulation_s']>rows[0]['simulation_s']+1
if shot=='crate':
    assert any(r['target_hit'] and len(r.get('fragments',[]))>=4 for r in rows)
else:
    assert max(r.get('snow_chunks',0) for r in rows)>0 and max(r.get('snow_releases',0) for r in rows)>0
    assert max(r['clearance_m'] for r in rows)>10 and min(r['clearance_m'] for r in rows)<max(r['clearance_m'] for r in rows)-10
indices=[0,18,36,54,72,90,105,126,149]
board=Image.new('RGB',(960,3*202),'#171b20'); d=ImageDraw.Draw(board)
for c,i in enumerate(indices):
    im=Image.open(files[i]).convert('RGB'); im.thumbnail((320,180))
    x=(c%3)*320;y=(c//3)*202
    board.paste(im,(x,y));d.text((x+4,y+181),f'{i/30:.2f}s | {rows[i]["diameter_px"]:.0f}px | score {rows[i]["score"]}', fill='white')
    Image.open(files[i]).save(p/(f'still-{i:04d}.png'))
board.save(p/'raw-motion-contact-sheet.jpg',quality=95)
summary={'frames':len(rows),'unique':len(set(r['sha256'] for r in rows)),'mean_motion_diff':sum(means)/len(means),'simulation_elapsed':rows[-1]['simulation_s']-rows[0]['simulation_s'],'framed_count':sum(bool(r['framed']) for r in rows),'min_clearance_m':min(r['clearance_m'] for r in rows),'max_clearance_m':max(r['clearance_m'] for r in rows),'score_end':rows[-1]['score'],'max_fragment_count':max(len(r.get('fragments',[])) for r in rows),'staged':True,'audio':'silent capture (game audio not recorded)','actual_game_camera':True}
(p/'motion-review.json').write_text(json.dumps(summary,indent=2))
print(summary)
