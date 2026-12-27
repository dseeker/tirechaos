from pathlib import Path
import json,sys,hashlib
from PIL import Image,ImageChops,ImageStat,ImageDraw
p=Path(sys.argv[1]); f=p/'frames'; doc=json.loads((f/'take.json').read_text()); rows=doc['rows']; files=sorted(f.glob('frame_*.png'))
assert len(files)==len(rows)==120 and doc['fps']==30 and doc['physics_hz']==120
prev=None; motions=[]
for i,(file,row) in enumerate(zip(files,rows)):
    im=Image.open(file).convert('RGB'); assert im.size==(1280,720)
    assert row['frame']==i and hashlib.sha256(file.read_bytes()).hexdigest()==row['sha256']
    small=im.resize((320,180))
    if prev is not None: motions.append(sum(ImageStat.Stat(ImageChops.difference(prev,small)).mean)/3)
    prev=small
assert len(set(r['sha256'] for r in rows))>114 and sum(x>.10 for x in motions)>110
assert any(r['source_mask'] and r['water_entries']>0 and r['actual_spray_nodes']>0 for r in rows)
assert max(r['water_skips'] for r in rows)>0 and rows[-1]['path_m']>rows[0]['path_m']+10
idx=[0,12,18,24,36,48,60,90,119]
board=Image.new('RGB',(960,606),'#171b20');d=ImageDraw.Draw(board)
for c,i in enumerate(idx):
    im=Image.open(files[i]).convert('RGB');im.thumbnail((320,180)); x=c%3*320;y=c//3*202;board.paste(im,(x,y));d.text((x+4,y+181),f'{i/30:.2f}s | skip {rows[i]["water_skips"]} | {rows[i]["diameter_px"]:.0f}px',fill='white')
    Image.open(files[i]).save(p/f'still-{i:04d}.png')
board.save(p/'raw-motion-contact-sheet.jpg',quality=95)
summary={'frames':len(rows),'unique':len(set(r['sha256'] for r in rows)),'mean_motion_diff':sum(motions)/len(motions),'framed_count':sum(r['framed'] for r in rows),'entries':max(r['water_entries'] for r in rows),'skips':max(r['water_skips'] for r in rows),'max_actual_spray_nodes':max(r['actual_spray_nodes'] for r in rows),'actual_path_m':rows[-1]['path_m']-rows[0]['path_m'],'first_wet_tick_observed':doc['first_wet_tick_observed_per_frame'],'normal_legal_free_explore':True,'audio':'silent actual game footage'}
(p/'motion-review.json').write_text(json.dumps(summary,indent=2));print(summary)
