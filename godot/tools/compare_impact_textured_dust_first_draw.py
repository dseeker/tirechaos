#!/usr/bin/env python3
"""Independent actual tiny native first-draw comparator; no game/art verdict."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image
import numpy as np
ARMS=('scoped','textured','negative','legacy-air'); TICKS=(5,8,12,24,36)

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def alpha(a):
 return {'min':int(a.min()),'max':int(a.max()),'nonzero':int((a>0).sum()),'opaque':int((a>127).sum()),'weighted':float(a.sum()/255.)}
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--root',required=True,type=Path);ap.add_argument('--revision',required=True);ap.add_argument('--out',required=True,type=Path);a=ap.parse_args();rows={};files={};fails=[];checks=0
 def check(ok,msg):
  nonlocal checks;checks+=1
  if not ok:fails.append(msg)
 for arm in ARMS:
  folder=a.root/arm;data=json.loads((folder/'actual-first-draw.json').read_text());rows[arm]=data;files[arm]={}
  check(data['revision']==a.revision and data['arm']==arm and data['fails']==0,arm+' exact source/arm/no native guard failure')
  check(data['renderer']=='forward_plus' and data['driver']=='vulkan' and '6b1d9928' in data['engine']['hash'] and data['engine']['major']==4 and data['engine']['minor']==8 and data['engine']['status']=='stable',arm+' actual pinned native engine and Vulkan')
  check(data['dust_shader']==('res://shaders/impact_textured_dust.gdshader' if arm in ('textured','legacy-air') else 'res://shaders/impact_dust.gdshader'),arm+' actual dust shader path')
  check(data['neutral_taa']==False and data['valid_alpha_frames']>=3,arm+' actual mixed neutral alpha and diagnostics TAA disabled only')
  expected_air='res://shaders/impact_air_ring_legacy.gdshader' if arm=='legacy-air' else ('res://shaders/impact_textured_dust.gdshader' if arm=='textured' else 'res://shaders/impact_air_ring.gdshader')
  check(data['air_shader']==expected_air,arm+' actual ring/gust shader path')
  check(tuple(x['draw_tick'] for x in data['rows'])==TICKS,arm+' exact actual draw ticks')
  for x in data['rows']:
   tick=x['draw_tick'];check(x['actual_source_still_bound'],f'{arm}:{tick} actual bound source retained')
   for kind in ('full','neutral'):
    m=x[kind];p=folder/m['path'];im=Image.open(p);im.load();arr=np.asarray(im.convert('RGBA' if kind=='neutral' else 'RGB'));files[arm][kind,tick]=arr
    check(im.size==(320,240) and sha(p)==m['sha256'] and m['draw_calls']>0 and m['objects']>0 and m['primitives']>0,f'{arm}:{tick}:{kind} actual hash/decode/counters')
    if kind=='neutral':
     check(im.mode=='RGBA',f'{arm}:{tick} real RGBA'); stats=alpha(arr[:,:,3]);reported=m['alpha'];check(all(stats[k]==reported[k] for k in ('min','max','nonzero','opaque')) and abs(stats['weighted']-reported['weighted'])<1e-4,f'{arm}:{tick} independent alpha math')
 ref=rows['scoped'];keys=('camera_transform','camera_fov','source_origin','actual_parent_ground_y','root_taa','neutral_taa','dust_amount','dust_lifetime','dust_base_size','fixture_only_seeds')
 def chips(data):return {k:v for k,v in data['bound_chip_presentation'].items() if k not in ('air_presentation','textured_dust_presentation')}
 for arm in ARMS[1:]:
  check(chips(rows[arm])==chips(ref) and bool(chips(ref).get('texture_only')) and chips(ref).get('source_atlas')=='res://assets/impact_fx/contact_chips.png',arm+' actual existing scoped chip presentation unchanged')
  check(all(rows[arm][k]==ref[k] for k in keys),arm+' camera/source point/root TAA/emitter extent/seed exact')
  check(all(abs(x['fx_age']-y['fx_age'])<1e-5 for x,y in zip(rows[arm]['rows'],ref['rows'])),arm+' actual effect age matched at draw ticks')
 # Stock/explicit negative must genuinely reproduce the same source dust;
 # legacy ring override must not silently change the positive dust.
 for tick in TICKS:
  check(np.array_equal(files['scoped']['neutral',tick],files['negative']['neutral',tick]),f'{tick} exact stock/negative neutral alpha/color')
  check(np.array_equal(files['textured']['neutral',tick],files['legacy-air']['neutral',tick]),f'{tick} exact textured/legacy-air neutral alpha/color')
 weighted={arm:sum(alpha(files[arm]['neutral',tick][:,:,3])['weighted'] for tick in TICKS[1:]) for arm in ARMS}
 check(weighted['scoped']>0 and weighted['textured']>=.50*weighted['scoped'],'positive source dust retains at least half the actual stock weighted alpha over ticks8..36; not hidden')
 check(any(not np.array_equal(files['textured']['neutral',t],files['scoped']['neutral',t]) for t in TICKS),'real positive material alters rendered dust')
 result={'scope':'actual tiny native source first draw, not full-game physics or photorealism/marketing','revision':a.revision,'checks':checks,'fails':fails,'passed':not fails,'weighted_alpha_sum_ticks_8_12_24_36':weighted,'full_negative_pixel_diff_max':{str(t):int(np.abs(files['scoped']['full',t].astype(int)-files['negative']['full',t].astype(int)).max()) for t in TICKS},'actual_art_acceptance_pending':True};a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2));return int(bool(fails))
if __name__=='__main__':raise SystemExit(main())
