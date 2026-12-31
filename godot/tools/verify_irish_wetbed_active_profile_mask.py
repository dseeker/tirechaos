#!/usr/bin/env python3
"""Independent raw pixel and actual source sample receipts across hydrology arms."""
import pathlib,sys,json,hashlib
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1])
all_rows={}
for backend in ('forward_plus','gl_compatibility'):
    rows={}
    for arm,flags in [('legacy_reference',(False,False,True)),('legacy',(False,False,False)),('natural',(True,False,False)),('pool',(True,True,False)),('negative',(True,False,False))]:
        folder=root/backend/arm
        row=json.loads((folder/'receipt.json').read_text())
        assert (row['active_natural'],row['active_pool'],row['legacy_include'])==flags,(backend,arm,row)
        assert row['renderer']==backend and row['samples']>=80000 and row['wet']>=1000 and row['dry']>=1000 and row['miss']==row['leak']==0,(backend,arm,row)
        actual=Image.open(folder/'actual.png').convert('RGB');expected=Image.open(folder/'expected.png').convert('RGB')
        assert actual.size==expected.size and actual.width==512 and actual.width*actual.height>=row['samples']
        a=actual.getchannel('R').tobytes()[:row['samples']];b=expected.getchannel('R').tobytes()[:row['samples']]
        assert all(x in (0,255) for x in a+b) and a==b,(backend,arm)
        assert sum(x==255 for x in b)==row['wet']
        source=(folder/'source-positions-rgbaf.bin').read_bytes()
        assert len(source)==actual.width*actual.height*16
        rows[arm]={'row':row,'source':hashlib.sha256(source).hexdigest(),'actual':actual,'expected':expected}
    for a,b in [('legacy_reference','legacy'),('natural','negative')]:
        assert rows[a]['source']==rows[b]['source'] and ImageChops.difference(rows[a]['expected'],rows[b]['expected']).getbbox() is None
        assert ImageChops.difference(rows[a]['actual'],rows[b]['actual']).getbbox() is None,(backend,a,b)
    assert rows['natural']['row']['groups']['brook']['wet']!=rows['pool']['row']['groups']['brook']['wet'],backend
    assert rows['natural']['row']['groups']['pond']==rows['pool']['row']['groups']['pond'],backend
    all_rows[backend]={a:{'row':r['row'],'source':r['source']} for a,r in rows.items()}
for arm in all_rows['forward_plus']:
    assert all_rows['forward_plus'][arm]['source']==all_rows['gl_compatibility'][arm]['source'],arm
    assert all_rows['forward_plus'][arm]['row']['groups']==all_rows['gl_compatibility'][arm]['row']['groups'],arm
print(json.dumps(all_rows,indent=2))
