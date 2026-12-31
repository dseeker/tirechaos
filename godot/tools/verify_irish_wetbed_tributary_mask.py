#!/usr/bin/env python3
"""Preserve original raw labels/raster and strict actual represented source independently."""
import pathlib,sys,json,hashlib,struct
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);out={};errors=[]
def ck(ok,msg):
 if not ok:errors.append(str(msg))
for backend in ('forward_plus','gl_compatibility'):
 rows={}
 for arm in ('lower_reference','tributary_off','tributary_on','tributary_negative'):
  folder=root/backend/arm;r=json.loads((folder/'receipt.json').read_text())
  ck(r['renderer']==backend and r['samples']==188571 and r['historical_source_samples']==163561 and r['active_tributary']==(arm=='tributary_on') and r['lower_reference']==(arm=='lower_reference'),f'{backend}/{arm} exact source census')
  raw={k:(folder/k).read_bytes() for k in ('source-positions-rgbaf.bin','source-represented-rgbaf.bin','source-original-sites-i32.bin','source-represented-sites-i32.bin','historical-indices-i32.bin')}
  hist=[x[0] for x in struct.iter_unpack('<i',raw['historical-indices-i32.bin'])]
  old=Image.open(folder/'actual.png').convert('RGB').getchannel('R').tobytes()[:r['samples']];ex=Image.open(folder/'expected.png').convert('RGB').getchannel('R').tobytes()[:r['samples']]
  actual=Image.open(folder/'actual-represented.png').convert('RGB').getchannel('R').tobytes()[:r['samples']];expected=Image.open(folder/'expected-represented.png').convert('RGB').getchannel('R').tobytes()[:r['samples']]
  # Exact historical source bytes from prior official raw RED run.
  prior_source='22f9425f0112eab5f6e57e22dc504d99b91e5e21332be1f69e0243a8013a698d' if arm=='tributary_on' else 'bcf5e97f38e147c7481cdf3ea88a256555560c4be744b92c04a56cac7e31e1df'
  ck(hashlib.sha256(raw['source-positions-rgbaf.bin']).hexdigest()==prior_source,f'{backend}/{arm} exact prior raw original coordinates')
  if arm=='lower_reference':
   ck(hashlib.sha256(old).hexdigest()=='98d1ba3441eaed6253e35812d781091cf40c1ad0e666f063591f20e949cb2e6b' and r['miss']==1 and r['leak']==0,f'{backend} exact prior original expanded reference RED raster')
  ck(len(r['source_classification_changes'])==(6 if arm=='tributary_on' else 4),f'{backend}/{arm} exact measured original vs represented wet labels')
  ck(all((site>=0)==bool(v) for (site,),v in zip(struct.iter_unpack('<i',raw['source-original-sites-i32.bin']),ex)),f'{backend}/{arm} original physical labels')
  ck(all((site>=0)==bool(v) for (site,),v in zip(struct.iter_unpack('<i',raw['source-represented-sites-i32.bin']),expected)),f'{backend}/{arm} represented actual physical labels')
  ck(all(old[i]==ex[i] for i in hist),f'{backend}/{arm} unchanged strict historical source grid')
  if arm!='lower_reference':ck(actual==expected,f'{backend}/{arm} every actual represented wet/dry point strict zero')
  rows[arm]={'row':r,'hashes':{k:hashlib.sha256(v).hexdigest() for k,v in raw.items()},'historical_actual':bytes(old[i] for i in hist),'historical_expected':bytes(ex[i] for i in hist),'original_expanded_mismatch':sum(a!=b for a,b in zip(old,ex)),'represented_mismatch':sum(a!=b for a,b in zip(actual,expected))}
 for a,b in [('lower_reference','tributary_off'),('tributary_off','tributary_negative')]:
  ck(rows[a]['hashes']==rows[b]['hashes'],backend+' exact identical OFF source input '+a+' '+b)
  ck(rows[a]['historical_actual']==rows[b]['historical_actual'],backend+' exact historical OFF raster '+a+' '+b)
 out[backend]={k:{a:v for a,v in r.items() if not a.startswith('historical_')} for k,r in rows.items()}
print(json.dumps({'strict_pass':not errors,'errors':errors,'groups':out,'historical_original_expanded_reference_RED_preserved':True},indent=2))
sys.exit(bool(errors))
