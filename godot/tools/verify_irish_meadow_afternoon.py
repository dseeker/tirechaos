#!/usr/bin/env python3
"""Independent raw native source/physical/raster comparator; editorial separate."""
import json,sys,pathlib,math
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]);source=sys.argv[2];errors=[];summary={}
def check(ok,label):
 if not ok:errors.append(label)
 print(('PASS ' if ok else 'FAIL ')+label)
def contrast(im,roi):
 v=sorted(im.crop(roi).convert('L').getdata())
 p10=v[len(v)//10];p50=v[len(v)//2];p90=v[len(v)*9//10]
 return {'p10':p10,'p50':p50,'p90':p90,'relative_spread':(p90-p10)/max(1,p50)}
for mode in ('headless','native'):
 rows={}
 for arm in ('stock','positive','negative'):
  path=root/mode/arm/'receipt.json'
  if not path.exists():check(False,mode+'/'+arm+' missing actual receipt');continue
  row=json.loads(path.read_text());rows[arm]=row
  check(row['source']==source and row['arm']==arm and row['failures']==0 and row['checks']==(19 if mode=='native' else 15),mode+'/'+arm+' exact actual checks')
 if len(rows)!=3:continue
 a,b,c=(rows[x] for x in ('stock','positive','negative'))
 for prop in ('camera_policy','geometry','targets','collision'):
  check(a[prop]==b[prop]==c[prop],mode+' actual exact '+prop+' parity')
 check(a['photo']==c['photo']!=b['photo'] and a['direction']==c['direction']!=b['direction'],mode+' source actual OFF/negative and positive')
 check(len(a['motion'])==len(b['motion'])==len(c['motion'])==5,mode+' solver five exact tick rows')
 for x,y,z in zip(a['motion'],b['motion'],c['motion']):
  check(x['tick']==y['tick']==z['tick'] and x['score']==y['score']==z['score'] and x['hit_ids']==y['hit_ids']==z['hit_ids'] and max(math.dist(x['p'],y['p']),math.dist(x['p'],z['p']),math.dist(x['v'],y['v']),math.dist(x['v'],z['v']))<=.0001,mode+' actual same solver tick '+str(x['tick']))
 summary[mode]={'camera':a['camera_policy'],'stock_sun':a['sun'],'positive_sun':b['sun'],'motion':a['motion']}
 if mode=='native':
  check(all(r['native'] and r['renderer']=='forward_plus' and 'llvmpipe' in r['device'].lower() for r in rows.values()),'actual independent CPU Vulkan Forward+')
  check(a['frames']==b['frames']==c['frames'] and len(a['frames'])==4,'actual matched native camera and resolution')
  metrics=[]
  for frame in a['frames']:
   name=frame['file'];ims={k:Image.open(root/mode/k/name).convert('RGB') for k in rows}
   check(all(im.size==(1280,720) for im in ims.values()),name+' actual original full native frame')
   check(ImageChops.difference(ims['stock'],ims['negative']).getbbox() is None,name+' exact OFF/negative pixels')
   if name.startswith('wide'):
    roi=(96,320,1184,600)
    diff=ImageChops.difference(ims['stock'].crop(roi),ims['positive'].crop(roi))
    mad=sum(ImageStat.Stat(diff).mean)/3.
    m0=contrast(ims['stock'],roi);m1=contrast(ims['positive'],roi)
    metrics.append({'frame':name,'ground_mad':mad,'stock':m0,'positive':m1,'contrast_gain':m1['relative_spread']-m0['relative_spread']})
  check(len(metrics)==2 and all(m['ground_mad']>=2. for m in metrics),'actual source lighting has visible ground response')
  # Editorial contrast target, not a cosmetic-only tint acceptance.
  check(any(m['contrast_gain']>=.03 for m in metrics),'at least one matched view has stronger relative ridge luminance spread')
  summary[mode]['raster']=metrics
result={'source':source,'strict_pass':not errors,'errors':errors,'groups':summary,'editorial_accepted':False,'physical_windows_gpu_qualified':False}
(root/'independent-review.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));sys.exit(1 if errors else 0)
