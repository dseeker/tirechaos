#!/usr/bin/env python3
"""Independent all-arm actual atlas receipt and matched camera raster checks.
No political claims about photographed Ireland. Editorial quality is separate."""
import hashlib,json,pathlib,sys
from PIL import Image,ImageChops,ImageStat
raw=pathlib.Path(sys.argv[1])
arms=['stock','positive','negative','authored_stock','authored_positive','no_source']
groups={};errors=[]
def ck(ok,label):
 if not ok: errors.append(label)
def mad(a,b):
 return sum(ImageStat.Stat(ImageChops.difference(a,b)).mean)/3.
for kind in ['headless','native']:
 base=raw/kind
 if not base.exists():continue
 rows={k:json.loads((base/k/'receipt.json').read_text()) for k in arms}
 for k,row in rows.items():
  expected=k in ('positive','authored_positive')
  ck(row['arm']==k and row['failures']==0 and row['field_material_active'] is expected,f'{kind} source {k}')
  ck(row['source_bands']!={} if expected else not row['source_bands'],f'{kind} actual atlas bands {k}')
  if expected:
   for label,band in row['source_bands'].items():
    ck(band['errors']==0 and band['covered']+band['protected']+band['no_field']==band['size'][0]*band['size'][1] and band['max_source_quantization_delta']<=.007,f'{kind} actual all-post band {k}/{label}')
    ck(band['protected']==band['submerged']+band['dirt'],f'{kind} physical protected count {k}/{label}')
  for item in ('existing_blocks','textures','geometry'):
   ck(row[item]==rows['stock'][item],f'{kind} stock byte-identical physical/old material source {k}/{item}')
 result={'actual_bands':{k:v['source_bands'] for k,v in rows.items()}}
 if kind=='native':
  raster={}
  for k in arms:
   for f in rows[k]['frames']:
    image=base/k/(f['name']+'.png')
    ck(image.exists() and hashlib.sha256(image.read_bytes()).hexdigest()==f['hash'],f'native raw capture {k}/{f["name"]}')
  for reference,positive,negative in [('stock','positive','negative'),('authored_stock','authored_positive',None)]:
   r=rows[reference]['frames'];p=rows[positive]['frames']
   ck(len(r)==len(p)==6,'actual complete six fixed native views')
   metrics=[]
   for a,b in zip(r,p):
    ck(a['name']==b['name'] and a['eye']==b['eye'],'actual fixed same camera pose')
    ia=Image.open(base/reference/(a['name']+'.png')).convert('RGB');ib=Image.open(base/positive/(a['name']+'.png')).convert('RGB')
    ck(ia.size==ib.size and ia.width>=960 and ia.height>=540,'actual native matched resolution')
    if negative:
     z=next(x for x in rows[negative]['frames'] if x['name']==a['name'])
     ck(z['eye']==a['eye'] and z['hash']==a['hash'],'explicit negative native same exact original pixels')
    metrics.append({'frame':a['name'],'MAD':mad(ia,ib)})
   ck(sum(x['MAD']>=.5 for x in metrics)>=2,'actual material visible in at least two independent matched views')
   raster[positive]=metrics
  result['raster']=raster
 groups[kind]=result
ck('headless' in groups and 'native' in groups,'actual headless and native independent groups')
report={'strict_pass':not errors,'errors':errors,'groups':groups,'editorial_accepted':False,'physical_windows_gpu_qualified':False}
(raw/'independent-review.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
raise SystemExit(bool(errors))
