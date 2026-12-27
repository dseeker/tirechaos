#!/usr/bin/env python3
"""Compare actual ordinary-play A/B physical regressions and matched camera evidence."""
import argparse,json,math,pathlib,struct

def records(path,prefix):
 return [json.loads(line[len(prefix):]) for line in path.read_text().splitlines() if line.startswith(prefix)]
def distance(a,b):return math.dist(a,b)
def main():
 p=argparse.ArgumentParser();p.add_argument('--review',type=pathlib.Path,required=True);p.add_argument('--native',action='store_true');args=p.parse_args()
 a,b=(records(args.review/arm/'run.log','SWISS CRATE RESULT ')[-1] for arm in ('baseline','candidate'))
 assert not a['candidate'] and b['candidate']
 assert a['spec']==b['spec'],(a['spec'],b['spec'])
 assert a['score']==b['score']==590 and a['target_hits']==b['target_hits']==['SWISS-TARGET-4292']
 assert a['debris_count']==0 and b['debris_count']==8 and b['debris_ground_pieces']==8 and b['debris_ground_impulse_ns']>0
 fields=['solver','body_hit','body_final','body_displacement_m','score','path_m','target_hits','trace']
 exact={k:a[k]==b[k] for k in fields}
 if not args.native:
  assert all(exact.values()),exact
 else:
  # Native hosted software render timings can slightly change when asynchronous
  # source terrain commits. Never alter the route or body to align screenshots.
  # Exact headless state is independently required; native checks actual same
  # scored contact and confirms the live camera/physical scene remains coherent.
  assert a['source_visual'] is False and b['source_visual'] is True
  assert abs(a['solver']['impulse_ns']-b['solver']['impulse_ns'])<1.6,(a['solver'],b['solver'])
  assert distance(a['solver']['point'],b['solver']['point'])<.15,(a['solver'],b['solver'])
  assert abs(a['body_displacement_m']-b['body_displacement_m'])<.12,(a['body_displacement_m'],b['body_displacement_m'])
  assert distance(a['body_hit']['position'],b['body_hit']['position'])<.15
  assert distance(a['body_final']['position'],b['body_final']['position'])<.18
  assert abs(a['path_m']-b['path_m'])<1.5
  for arm in ('baseline','candidate'):
   path=args.review/arm
   assert len(records(path/'run.log','SWISS CRATE FRAME '))>=4
   actual=records(path/'run.log','SWISS CRATE MATCHED CAMERA ');assert len(actual)==2 and all(r['diagnostic_only'] for r in actual)
   imgs=list((path/'frames').glob('*.png'));assert len(imgs)==6,imgs
   for img in imgs:
    raw=img.read_bytes();assert struct.unpack('>II',raw[16:24])==(1280,720),img
  aa,bb=(records(args.review/arm/'run.log','SWISS CRATE MATCHED CAMERA ') for arm in ('baseline','candidate'))
  for x,y in zip(aa,bb):
   assert all(x[k]==y[k] for k in ['name','pose','fov','focal_mm','focus_m','shutter','aperture']), (x,y)
 report={'physical_fields_exact':exact,'actual_solver_impulses_ns':[a['solver']['impulse_ns'],b['solver']['impulse_ns']],'actual_body_displacement_m':[a['body_displacement_m'],b['body_displacement_m']],'actual_path_m':[a['path_m'],b['path_m']],'actual_debris_ground_contacts':sum(x['ground_contacts'] for x in b['debris']),'actual_debris_ground_impulse_ns':b['debris_ground_impulse_ns'],'actual_debris_total_mass_kg':sum(x['mass'] for x in b['debris']),'native':args.native}
 print('SWISS CRATE A/B',json.dumps(report,indent=2));(args.review/'ab-report.json').write_text(json.dumps(report,indent=2))
if __name__=='__main__':main()
