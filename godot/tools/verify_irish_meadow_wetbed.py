#!/usr/bin/env python3
"""Independent actual wetbed source/route and matched native raster evidence."""
import json,sys,pathlib,math
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]);source=sys.argv[2];errors=[];summary={}
def check(ok,label):
 if not ok:errors.append(label)
 print(('PASS ' if ok else 'FAIL ')+label)
def color(im,roi):
 data=list(im.crop(roi).getdata());d=sorted(g-r for r,g,b in data)
 return {'green_red_mean':sum(d)/len(d),'p50':d[len(d)//2],'green_fraction':sum(x>5 for x in d)/len(d)}
for mode in ('headless','native'):
 rows={}
 for arm in ('stock','positive','negative'):
  path=root/mode/arm/'receipt.json'
  if not path.exists():check(False,mode+'/'+arm+' missing actual receipt');continue
  row=json.loads(path.read_text());rows[arm]=row
  expected=(21 if arm=='positive' else 13)+(4 if mode=='native' else 0)
  check(row['source']==source and row['arm']==arm and row['failures']==0 and row['checks']==expected,mode+'/'+arm+' exact actual checks')
 if len(rows)!=3:continue
 a,b,c=(rows[x] for x in ('stock','positive','negative'))
 check(a['atlas_sha']==b['atlas_sha']==c['atlas_sha'],mode+' actual whole atlas byte exact')
 check(a['geometry']==b['geometry']==c['geometry'] and b['geometry']['bad']==0 and b['geometry']['wet']==38985 and b['geometry']['dry']==50230,mode+' all 89,215 actual source physical triangle classifications, no dry leakage')
 check(a['textures']==c['textures']==[] and len(b['textures'])==3 and all(x['size']==[2048,2048] for x in b['textures']),mode+' exact original PBR only positive')
 check(a['first_wet']==b['first_wet']==c['first_wet'] and a['wet_entries']==b['wet_entries']==c['wet_entries'] and all(x['exited'] for x in rows.values()),mode+' actual same water entry and dry exit')
 check(len(a['motion'])==len(b['motion'])==len(c['motion']) and len(a['motion'])>12,mode+' actual complete route sample count')
 worst=0.;bad=0
 for x,y,z in zip(a['motion'],b['motion'],c['motion']):
  if any(x[k]!=y[k] or x[k]!=z[k] for k in ('tick','wet','surface','site','entries')):bad+=1
  worst=max(worst,math.dist(x['p'],y['p']),math.dist(x['p'],z['p']),math.dist(x['v'],y['v']),math.dist(x['v'],z['v']))
 check(bad==0 and worst<=.0001,mode+' exact physical source contact and route parity')
 summary[mode]={'geometry':b['geometry'],'first_wet':b['first_wet'],'wet_entries':b['wet_entries'],'motion_rows':len(a['motion']),'maximum_motion_difference':worst}
 if mode=='native':
  check(all(r['native'] and r['renderer']=='forward_plus' and 'llvmpipe' in r['device'].lower() for r in rows.values()),'actual independent CPU Vulkan Forward+ renderer')
  check(a['frames']==b['frames']==c['frames'] and len(a['frames'])==4,'actual matched native camera and resolution')
  metrics=[]
  for frame in a['frames']:
   name=frame['file'];ims={k:Image.open(root/mode/k/name).convert('RGB') for k in rows}
   check(all(im.size==(1280,720) for im in ims.values()),name+' actual original full native frame')
   check(ImageChops.difference(ims['stock'],ims['negative']).getbbox() is None,name+' exact OFF/negative native pixels')
   if name=='dry.png':
    roi=(250,420,1020,680);diff=ImageChops.difference(ims['stock'].crop(roi),ims['positive'].crop(roi))
    mad=sum(ImageStat.Stat(diff).mean)/3.;check(mad<=.5,'actual near dry grass appearance retained');metrics.append({'name':name,'MAD':mad})
   if name in ('pond.png','brook.png'):
    roi=(320,190,960,530)
    diff=ImageChops.difference(ims['stock'].crop(roi),ims['positive'].crop(roi))
    mad=sum(ImageStat.Stat(diff).mean)/3.;s=color(ims['stock'],roi);p=color(ims['positive'],roi)
    metrics.append({'name':name,'MAD':mad,'stock':s,'positive':p,'green_reduction':s['green_red_mean']-p['green_red_mean']})
  wet=[x for x in metrics if x['name'] in ('pond.png','brook.png')]
  check(len(wet)==2 and all(r['MAD']>=1. for r in wet) and any(r['green_reduction']>=1 for r in wet),'actual visible submerged source substrate in both water views, less green bed')
  summary[mode]['raster']=metrics
result={'source':source,'strict_pass':not errors,'errors':errors,'groups':summary,'editorial_accepted':False,'physical_windows_gpu_qualified':False}
(root/'independent-review.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));sys.exit(1 if errors else 0)
