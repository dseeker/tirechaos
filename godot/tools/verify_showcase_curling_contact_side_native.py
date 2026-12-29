#!/usr/bin/env python3
"""Exact next-version native capture, same physical route as clean headless."""
import argparse,hashlib,json,math,pathlib
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('native',type=pathlib.Path);p.add_argument('--headless-positive',required=True,type=pathlib.Path);a=p.parse_args();d=a.native;q=json.loads((d/'capture.json').read_text());h=json.loads(a.headless_positive.read_text())
assert q['source_commit']==h['source_commit']=='5d2bd918f4270afb64f2c724adaf7b6d992b057f' and q['source_availability']=='next_version_source_candidate' and q['release_tag']=='next-version-unassigned' and not q['public_media_eligible'] and not q['editorial_accepted'] and not q['staged'] and q['technical_gate_passed'] and not q['diagnostics']['errors']
assert q['renderer']=='forward_plus' and q['driver']=='vulkan' and 'llvmpipe' in q['adapter'].lower() and q['camera_type']=='contact-side'
assert q['actual_first_result']==h['actual_first_result'] and q['actual_second_result']==h['actual_second_result'] and q['initial']==h['initial']
r=q['rows'];w=q['frames'];assert len(r)==170 and len(w)==150 and r[-1]['source_state']==2 and all(x['source_state']==1 for x in r[:-1])
# Warmup uses actual paused rendering; physics tick counter can advance while
# source state is invariant. Compare all actual body/score/time rows exactly,
# and separately assert actual capture cadence and contiguous native steps.
def physical(rows):
 return [{**{k:x[k] for k in ('source_state','first_displacement_m','stone_separation_m','shot_clock','scores','time_scale')},**{s:{k:x[s][k] for k in ('id','pose','velocity','angular','speed_mps','frozen','visible')} for s in ('first','second')}} for x in rows]
assert physical(r)==physical(h['rows']) and physical(w)==physical(r[20:])
assert all(x['source_camera_choice']==3 and x['time_scale']==1 and x['actual_contact_side_initialized'] and x['actual_contact_pair_latched'] for x in w)
raw=d/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256'];trace=[json.loads(line) for line in raw.read_text().splitlines()];assert trace[0]['event']=='session_start' and trace[0]['data']['display_driver']!='headless' and trace[0]['data']['renderer']=='forward_plus' and trace[0]['data']['physics_hz']==120
# Match exact actual source event payloads, excluding only capture wallclock/
# global frame offsets and camera events; check actual event tick separately.
def events(path):
 return [{k:e[k] for k in ('event','trial','data')} for e in map(json.loads,path.read_text().splitlines()) if e['event'] not in ('camera_manual','session_start')]
assert events(raw)==events(a.headless_positive.parent/'runtime.jsonl')
actual_hits=[e for e in trace if e['event']=='rigid_contact' and {e['data']['body'],e['data']['other']}=={'Tire_01','Tire_02'}];assert len(actual_hits)==1;e=actual_hits[0];assert w[0]['physics_tick']<=e['physics_tick']<=w[-1]['physics_tick']
assert any(abs(x['physics_tick']-e['physics_tick'])<=1 and x['actual_source']=='RigidBody3D.body_entered' for x in q['actual_second_body_entered'])
b=min(range(len(w)),key=lambda j:abs(w[j]['physics_tick']-e['physics_tick']));assert 24<=b<=60
pair=lambda x:x['camera_height_m']>.12 and all(s['full'] and s['visible'] and not s['frozen'] and s['static_clear_rays']==2 and .065<=s['width_ratio']<=.80 and s['height_ratio']>=.025 for s in (x['first'],x['second']))
foreground=lambda x:max(x['first']['width_ratio'],x['second']['width_ratio'])>=.14 and pair(x)
pre=sum(pair(x) and x['second']['speed_mps']>1 and x['first_displacement_m']<.10 for x in w[:b]);hit=sum(pair(x) for x in w[b-5:b+12]);post=sum(pair(x) and x['first']['speed_mps']>.2 and x['first_displacement_m']>.10 for x in w[b:]);fg=sum(foreground(x) for x in w[b-12:b+25]);whole=sum(pair(x) for x in w);disp=max(x['first_displacement_m'] for x in w[b:]);peak=max(x['first']['speed_mps'] for x in w[b:]);gap=min(x['stone_separation_m'] for x in w[b-2:b+4]);assert pre>=12 and hit>=12 and post>=15 and fg>=12 and whole>=70 and disp>.25 and peak>.5 and gap<=q['initial']['radius']*2+.10
assert all(w[j+1]['physics_tick']-w[j]['physics_tick']==4 for j in range(149));seen=set()
for j,x in enumerate(w):
 f=d/f'frame_{j:04d}.png';assert x['index']==j and x['path']==f.name and x['actual_framebuffer']==[1280,720] and x['draw_calls']>0 and x['primitives']>0
 digest=hashlib.sha256(f.read_bytes()).hexdigest();assert digest==x['sha256'] and digest not in seen;seen.add(digest)
 with Image.open(f) as im:assert im.format=='PNG' and im.size==(1280,720);im.verify()
 with Image.open(f) as im:im.load()
c=q['diagnostics']['actual_capture_clock'];assert c['actual_physics_ticks']==600 and abs(c['actual_unscaled_total']-5)<.002 and len(c['frame_rows'])==150 and all(x['accepted'] for x in c['frame_rows'])
report={'source_commit':q['source_commit'],'availability':'next_version_source_candidate','native_technical_pass':True,'public_media_eligible':False,'editorial_accepted':False,'actual_contact':e,'actual_contact_frame':b,'precontact_pair_frames':pre,'impact_pair_frames':hit,'post_displaced_pair_frames':post,'foreground_contact_frames':fg,'whole_readable_pair_frames':whole,'actual_first_displacement_m':disp,'actual_first_peak_speed_mps':peak,'actual_contact_gap_m':gap,'actual_physics_rows_equal_to_headless':170,'actual_native_lens_active_frames':{k:v['active_frames'] for k,v in q['lens_effects'].items()},'actual_frame_count':len(seen)};(d/'independent-verification.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
