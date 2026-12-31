#!/usr/bin/env python3
"""Actual same mapped source and near/mid PBR + distant anti-repetition comparison."""
import hashlib,json,pathlib,sys,math
from PIL import Image,ImageChops,ImageStat,ImageFilter
raw=pathlib.Path(sys.argv[1])
arms=['reference','stock','positive','negative']
groups={};errors=[]
def ck(ok,label):
 if not ok: errors.append(label)
def mad(a,b,region=None):
 if region:a,b=a.crop(region),b.crop(region)
 return sum(ImageStat.Stat(ImageChops.difference(a,b)).mean)/3.
def highpass_rms(im,region):
 a=im.crop(region).convert('L');b=a.filter(ImageFilter.GaussianBlur(6.))
 v=[float(x)-float(y) for x,y in zip(a.getdata(),b.getdata())]
 return math.sqrt(sum(x*x for x in v)/len(v))
for kind in ['headless','native']:
 base=raw/kind
 rows={k:json.loads((base/k/'receipt.json').read_text()) for k in arms}
 for k,row in rows.items():
  expected=k!='reference';distance=k=='positive'
  ck(row['arm']==k and row['failures']==0 and row['field_material_active'] is expected and row['field_distance_active'] is distance,f'{kind} source {k}')
  ck(row['source_bands']!={} if expected else not row['source_bands'],f'{kind} actual atlas bands {k}')
  if expected:
   for label,band in row['source_bands'].items():
    ck(band['errors']==0 and band['covered']+band['protected']+band['no_field']==band['size'][0]*band['size'][1] and band['max_source_quantization_delta']<=.007,f'{kind} actual complete physical/source field band {k}/{label}')
    ck(band['protected']==band['submerged']+band['dirt'],f'{kind} physical protected count {k}/{label}')
   ck(row['source_bands']==rows['stock']['source_bands'],f'{kind} actual source field atlas unchanged {k}')
  for item in ('existing_blocks','textures','geometry'):
   ck(row[item]==rows['stock'][item],f'{kind} unchanged existing physical/source texture bytes {k}/{item}')
 result={'actual_bands':{k:v['source_bands'] for k,v in rows.items()}}
 if kind=='native':
  for k in arms:
   ck(len(rows[k]['frames'])==6,'actual complete native views '+k)
   for f in rows[k]['frames']:
    image=base/k/(f['name']+'.png')
    ck(image.exists() and hashlib.sha256(image.read_bytes()).hexdigest()==f['hash'],f'native raw capture {k}/{f["name"]}')
  metrics=[]
  for i,f in enumerate(rows['stock']['frames']):
   views={k:rows[k]['frames'][i] for k in arms}
   ck(all(v['name']==f['name'] and v['eye']==f['eye'] for v in views.values()),f['name']+' fixed actual same camera')
   ck(views['stock']['hash']==views['negative']['hash'],f['name']+' exact source distance OFF/negative native pixels')
   images={k:Image.open(base/k/(f['name']+'.png')).convert('RGB') for k in arms}
   ck(all(v.size==(1280,720) for v in images.values()),f['name']+' actual source resolution')
   row={'name':f['name'],'positive_stock_MAD':mad(images['positive'],images['stock'])}
   if f['name']=='01-opening-near':
    region=(0,480,500,700)
    row['near_foreground_MAD']=mad(images['positive'],images['stock'],region)
    ck(row['near_foreground_MAD']<=.2,'actual true near PBR foreground preserved, distance only')
   if f['name']=='04-far-horizon':
    region=(0,270,1280,720)
    a=mad(images['stock'],images['reference'],region);b=mad(images['positive'],images['reference'],region)
    row['far_original_material_reference_MAD']={'stock':a,'positive':b}
    ck(a>.5 and b<=a*.75,'actual long-range source material returns toward stable original, no extra checker')
    rois=[(530,285,830,350),(875,295,1110,404),(540,620,720,690)]
    hp={k:[highpass_rms(v,roi) for roi in rois] for k,v in images.items()}
    row['far_detail_rms']=hp
    # Match closer to previously stable stock material in at least two
    # sampled terrain patches, not an arbitrary global blur threshold.
    ck(sum(abs(x-y)<=abs(z-y) for x,y,z in zip(hp['positive'],hp['reference'],hp['stock']))>=2,'actual distant periodic texture response reduced in independent terrain patches')
   metrics.append(row)
  result['raster']=metrics
 groups[kind]=result
report={'strict_pass':not errors,'errors':errors,'groups':groups,'editorial_accepted':False,'physical_windows_gpu_qualified':False}
(raw/'independent-review.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2));raise SystemExit(bool(errors))
