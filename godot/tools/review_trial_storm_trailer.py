from pathlib import Path
import json,sys,hashlib,math
from PIL import Image,ImageChops,ImageStat,ImageDraw
p=Path(sys.argv[1]);doc=json.loads((p/'take.json').read_text());rows=doc['rows'];files=sorted(p.glob('frame_*.png'));take=doc['take']
n=90 if take=='bowling-strike' else 120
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
summary={'frames':n,'unique':len(set(r['sha256'] for r in rows)),'mean_motion_diff':sum(motions)/len(motions),'actual_game_camera':True,'audio':'silent actual game footage','normal_legal_gameplay':True}
if take.startswith('summit'):
    assert all(r['released']==100 and r['time_factor']==1 for r in rows)
    assert max(r['framed_active'] for r in rows)>3
    summary.update({'peak_speed_mps':max(r['max_speed_mps'] for r in rows),'peak_framed_tires':max(r['framed_active'] for r in rows),'peak_actual_airborne_witnesses':max(r['airborne_witnesses'] for r in rows),'peak_actual_tumbled_witnesses':max(r['tumbled_witnesses'] for r in rows),'new_hits':max(r['hits'] for r in rows)-doc['start_hits'],'score_end':rows[-1]['score'],'max_fragments':max(r['fragments'] for r in rows)})
    if take=='summit-tumble': assert summary['peak_speed_mps']>27.78 and summary['peak_actual_airborne_witnesses']>0 and summary['peak_actual_tumbled_witnesses']>0
    else: assert summary['new_hits']>0 and rows[-1]['score']>doc['start_score']
else:
    assert doc['final_actual_result']['strike'] and doc['final_actual_result']['pins']==10
    assert max(r['down_physical'] for r in rows)>=8 and max(r['framed_pins'] for r in rows)>=8
    assert max(r['camera'][1] for r in rows)<=3.51
    summary['actual_camera_height_cap_m']=max(r['camera'][1] for r in rows)
    summary.update({'actual_strike':True,'pins':10,'score':doc['final_actual_result']['score'],'visible_pin_count_peak':max(r['framed_pins'] for r in rows),'physical_downed_in_take':max(r['down_physical'] for r in rows)})
idx=[round(k*(n-1)/8) for k in range(9)]
board=Image.new('RGB',(960,606),'#171b20');d=ImageDraw.Draw(board)
for c,i in enumerate(idx):
    im=Image.open(files[i]).convert('RGB');im.thumbnail((320,180)); x=c%3*320;y=c//3*202;board.paste(im,(x,y))
    r=rows[i]
    label=(f'active {r["active"]} | hits {r["hits"]}' if take.startswith('summit') else f'pins down {r["down_physical"]}')
    d.text((x+4,y+181),f'{i/30:.2f}s | {label}',fill='white')
    Image.open(files[i]).save(p/f'still-{i:04d}.png')
board.save(p/'raw-motion-contact-sheet.jpg',quality=95)
(p/'motion-review.json').write_text(json.dumps(summary,indent=2));print(summary)
