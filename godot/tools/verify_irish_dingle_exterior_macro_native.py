#!/usr/bin/env python3
"""Actual native exterior colour, identical fixed real terrain and near source."""
import json,sys,pathlib,statistics
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]);errors=[];out={}
def ck(ok,msg):
 if not ok:errors.append(str(msg))
rows={a:json.loads((root/a/'views.json').read_text()) for a in ('stock','positive','negative')}
for a,r in rows.items():
 ck(r['layered_active'] and r['renderer']=='forward_plus' and r['macro_actual']['actual_macro_active']==(a=='positive') and r['score']==0 and r['hits']==0 and r['save_absent'] and r['initial_tire']==r['final_tire'],f'{a} actual source and no game/ledger change')
 ck(len(r['views'])==9,f'{a} all actual matched cameras')
for key in ('mesh','physical_shapes','landcover_actual','expected_camera_far_m','initial_tire','final_tire'):
 ck(rows['stock'][key]==rows['positive'][key]==rows['negative'][key],key+' exact geometry/collision/source parity')
m={a:r['macro_actual'] for a,r in rows.items()}
ck(m['stock']['prefix_sha']==m['positive']['prefix_sha']==m['negative']['prefix_sha'],'exact original full source atlas prefix')
ck(m['stock']['atlas_width']==m['positive']['atlas_width']==m['negative']['atlas_width'] and m['stock']['atlas_height']==m['negative']['atlas_height']==m['positive']['prefix_rows'],'exact old source atlas width/origins')
ck(m['positive']['source_raw_sha']=='6bc32410fbf26456c18fb8fd36430d94be54d38577b990571580b9cc8a3d4eeb' and m['positive']['actual_exterior_materials']==4 and m['positive']['source_masked_posts']==1252,'exact actual source bytes and four production exterior materials')
for i in range(len(rows['stock']['views'])):
 v=[rows[a]['views'][i] for a in rows]
 ck(all({k:y for k,y in x.items() if k not in ('sha256',)}=={k:y for k,y in v[0].items() if k not in ('sha256',)} for x in v),'exact actual camera pose '+v[0]['name'])
 name=v[0]['name'];ims={a:Image.open(root/a/(name+'.png')).convert('RGB') for a in rows}
 ck(ImageChops.difference(ims['stock'],ims['negative']).getbbox() is None,'stock explicit negative actual exact '+name)
 diff=ImageChops.difference(ims['stock'],ims['positive']);mad=sum(ImageStat.Stat(diff).mean)/3
 out[name]={'positive_stock_MAD':mad}
 if name=='08-near-ground-only':
  ck(mad<=.05,'actual near-only full frame no visible exterior colour leak')
 if name in ('04-midfield-center','05-lower-center','07-wide-layered-landscape'):
  ck(mad>.05,'actual source exterior visible macro change '+name)
print(json.dumps({'strict_source_and_raster_pass':not errors,'errors':errors,'actual_source':m,'views':out,'editorial_accepted':False,'physical_windows_gpu_qualified':False},indent=2))
sys.exit(bool(errors))
