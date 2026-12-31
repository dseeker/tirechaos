#!/usr/bin/env python3
"""Actual dry bank shader points, exact wet membership and actual wet neighbours."""
import pathlib,sys,json,hashlib,struct,math
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);out={}
for backend in ('forward_plus','gl_compatibility'):
 rows={}
 for arm in ('stock','positive','negative'):
  folder=root/backend/arm
  r=json.loads((folder/'receipt.json').read_text())
  assert r['renderer']==backend and r['bank_active']==(arm=='positive') and r['active_tributary']
  assert r['samples']>=180000 and r['wet']>=1000 and r['dry']>=1000 and r['miss']==r['leak']==r['wet_bank_leaks']==r['long_range_leaks']==0,(arm,r)
  actual=Image.open(folder/'actual.png').convert('RGB');expected=Image.open(folder/'expected.png').convert('RGB')
  assert actual.size==expected.size and actual.width==512 and actual.width*actual.height>=r['samples']
  reds=actual.getchannel('R').tobytes()[:r['samples']];ex=expected.getchannel('R').tobytes()[:r['samples']]
  greens=actual.getchannel('G').tobytes()[:r['samples']];blues=actual.getchannel('B').tobytes()[:r['samples']]
  assert reds==ex and set(reds)<=set((0,255)) and not any(blues)
  assert all(g==0 for a,g in zip(reds,greens) if a==255)
  source=(folder/'source-positions-rgbaf.bin').read_bytes();assert len(source)==actual.width*actual.height*16
  pos=struct.iter_unpack('<ffff',source);positions=[(x,z) for x,y,z,a in pos][:r['samples']]
  site_data=(folder/'source-sites-i32.bin').read_bytes();assert len(site_data)==r['samples']*4
  sites=[x[0] for x in struct.iter_unpack('<i',site_data)]
  assert all((site>=0)==bool(a) for site,a in zip(sites,reds))
  wet_buckets={}
  for (x,z),a,site in zip(positions,reds,sites):
   if a:wet_buckets.setdefault((math.floor(x),math.floor(z)),[]).append((x,z,site))
  damp_points=0;worst=0.;nearest_sites={}
  for (x,z),g in zip(positions,greens):
   if not g:continue
   damp_points+=1;best=math.inf;nearest=-1
   ix,iz=math.floor(x),math.floor(z)
   for i in range(-4,5):
    for j in range(-4,5):
     for wx,wz,site in wet_buckets.get((ix+i,iz+j),()):
      d=(x-wx)**2+(z-wz)**2
      if d<best:best=d;nearest=site
   assert best<=3.5**2,(backend,arm,x,z,best)
   worst=max(worst,math.sqrt(best));nearest_sites[str(nearest)]=nearest_sites.get(str(nearest),0)+1
  assert damp_points==r['bank_count']
  if arm=='positive':
   assert damp_points>100 and all(r['bank_groups'].get(k,0)>0 for k in ('pond','active_brook','tributary_course')),(backend,r)
   assert all(nearest_sites.get(str(site),0)>0 for site in range(5)),(backend,nearest_sites)
  else:assert damp_points==0
  rows[arm]={'row':r,'source':hashlib.sha256(source).hexdigest(),'actual':actual,'expected':expected,'maximum_actual_wet_neighbor_m':worst,'nearest_actual_wet_sites':nearest_sites}
 assert rows['stock']['source']==rows['positive']['source']==rows['negative']['source']
 assert ImageChops.difference(rows['stock']['actual'],rows['negative']['actual']).getbbox() is None
 assert all(ImageChops.difference(rows['stock']['expected'],rows[k]['expected']).getbbox() is None for k in rows)
 out[backend]={k:{a:v for a,v in r.items() if a not in ('actual','expected')} for k,r in rows.items()}
print(json.dumps(out,indent=2))
