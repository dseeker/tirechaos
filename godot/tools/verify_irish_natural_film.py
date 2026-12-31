#!/usr/bin/env python3
"""Independent real native matched scene and source-derived lighting contrast."""
import json,sys,pathlib,math,statistics
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);errors=[];out={}
def ck(ok,msg):
 if not ok:errors.append(msg)
def pct(a,q):
 a=sorted(a);return a[round(q*(len(a)-1))]
def region(img,box,green=False):
 w,h=img.size
 img=img.crop(tuple(round(a*b) for a,b in zip(box,[w,h,w,h]))).convert('RGB')
 pixels=list(img.getdata())
 if green:pixels=[p for p in pixels if p[1]>p[0]*1.05 and p[1]>p[2]*1.10]
 y=[.2126*r+.7152*g+.0722*b for r,g,b in pixels]
 return {'mean':statistics.mean(y),'p10':pct(y,.1),'p50':pct(y,.5),'p90':pct(y,.9),'spread':pct(y,.9)-pct(y,.1),'black_fraction':sum(t<8 for t in y)/len(y),'white_fraction':sum(t>248 for t in y)/len(y),'pixels':len(y)} if y else {}
for kind in ['headless','native']:
 rows={a:json.loads((root/kind/a/'receipt.json').read_text()) for a in ('stock','positive','negative')}
 out[kind]={'lighting':{k:v['actual_lighting'] for k,v in rows.items()}}
 for a,r in rows.items():ck(r['failures']==0 and r['checks']>=10 and r['active']==(a=='positive'),f'{kind} {a} exact fixture')
 ck(rows['stock']['unchanged']==rows['positive']['unchanged']==rows['negative']['unchanged'],f'{kind} exact all shared scene, geometry, atlas, camera and shadows')
 ck(rows['stock']['actual_lighting']==rows['negative']['actual_lighting'],f'{kind} explicit negative exact light')
 p=rows['positive']['actual_lighting']
 ck(all(abs(p[k]-v)<1e-4 for k,v in {'ibl':.70,'lux':70000,'temperature':5200,'agx_contrast':1.48,'agx_white':12,'exposure':.95}.items()),f'{kind} positive exact resource')
 if kind=='headless':
  ck(rows['stock']['motion']==rows['positive']['motion']==rows['negative']['motion'] and len(rows['positive']['motion'])==240,'exact actual physical route all240 rows')
  out[kind]['motion_rows']=len(rows['positive']['motion'])
  continue
 frames={}
 for i,(s,p,n) in enumerate(zip(rows['stock']['frames'],rows['positive']['frames'],rows['negative']['frames'])):
  ck({k:v for k,v in s.items() if k!='hash'}=={k:v for k,v in p.items() if k!='hash'}=={k:v for k,v in n.items() if k!='hash'},'matched actual camera '+s['name'])
  name=s['name'];imgs={a:Image.open(root/kind/a/(name+'.png')).convert('RGB') for a in rows}
  ck(ImageChops.difference(imgs['stock'],imgs['negative']).getbbox() is None,'stock explicit negative same actual raster '+name)
  ck(ImageChops.difference(imgs['stock'],imgs['positive']).getbbox() is not None,'actual positive lighting change '+name)
  boxes={'near':(.05,.52,.45,.95),'field':(.10,.48,.90,.92),'sky':(.1,.04,.90,.28)}
  frames[name]={b:{a:region(im,box,b!='sky') for a,im in imgs.items()} for b,box in boxes.items()}
  for b in boxes:
   p=frames[name][b]['positive'];s=frames[name][b]['stock']
   if p and s:
    ck(p['black_fraction']<=max(.03,s['black_fraction']+.015),'no excessive clipped blacks '+name+' '+b)
    ck(p['white_fraction']<=max(.05,s['white_fraction']+.02),'no excessive clipped whites '+name+' '+b)
 out[kind]['rasters']=frames
 # Quantitative visual diagnostics retained separately from actual source
 # parity. Different real reference view/exposure is not a pixel target.
 changes=[]
 for name in ['01-opening-near','03-mid-field','04-far-horizon','05-lower-pasture']:
  r=frames[name]['field'];s=r['stock'];p=r['positive']
  if s and p:changes.append({'name':name,'spread_ratio':p['spread']/max(.001,s['spread']),'stock_median':s['p50'],'positive_median':p['p50']})
 out[kind]['field_contrast_diagnostics']=changes
print(json.dumps({'strict_source_raster_pass':not errors,'errors':errors,'groups':out,'editorial_accepted':False,'physical_windows_gpu_qualified':False},indent=2))
sys.exit(bool(errors))
