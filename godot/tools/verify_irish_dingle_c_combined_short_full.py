#!/usr/bin/env python3
"""Independent cross-arm actual gameplay/visual gate; preserve all raw originals."""
import argparse, hashlib, json, re
from pathlib import Path
from collections import Counter
from PIL import Image,ImageChops
p=argparse.ArgumentParser();p.add_argument('root',type=Path);p.add_argument('profiles',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
profiles=json.loads(a.profiles.read_text()); checks={}; errors=[]; evidence={}; aliases=Counter()
GEN=re.compile(r'^@StaticBody3D@\d+$')
def ck(k,v):
 checks[k]=bool(v)
 if not v:errors.append(k)
def rr(p):return json.loads(p.read_text())
def jl(p):return [json.loads(s) for s in p.read_text().splitlines() if s]
def route(p):
 rows=[json.loads(s.split(' ',1)[1]) for s in p.read_text().splitlines() if s.startswith('DINGLE_C_CAMERA_IMPACT_ROUTE ')];assert len(rows)==1;return rows[0]
def same(x,y):
 if type(x)!=type(y):return False
 if isinstance(x,list):return len(x)==len(y) and all(same(v,w) for v,w in zip(x,y))
 if isinstance(x,dict):
  if x.keys()!=y.keys():return False
  for k in x:
   v,w=x[k],y[k]
   if k=='collider_name' and v!=w and isinstance(v,str) and isinstance(w,str) and GEN.fullmatch(v) and GEN.fullmatch(w) and x.get('collider_class')==y.get('collider_class')=='StaticBody3D' and x.get('classified_ground') and y.get('classified_ground'):aliases['ground_ray_label']+=1;continue
   if not same(v,w):return False
  return True
 return x==y
def fragment_source(d,scope):
 trace=jl(d/scope/'trace.jsonl'); launch=[x['physics_tick'] for x in trace if x['event']=='launch']; assert len(launch)==1
 rows=jl(d/scope/'trace.fragment-callback-order.jsonl');assert rows[0]['event']=='session_start' and rows[-1]['event']=='session_end';internal=rows[1:-1];assert rows[-1]['raw_callback_count']==len(internal) and [x['raw_callback_ordinal'] for x in internal]==list(range(1,len(internal)+1))
 out=[]
 for x in internal:
  assert x['event']=='contact' and re.fullmatch(r'Fragment_\d+',x['data']['body']);q={k:v for k,v in x.items() if k!='raw_monotonic_usec'};q['physics_tick']-=launch[0];out.append(q)
 return out
def png(a,b):
 x,y=Image.open(a).convert('RGB'),Image.open(b).convert('RGB');assert x.size==y.size==(1280,720); diff=ImageChops.difference(x,y); strong=sum(1 for q in diff.getdata() if max(q)>18); return {'bytes_exact':a.read_bytes()==b.read_bytes(),'pixels_exact':not diff.getbbox(),'strong_pixels':strong}
try:
 for heading in (0,-25):
  source={};raster={};actual={}
  for arm,profile in profiles.items():
   d=a.root/f'held-irish-dingle-c-combined-{arm}-{heading}-raw';n=d/'short';f=d/'full120';o=d/'overlap.json';tag=f'{arm}/{heading}'
   report=rr(o);ck(tag+' complete mandatory same-source short/full physical/raw/camera overlap',not report['errors'] and report['native_short_ticks']==600 and report['full_headless_ticks']==1200 and report['native_full_route_claim'] is False)
   full=route(f/'run.log'); short=route(n/'native.log');source[arm]=(full,short,report,d)
   captured=jl(n/'native-actual-gust.jsonl');native=rr(n/'native-capture-report.json');frames={f['key']:f for f in native['actual_frames']};ck(tag+' exact per-original visual witness keys',len(captured)==len(frames) and set(q['key'] for q in captured)==set(frames))
   positive=profile['optional_expected'];actual[arm]=captured;raster[arm]={}
   for q in captured:
    k=q['key'];v=q['actual_visual'];f=frames[k];raster[arm][k]=n/f['file']; photo=v['actual_photo'];metrics=v['actual_apron_art'];vs=v['actual_vistas']
    ck(tag+'/'+k+' source exact native frame/flags and actual visible optional bindings',q['actual_frame_sha256']==f['sha256'] and q['actual_physics_frame']==f['actual_physics_frame'] and q['actual_c_world'] and q['actual_c_gust_effective']==positive and not q['actual_atlas_enabled'] and not q['actual_explicit_legacy_ring'] and v['configured']==dict.fromkeys(profile['optional_keys'],positive) and v['actual_normal_active']==positive and v['normal_source_valid']==positive and bool(vs)==positive and bool(metrics)==positive and v['actual_daylight_active']==positive and abs(v['actual_fog']-(.00024 if positive else .00062))<1e-8 and v['actual_photo_active']==positive and (not positive or photo['source_ok'] and photo['actual_source_geometry_roots']>0 and photo['actual_triangles']<=photo['fixed_triangle_cap'] and photo['actual_loaded_fade_safety_m']>=0 and photo['actual_new_colliders']==0 and photo['physics_or_score_writes']==0))
    gusts=[g for g in q['actual_live_gusts'] if g['actual_ring_visible']]
    if k=='03-impact-pair-early':ck(tag+'/'+k+' genuine early paired contact includes actual visible ring',bool(gusts))
    ck(tag+'/'+k+' actual live cue ring shader/streak separation and original visible age envelope',all(g['actual_legacy_ring']!=positive and g['actual_legacy_streak'] and g['actual_shader']==('res://shaders/impact_air_ring.gdshader' if positive else 'res://shaders/impact_air_ring_legacy.gdshader') and (not g['actual_ring_visible'] or abs(g['actual_opacity']-(.24 if positive else .60)*(1-min(1,float(g['actual_age'])/.42))**2)<=.035) for g in q['actual_live_gusts']))
   ck(tag+' actual raw source/render receipt exists each captured phase',all(v['actual_visual']['render_stats']['primitives']>0 for v in captured))
  base=source['stock'];pix={}
  for arm in ('positive','negative'):
   q=source[arm];ck(f'{arm}/{heading} exact full and short canonical physical+camera+source/score/ledger across visual arms',same(base[0]['source_receipt'],q[0]['source_receipt']) and same(base[0]['actual_rows'],q[0]['actual_rows']) and same(base[0]['actual_ready_rows'],q[0]['actual_ready_rows']) and same(base[0]['final'],q[0]['final']) and same(base[1]['actual_rows'],q[1]['actual_rows']) and same(base[1]['final'],q[1]['final']) and same(base[2]['actual_direct_targets'],q[2]['actual_direct_targets']))
   ck(f'{arm}/{heading} original raw fragment order A/B exact across full30/full120/short',all(fragment_source(base[3],scope)==fragment_source(q[3],scope) for scope in ('full30','full120','short')))
   ck(f'{arm}/{heading} same required actual native phase inventory',raster['stock'].keys()==raster[arm].keys())
   pix[arm]={k:png(raster['stock'][k],raster[arm][k]) for k in raster['stock'] if k in raster[arm]}
   if arm=='negative':
    ck(f'{heading} strict original stock/negative pre-impact pixels and bytes',all(z['bytes_exact'] and z['pixels_exact'] for k,z in pix[arm].items() if k.startswith(('00','01','02'))))
    ck(f'{heading} strict original stock/negative impact and return pixels and bytes (legacy stochastic may remain RED; no normalization)',all(z['bytes_exact'] and z['pixels_exact'] for k,z in pix[arm].items() if not k.startswith(('00','01','02'))))
   else:ck(f'{heading} positive combined materially visible in actual READY and paired cue',pix[arm]['00-ready']['strong_pixels']>=5000 and any(z['strong_pixels']>=1500 for k,z in pix[arm].items() if k.startswith(('03','04'))))
  evidence[str(heading)]={'pixels':pix,'actual_visual':actual,'actual_direct_targets':base[2]['actual_direct_targets'],'full_score':base[2]['full_score']}
 ck('two real source headings genuinely distinct first target',min(evidence['0']['actual_direct_targets'],key=lambda t:evidence['0']['actual_direct_targets'][t]['relative_tick'])!=min(evidence['-25']['actual_direct_targets'],key=lambda t:evidence['-25']['actual_direct_targets'][t]['relative_tick']))
except Exception as e:errors.append(type(e).__name__+': '+str(e))
a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps({'checks':checks,'errors':errors,'alias_counts':dict(aliases),'evidence':evidence,'native_short_claim_only':True,'native_full_route_claim':False,'native_video_or_fps_claim':False,'editorial_accepted':False,'physical_gpu_claim':False,'public_release':False},indent=2)+'\n');print(json.dumps({'checks':checks,'errors':errors},indent=2));raise SystemExit(bool(errors))
