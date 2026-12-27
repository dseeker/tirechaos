from pathlib import Path
import json,sys,hashlib
from PIL import Image,ImageChops,ImageStat,ImageDraw
p=Path(sys.argv[1]);d=json.loads((p/'diagnostic.json').read_text())
imgs={k:Image.open(p/(k+'.png')).convert('RGB') for k,v in d['samples'].items()}
for k,v in d['samples'].items():
    assert hashlib.sha256((p/(k+'.png')).read_bytes()).hexdigest()==v['sha256']
    assert imgs[k].size==(1280,720)
def diff(a,b,box=None):
    if box:a,b=a.crop(box),b.crop(box)
    return sum(ImageStat.Stat(ImageChops.difference(a,b)).mean)/3
pairs=[('01-static-off','02-static-motion-enabled'),('03-object-motion-off','04-object-motion-on'),('05-camera-motion-off','06-camera-motion-on'),('07-film-grade-off','08-film-grade-on')]
for a,b in pairs:
    assert d['samples'][a]['actor']==d['samples'][b]['actor'] and d['samples'][a]['camera']==d['samples'][b]['camera']
hud=(20,20,124,70); actor=(420,220,900,500); bg=(100,150,300,620)
stats={}
for a,b in pairs:
    stats[a]={'global':diff(imgs[a],imgs[b]),'actor':diff(imgs[a],imgs[b],actor),'background':diff(imgs[a],imgs[b],bg),'hud':diff(imgs[a],imgs[b],hud)}
    assert stats[a]['hud'] <.05
assert stats['01-static-off']['global']<.18
assert stats['03-object-motion-off']['actor']>.6
assert stats['03-object-motion-off']['background']<.35
assert stats['05-camera-motion-off']['background']>.6
assert stats['07-film-grade-off']['global']>.25
assert d['final_motion']['actual_velocity_dispatches']>3
board=Image.new('RGB',(960,1168),'#171b20'); pen=ImageDraw.Draw(board)
for i,(a,b) in enumerate(pairs):
    for j,k in enumerate([a,b]):
        img=imgs[k].copy();img.thumbnail((480,270));x=j*480;y=i*292;board.paste(img,(x,y));pen.text((x+4,y+272),k,fill='white')
board.save(p/'actual-film-diagnostic-board.jpg',quality=96)
(p/'pixel-review.json').write_text(json.dumps(stats,indent=2));print(stats)
