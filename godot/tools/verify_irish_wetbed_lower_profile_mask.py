#!/usr/bin/env python3
"""Independent real shader mask and lower physical source raw pixels."""
import pathlib,sys,json,hashlib
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);all_rows={}
for backend in ('forward_plus','gl_compatibility'):
 rows={}
 for arm,flags in [('pool_reference',(False,True,True)),('lower_off',(False,True,False)),('lower_on',(True,True,False)),('lower_negative',(False,True,False)),('opw_dependency_off',(False,False,False))]:
  folder=root/backend/arm
  row=json.loads((folder/'receipt.json').read_text())
  assert (row['active_lower'],row['active_opw'],row['pool_reference'])==flags and row['active_natural'] and row['active_pool'],(backend,arm,row)
  assert len(row['recipe_keys'])==(9 if flags[0] else 0),row
  assert row['renderer']==backend and row['samples']>=140000 and row['wet']>=1000 and row['dry']>=1000 and row['miss']==row['leak']==0,(backend,arm,row)
  actual=Image.open(folder/'actual.png').convert('RGB');expected=Image.open(folder/'expected.png').convert('RGB')
  assert actual.size==expected.size and actual.width==512 and actual.width*actual.height>=row['samples']
  a=actual.getchannel('R').tobytes()[:row['samples']];b=expected.getchannel('R').tobytes()[:row['samples']]
  assert all(x in (0,255) for x in a+b) and a==b,(backend,arm)
  assert sum(x==255 for x in b)==row['wet']
  source=(folder/'source-positions-rgbaf.bin').read_bytes()
  assert len(source)==actual.width*actual.height*16
  rows[arm]={'row':row,'source':hashlib.sha256(source).hexdigest(),'actual':actual,'expected':expected}
 for a,b in [('pool_reference','lower_off'),('lower_off','lower_negative')]:
  assert rows[a]['source']==rows[b]['source'] and ImageChops.difference(rows[a]['expected'],rows[b]['expected']).getbbox() is None
  assert ImageChops.difference(rows[a]['actual'],rows[b]['actual']).getbbox() is None,(backend,a,b)
 assert rows['lower_off']['row']['groups']['pond']==rows['lower_on']['row']['groups']['pond'],backend
 assert rows['lower_on']['row']['groups']['other_lower_course']['dry']>10000,backend
 assert rows['lower_off']['source']!=rows['lower_on']['source'],backend
 all_rows[backend]={a:{'row':r['row'],'source':r['source']} for a,r in rows.items()}
for arm in all_rows['forward_plus']:
 assert all_rows['forward_plus'][arm]['source']==all_rows['gl_compatibility'][arm]['source'],arm
 assert all_rows['forward_plus'][arm]['row']['groups']==all_rows['gl_compatibility'][arm]['row']['groups'],arm
print(json.dumps(all_rows,indent=2))
