#!/usr/bin/env python3
"""Independent actual static source optical raster and exact physical parity."""
import json,sys,pathlib,math
from PIL import Image,ImageChops,ImageStat,ImageFilter
root=pathlib.Path(sys.argv[1]);source=sys.argv[2];errors=[];summary={}
def check(ok,label):
 if not ok:errors.append(label)
 print(('PASS ' if ok else 'FAIL ')+label)
def mad(a,b,roi):
 return sum(ImageStat.Stat(ImageChops.difference(a.crop(roi),b.crop(roi))).mean)/3.
def highpass(im,roi):
 a=im.crop(roi).convert('L');b=a.filter(ImageFilter.GaussianBlur(2.0))
 return [float(x)-float(y) for x,y in zip(a.getdata(),b.getdata())]
def corr(a,b):
 ma=sum(a)/len(a);mb=sum(b)/len(b)
 da=[x-ma for x in a];db=[x-mb for x in b]
 d=math.sqrt(sum(x*x for x in da)*sum(x*x for x in db))
 return sum(x*y for x,y in zip(da,db))/d if d>1e-8 else 0.
def aligned_corr(a,b,roi):
 # Real small wave refraction may shift the image a pixel or two.
 bval=highpass(b,roi);scores=[]
 for dx in (-2,0,2):
  for dy in (-2,0,2):
   rr=(roi[0]+dx,roi[1]+dy,roi[2]+dx,roi[3]+dy)
   scores.append(corr(highpass(a,rr),bval))
 return max(scores)
assert len(sys.argv)==4 and sys.argv[3]=='--compat-only', 'this source correction qualifies actual staged GL only; preserve prior native proof separately'
for mode in ('compatibility',):
 rows={}
 for arm in ('stock','positive','negative'):
  path=root/mode/arm/'receipt.json'
  if not path.exists():check(False,mode+'/'+arm+' missing actual receipt');continue
  r=json.loads(path.read_text());rows[arm]=r
  check(r['source']==source and r['arm']==arm and r['failures']==0 and r['checks']>=20,mode+'/'+arm+' all actual source checks')
 if len(rows)!=3:continue
 a,b,c=(rows[x] for x in ('stock','positive','negative'))
 for prop in ('atlas_sha','geometry','textures','first_wet','wet_entries'):
  check(a[prop]==b[prop]==c[prop],mode+' actual same '+prop)
 check(len(a['geometry']['meshes'])==4 and a['geometry']['wet_count']>1000 and a['geometry']['lod']==54,mode+' all actual wet geometry and exact wet tile plan')
 check(all(x['exited'] for x in rows.values()) and a['wet_entries']>=1,mode+' true tire water to dry far bank')
 check(len(a['motion'])==len(b['motion'])==len(c['motion']) and len(a['motion'])>12,mode+' same complete real route rows')
 worst=0.;bad=0
 for x,y,z in zip(a['motion'],b['motion'],c['motion']):
  if any(x[k]!=y[k] or x[k]!=z[k] for k in ('tick','wet','surface','site','entries')):bad+=1
  worst=max(worst,math.dist(x['p'],y['p']),math.dist(x['p'],z['p']),math.dist(x['v'],y['v']),math.dist(x['v'],z['v']))
 check(bad==0 and worst<=.0001,mode+' exact physical contact and solver route parity')
 summary[mode]={'geometry':a['geometry'],'motion_rows':len(a['motion']),'maximum_motion_difference':worst,'wet_entries':a['wet_entries'],'water':{k:v['water'] for k,v in rows.items()}}
 check(all(all(bool(w['turbidity'])==(k=='positive') for w in r['water']) for k,r in rows.items()),mode+' actual per-water backend flag')
 if mode=='headless':continue
 if mode=='native':check(all(r['native'] and r['renderer']=='forward_plus' and 'llvmpipe' in r['device'].lower() for r in rows.values()),'actual native CPU Vulkan Forward+ renderer')
 else:check(all(r['native'] and r['renderer']=='gl_compatibility' and r.get('staged_web_lighting_proof') is True and r.get('physical_units') is False for r in rows.values()),'actual native GL raster on exact staged Web lighting project, not physically lit native whiteout')
 common={k:[f for f in r['frames'] if not f['diagnostic_hidden_water']] for k,r in rows.items()}
 check(common['stock']==common['positive']==common['negative'] and len(common['stock'])==5,'actual all five exact fixed prelaunch camera poses')
 refs=[f for f in b['frames'] if f['diagnostic_hidden_water']]
 check(len(refs)==2,'actual two separately labelled source-bed diagnostic frames')
 metrics=[]
 for f in common['stock']:
  name=f['file'];ims={k:Image.open(root/mode/k/name).convert('RGB') for k in rows}
  check(all(im.size==(1280,720) for im in ims.values()),name+' actual 1280x720')
  check(ImageChops.difference(ims['stock'],ims['negative']).getbbox() is None,name+' exact OFF/negative native pixels')
  roi=(440,250,840,470)
  delta=mad(ims['stock'],ims['positive'],roi)
  if name=='dry.png':
   check(delta<=.5,'same dry terrain no turbidity colour leak');metrics.append({'name':name,'MAD':delta})
  elif name.endswith('_overhead.png'):
   site=name.split('_')[0]
   rf=next(x for x in refs if x['file']==site+'_real_opaque_bed_reference.png')
   check(all(rf[k]==f[k] for k in ('eye','forward','fov','resolution')),site+' actual same-camera hidden-water diagnostic reference')
   ref=Image.open(root/mode/'positive'/rf['file']).convert('RGB')
   before=aligned_corr(ims['stock'],ref,roi);after=aligned_corr(ims['positive'],ref,roi)
   metrics.append({'name':name,'MAD':delta,'stock_ground_correlation':before,'positive_ground_correlation':after,'stock_ground_MAD':mad(ims['stock'],ref,roi),'positive_ground_MAD':mad(ims['positive'],ref,roi)})
   check(delta>=1.0,site+' actual visible optical change')
   check(after>=.15,site+' actual underlying real opaque substrate retains texture structure through turbid water')
   check(mad(ims['positive'],ref,roi)>=mad(ims['stock'],ref,roi)+2.0,site+' actual visible water-layer separation increases versus overly-transparent optical baseline')
  else:
   mean=ImageStat.Stat(ims['positive'].crop(roi)).mean
   metrics.append({'name':name,'MAD':delta,'mean_rgb':mean})
   check(delta>=.5 and max(mean)>=15.,name+' actual oblique water visible and optical composition differs')
 summary[mode]['raster']=metrics
result={'source':source,'strict_pass':not errors,'errors':errors,'groups':summary,'editorial_accepted':False,'physical_windows_gpu_qualified':False,'qualification_scope':'actual staged native GL only, prior native source evidence separate'}
(root/'independent-review.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));sys.exit(1 if errors else 0)
