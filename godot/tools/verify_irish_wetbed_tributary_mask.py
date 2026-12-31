#!/usr/bin/env python3
"""Independent actual production shader and physical site mask across tributary arms."""
import pathlib,sys,json,hashlib
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);all_rows={}
for backend in ('forward_plus','gl_compatibility'):
 rows={}
 for arm,flags in [('lower_reference',(False,True)),('tributary_off',(False,False)),('tributary_on',(True,False)),('tributary_negative',(False,False))]:
  folder=root/backend/arm
  row=json.loads((folder/'receipt.json').read_text())
  assert (row['active_tributary'],row['lower_reference'])==flags and row['active_natural'] and row['active_pool'] and row['active_lower'] and row['active_opw'],(backend,arm,row)
  assert len(row['recipe_keys'])==9 and len(row['tributary_recipe_keys'])==(5 if flags[0] else 0),row
  assert row['renderer']==backend and row['samples']>=180000 and row['wet']>=1000 and row['dry']>=1000 and row['miss']==row['leak']==0,(backend,arm,row)
  assert (row['source_sites'].get('4',{}).get('count',0)>100)==flags[0],(backend,arm,row['source_sites'])
  actual=Image.open(folder/'actual.png').convert('RGB');expected=Image.open(folder/'expected.png').convert('RGB')
  assert actual.size==expected.size and actual.width==512 and actual.width*actual.height>=row['samples']
  a=actual.getchannel('R').tobytes()[:row['samples']];b=expected.getchannel('R').tobytes()[:row['samples']]
  assert all(x in (0,255) for x in a+b) and a==b,(backend,arm)
  assert sum(x==255 for x in b)==row['wet']
  source=(folder/'source-positions-rgbaf.bin').read_bytes()
  assert len(source)==actual.width*actual.height*16
  rows[arm]={'row':row,'source':hashlib.sha256(source).hexdigest(),'actual':actual,'expected':expected,'bits':b}
 for a,b in [('lower_reference','tributary_off'),('tributary_off','tributary_negative')]:
  assert rows[a]['source']==rows[b]['source'] and ImageChops.difference(rows[a]['expected'],rows[b]['expected']).getbbox() is None
  assert ImageChops.difference(rows[a]['actual'],rows[b]['actual']).getbbox() is None,(backend,a,b)
 a,b=rows['tributary_off'],rows['tributary_on']
 assert a['row']['groups']['pond']==b['row']['groups']['pond'],backend
 assert a['source']!=b['source'] and b['row']['wet']>a['row']['wet'],backend
 assert all(y==255 for x,y in zip(a['bits'],b['bits']) if x==255),(backend,'old physical wet must remain wet')
 all_rows[backend]={arm:{'row':r['row'],'source':r['source']} for arm,r in rows.items()}
for arm in all_rows['forward_plus']:
 assert all_rows['forward_plus'][arm]['source']==all_rows['gl_compatibility'][arm]['source'],arm
 assert all_rows['forward_plus'][arm]['row']['groups']==all_rows['gl_compatibility'][arm]['row']['groups'],arm
print(json.dumps(all_rows,indent=2))
