#!/usr/bin/env python3
"""Actual production atlas channel proof; inherited wetbed raw red stays independent."""
import pathlib,sys,json,hashlib,struct,math
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);out={};errors=[]
def ck(ok,msg):
 if not ok:errors.append(str(msg))
for renderer in ('forward_plus','gl_compatibility'):
 rows={}
 for arm in ('stock','positive','negative'):
  folder=root/renderer/arm
  r=json.loads((folder/'receipt.json').read_text())
  ck(r['renderer']==renderer and r['bank_eligibility']==(arm=='positive') and r['active_tributary'] and r['unchanged'],f'{renderer} {arm} real source and scene')
  ck(r['samples']>=180000 and r['wet']>=1000 and r['dry']>=1000 and r['long_range_leaks']==0,f'{renderer} {arm} real sample census')
  actual=Image.open(folder/'actual.png').convert('RGB');expected=Image.open(folder/'expected.png').convert('RGB')
  red=actual.getchannel('R').tobytes()[:r['samples']];ex=expected.getchannel('R').tobytes()[:r['samples']]
  green=actual.getchannel('G').tobytes()[:r['samples']];blue=actual.getchannel('B').tobytes()[:r['samples']]
  ck(not any(blue),f'{renderer} {arm} zero far damp')
  raw=(folder/'source-positions-rgbaf.bin').read_bytes();physical_raw=(folder/'representable-sites-i32.bin').read_bytes();original_raw=(folder/'source-sites-i32.bin').read_bytes()
  positions=[(x,z) for x,y,z,a in struct.iter_unpack('<ffff',raw)][:r['samples']]
  orig=[x[0] for x in struct.iter_unpack('<i',original_raw)];real=[x[0] for x in struct.iter_unpack('<i',physical_raw)]
  ck(all((site>=0)==bool(a) for site,a in zip(orig,ex)),f'{renderer} {arm} raw original physical labels')
  original_wet_leaks=sum(bool(g) and t>=0 for g,t in zip(green,orig));real_wet_leaks=sum(bool(g) and t>=0 for g,t in zip(green,real))
  wet_buckets={}
  for (x,z),site in zip(positions,orig):
   if site>=0:wet_buckets.setdefault((math.floor(x),math.floor(z)),[]).append((x,z,site))
  damp_points=0;worst=0.;nearest_sites={};outside=0
  for (x,z),g in zip(positions,green):
   if not g:continue
   damp_points+=1;best=math.inf;nearest=-1
   ix,iz=math.floor(x),math.floor(z)
   for i in range(-4,5):
    for j in range(-4,5):
     for wx,wz,site in wet_buckets.get((ix+i,iz+j),()):
      d=(x-wx)**2+(z-wz)**2
      if d<best:best=d;nearest=site
   if best>3.5**2:outside+=1
   if math.isfinite(best):worst=max(worst,math.sqrt(best))
   nearest_sites[str(nearest)]=nearest_sites.get(str(nearest),0)+1
  if arm=='positive':
   ck(original_wet_leaks==real_wet_leaks==outside==0,f'{renderer} strict positive zero wet and >3.5m damp leaks')
   ck(damp_points>100 and all(nearest_sites.get(str(site),0)>0 for site in range(5)),f'{renderer} actual all five site bank coverage')
   ck(r['bank_stats']['extra_sampler_count']==0 and r['bank_stats']['eligible_posts']>100 and max(t['interpolated_reach_bound_m'] for t in r['bank_stats']['tiles'])<3.5,f'{renderer} actual tile metric source')
  rows[arm]={'row':r,'source':hashlib.sha256(raw).hexdigest(),'actual':actual,'red':red,'expected':ex,'physical':hashlib.sha256(physical_raw).hexdigest(),'damp_points':damp_points,'maximum_actual_wet_neighbor_m':worst,'outside3_5_m':outside,'original_wet_leaks':original_wet_leaks,'representable_wet_leaks':real_wet_leaks,'nearest_actual_wet_sites':nearest_sites}
 ck(rows['stock']['source']==rows['positive']['source']==rows['negative']['source'],renderer+' exact source coordinates')
 ck(rows['stock']['physical']==rows['positive']['physical']==rows['negative']['physical'],renderer+' exact actual representable sites')
 ck(rows['stock']['red']==rows['positive']['red']==rows['negative']['red'],renderer+' inherited wetbed raw unchanged, no claimed correction')
 ck(rows['stock']['row']['actual_atlas_prefix_sha']==rows['positive']['row']['actual_atlas_prefix_sha']==rows['negative']['row']['actual_atlas_prefix_sha'],renderer+' exact original atlas prefix including field/satellite')
 ck(ImageChops.difference(rows['stock']['actual'],rows['negative']['actual']).getbbox() is None,renderer+' explicit negative exact old raster')
 out[renderer]={k:{a:v for a,v in r.items() if a not in ('actual','red','expected')} for k,r in rows.items()}
print(json.dumps({'strict_bank_eligibility_pass':not errors,'errors':errors,'inherited_wetbed_strict_gate_not_requalified_here':True,'groups':out,'editorial_accepted':False},indent=2))
sys.exit(bool(errors))
