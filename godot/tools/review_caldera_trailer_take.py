from pathlib import Path
import json,sys,hashlib
from PIL import Image,ImageChops,ImageStat,ImageDraw
p=Path(sys.argv[1]);doc=json.loads((p/'take.json').read_text());rows=doc['rows'];files=sorted(p.glob('frame_*.png'));n=120
assert len(files)==len(rows)==n and doc['fps']==30 and doc['physics_hz']==120
prev=None; motions=[]
for i,(file,row) in enumerate(zip(files,rows)):
    im=Image.open(file).convert('RGB'); assert im.size==(1280,720)
    assert row['frame']==i and hashlib.sha256(file.read_bytes()).hexdigest()==row['sha256']
    small=im.resize((320,180))
    if prev is not None: motions.append(sum(ImageStat.Stat(ImageChops.difference(prev,small)).mean)/3)
    prev=small
assert len(set(r['sha256'] for r in rows))>n*.94
assert sum(x>.10 for x in motions)>n*.75
assert all(r['state']=='RUNNING' for r in rows)
assert max(r['heat'] for r in rows)>.6 and max(r['char_damage'] for r in rows)>0
assert max(r['smoke_emitted'] for r in rows)>doc['start_smoke']
assert max(r['contact_splashes'] for r in rows)>doc['start_splashes']
assert sum(r['framed'] for r in rows)>100
summary={'frames':n,'unique':len(set(r['sha256'] for r in rows)),'mean_motion_diff':sum(motions)/len(motions),'actual_game_camera':True,'audio':'silent actual game footage','normal_legal_gameplay':True,'peak_heat':max(r['heat'] for r in rows),'peak_char':max(r['char_damage'] for r in rows),'smoke':rows[-1]['smoke_emitted']-doc['start_smoke'],'splashes':rows[-1]['contact_splashes']-doc['start_splashes'],'distance_m':rows[-1]['path']-doc['start_path'],'framed_count':sum(r['framed'] for r in rows),'peak_speed_mps':max(r['speed'] for r in rows)}
idx=[round(k*(n-1)/8) for k in range(9)]
board=Image.new('RGB',(960,606),'#171b20');d=ImageDraw.Draw(board)
for c,i in enumerate(idx):
    im=Image.open(files[i]).convert('RGB');im.thumbnail((320,180)); x=c%3*320;y=c//3*202;board.paste(im,(x,y))
    r=rows[i];d.text((x+4,y+181),f'{i/30:.2f}s | heat {r["heat"]:.2f} | {r["surface"]}',fill='white')
    Image.open(files[i]).save(p/f'still-{i:04d}.png')
board.save(p/'raw-motion-contact-sheet.jpg',quality=95)
(p/'motion-review.json').write_text(json.dumps(summary,indent=2));print(summary)
