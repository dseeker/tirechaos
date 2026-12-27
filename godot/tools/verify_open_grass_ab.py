#!/usr/bin/env python3
import argparse,json,pathlib,struct
p=argparse.ArgumentParser();p.add_argument('--review',type=pathlib.Path,required=True);p.add_argument('--native',action='store_true');a=p.parse_args()
def result(arm):
 pre='OPEN GRASS RESULT '
 return [json.loads(l[len(pre):]) for l in (a.review/arm/'run.log').read_text().splitlines() if l.startswith(pre)][-1]
old,new=(result(n) for n in ('baseline','candidate'))
assert not old['candidate'] and new['candidate'] and old['fails']==new['fails']==0
for k in ('stage','route','tire_id','spec_width_m','mass_kg','trace','contact_ticks','no_contact_ticks'):
 assert old[k]==new[k],(k,old[k],new[k])
assert new['source']['upstream']=='b68e4cc9bc8465e8f5e96a14c892b2fa7aeeb094'
assert new['source']['trail']['cell_m']==.03125 and new['source']['trail']['stamps']>0
assert new['unexpected_stamps']==0 and new['source']['trail']['airborne_writes']==0
assert new['mark']['page_present'] and new['mark']['mid_amount']<new['mark']['stored']
assert old['mark']['point']==new['mark']['point'] and old['mark']['tick']==new['mark']['tick']
assert new['source']['trail']['last']['width_m']>0 and new['source']['trail']['last']['center_delta_m']>0
if a.native:
 assert new['diagnostic_camera']==old['diagnostic_camera'] and new['diagnostic_camera']
 assert new['mark']['native_texture_amount']>.075
 assert new['support_error_m']<.002 and new['roots_checked']>30
 assert new['common_near_added']==new['common_near_removed']==new['common_near_lod_changed']==0
 assert any(s['actual_skate'] for s in new['samples'])
 for arm in ('baseline','candidate'):
  imgs=list((a.review/arm/'frames').glob('*.png'));assert len(imgs)>=5
  for f in imgs:assert struct.unpack('>II',f.read_bytes()[16:24])==(1280,720)
report={"stage":new['stage'],"tire_id":new['tire_id'],"width_m":new['spec_width_m'],"mass_kg":new['mass_kg'],"exact_physics":True,"native":a.native,"source":new['source'],"mark":new['mark'],"roots_checked":new['roots_checked'],"support_error_m":new['support_error_m'],"common_added":new['common_near_added'],"common_removed":new['common_near_removed'],"common_lod_changed":new['common_near_lod_changed']}
(a.review/'ab-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
