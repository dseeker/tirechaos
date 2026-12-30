#!/usr/bin/env python3
"""Independent actual full-size Forward+ READY screenshot verification; no hardware claim."""
import hashlib,json,math,pathlib,sys
from PIL import Image,ImageChops,ImageStat,ImageDraw
root=pathlib.Path(sys.argv[1]); arms=('stock','instrument','negative')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def close(a,b,tol):return math.dist(a,b)<=tol
reports={};images={}
for role in arms:
    folder=root/role;report=json.loads((folder/'report.json').read_text());png=folder/'ready.png'
    assert report['actual_native_frame'] and not report['physical_gpu_qualified'] and report['renderer']=='forward_plus' and report['driver']=='vulkan' and report['adapter'],role
    assert report['engine']['hash']=='6b1d9928daae3867beddb1110a99468b4b09cf34' and report['source']=='708779b1722361b183d21cf76e4df4b8e1beba06'
    assert report['quality']==2 and report['render_scale']==1 and report['physics_hz']==120 and report['png_size']==report['view_size']==[1600,900] and report['png_sha256']==sha(png)
    assert report['state']=='READY' and report['run']==0 and report['tire_frozen'] and report['score']==report['career_hits']==0 and report['instrument']==(role=='instrument')
    with Image.open(png) as im:assert im.format=='PNG' and im.size==(1600,900);im.verify()
    im=Image.open(png).convert('RGB');assert max(ImageStat.Stat(im).stddev)>10;images[role]=im;reports[role]=report
for role in arms[1:]:
    a,b=reports['stock'],reports[role]
    for key in ('scene','tire','shots','aim','power','state','run','tire_frozen','score','career_hits','view_size','quality','render_scale','physics_hz'):
        assert a[key]==b[key],(role,key,a[key],b[key])
    assert close(a['tire_pose'],b['tire_pose'],.001) and close(a['camera_pose'],b['camera_pose'],.12) and abs(a['camera_fov']-b['camera_fov'])<.1,(role,'same actual READY camera/target')
    assert all(close(x,y,.02) for x,y in zip(a['camera_basis'],b['camera_basis'])),role
assert reports['stock']['dock_rect']==reports['negative']['dock_rect'] and reports['stock']['launch_rect']==reports['negative']['launch_rect']
assert reports['instrument']['dock_rect']!=reports['stock']['dock_rect']
diff=ImageChops.difference(images['stock'].crop((0,600,1600,900)),images['instrument'].crop((0,600,1600,900)))
assert sum(max(px)>12 for px in diff.getdata())/(1600*300)>.02,'no material visible dock difference'
board=Image.new('RGB',(960,3*566),(12,18,26)); draw=ImageDraw.Draw(board)
for i,role in enumerate(arms):
    draw.text((10,i*566+6),role.upper()+' / actual Forward+ capture (software runner, not hardware GPU)',fill='white')
    board.paste(images[role].resize((960,540),Image.Resampling.LANCZOS),(0,i*566+26))
board.save(root/'comparison.png')
report={'status':'GREEN','actual_native_raster':True,'actual_physical_gpu':False,'public_media_eligible':False,'source':reports['stock']['source'],'screens':{k:sha(root/k/'ready.png') for k in arms},'comparison_sha256':sha(root/'comparison.png'),'adapter':reports['stock']['adapter']}
(root/'verified.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
