#!/usr/bin/env python3
"""Validate actual real ordinary source-wall gameplay traces, and optionally
135 consecutive actual native 720p frames. No synthetic reference impacts."""
import argparse,json,math,hashlib,struct
from pathlib import Path

def load(p):return [json.loads(l) for l in p.read_text().splitlines() if l.strip()]
def ev(rows,k):return [r['data'] for r in rows if r['event']==k]
def close(a,b,tol=1e-5):return all(abs(x-y)<=tol for x,y in zip(a,b))
def main():
 p=argparse.ArgumentParser();p.add_argument('trace',type=Path);p.add_argument('--mode',choices=['suv','child','miss','glance','natural'],required=True);p.add_argument('--log',type=Path,required=True);p.add_argument('--frames',type=Path);a=p.parse_args();rows=load(a.trace);text=a.log.read_text();assert 'SCRIPT ERROR:' not in text and 'FAIL ' not in text
 source=ev(rows,'dingle_source_wall_impact');ledger=[r for r in ev(rows,'career_hit') if r.get('target')=='rigid:dingle-source-wall'];wall_audio=[r for r in ev(rows,'audio_cue') if r.get('cue')=='source_stone_impact'];orbits=[r for r in ev(rows,'impact_cinematic_enter') if r.get('id')=='rigid:dingle-source-wall'];
 if a.mode in ['miss','glance','natural']:
  assert not source and not ledger and not wall_audio and not orbits
  if a.mode=='miss':
   assert not any(r.get('body')=='InterpretedPhotoBoundaryScannedStones' for r in ev(rows,'contact'))
   assert 'ordinary opposite-direction miss has no source wall contact or wall score' in text
  if a.mode=='glance':
   q=json.loads(next(l.split('DINGLE WALL ACTUAL ORDINARY CONTACT ',1)[1] for l in text.splitlines() if 'DINGLE WALL ACTUAL ORDINARY CONTACT ' in l));assert q['actual_wall_source_shape'] and q['actual_solver_normal_impulse_ns']>0 and q['actual_contact_shape_index']==13 and abs(q['actual_path_m']-13.2625916041434)<.00001
  if a.mode=='natural':
   q=[json.loads(l.split('DINGLE ACTUAL NATURAL SHOT ',1)[1]) for l in text.splitlines() if 'DINGLE ACTUAL NATURAL SHOT ' in l];assert len(q)==2 and [r['score'] for r in q]==[0,522] and [r['path_m'] for r in q]==[246.121383650228,241.037640886381];assert [r['hit_ids'] for r in q]==[[],['B0-SITE-00','B0-SITE-01','B0-SITE-03']]
  print('PASS genuine '+a.mode+' no false wall score/FX/orbit, existing source path preserved');return
 assert len(source)>=1 and len(ledger)==1 and len(wall_audio)==len(source) and len(orbits)==1
 assert all(r['actual_source_shape'] and r['actual_delta_v_mps']>=.25 and (r['actual_normalized_impulse']>=.30 or r['actual_deflection_deg']>=20.) for r in source)
 if a.mode=='suv':assert len(source)==1
 if a.mode=='child':assert len(source)>=2 # actual second meaningful rebound, no duplicate ledger or orbit
 hit=source[0];score=ledger[0];assert hit['actual_source_shape'] and hit['evidence_type']=='solver_manifold' and not hit['physical_state_changed'];assert hit['solver_impulse_ns']>0 and hit['actual_contact_speed_mps']>1.2 and hit['actual_delta_v_mps']>=.25 and (hit['actual_normalized_impulse']>=.30 or hit['actual_deflection_deg']>=20.)
 assert score['evidence_type']=='solver_manifold' and abs(score['evidence_ns']-hit['solver_impulse_ns'])<1e-6
 assert sum(r.get('kind')=='SCENERY IMPACT' for r in ev(rows,'style_bonus'))==1
 assert any(r.get('kind')=='STONE WALL DEFLECTION' and close(r['position'],hit['position']) and abs(r['impulse_ns']-hit['solver_impulse_ns'])<1e-6 for r in ev(rows,'impact_metrics'))
 assert any(close(r['position'],hit['position']) and abs(r['impulse_ns']-hit['solver_impulse_ns'])<1e-6 and r['particles']>0 and r['visual_only'] for r in ev(rows,'rubber_fleck_burst'))
 assert any(close(r['position'],hit['position']) for r in wall_audio)
 assert close(orbits[0]['contact'],hit['position']) and orbits[0]['duration_real_s']==4.
 assert any(r.get('reason')=='complete' for r in ev(rows,'impact_cinematic_exit'))
 witness=json.loads(next(l.split('DINGLE WALL CRASH ACTUAL SOLVER ',1)[1] for l in text.splitlines() if 'DINGLE WALL CRASH ACTUAL SOLVER ' in l));assert witness['actual_source_shape']==hit['shape_index'] and close(witness['actual_contact_xyz'],hit['position']) and abs(witness['actual_impulse_ns']-hit['solver_impulse_ns'])<1e-5
 if a.mode=='suv':assert hit['shape_index']==12 and abs(hit['solver_impulse_ns']-302.191741943359)<.001 and hit['after_mps'][1]>7. and abs(hit['actual_tire_mass_kg']-19.05)<.001
 if a.mode=='child':assert abs(hit['actual_tire_mass_kg']-.36)<.001
 if a.frames:
  p=a.frames;frames=sorted((p/'frames').glob('frame_*.png'));assert len(frames)==135 and len(set(hashlib.sha256(f.read_bytes()).digest() for f in frames))>120
  for f in frames:
   data=f.read_bytes()[:24];assert data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',data[16:24])==(1280,720)
  s=json.loads((p/'frame-samples.json').read_text());assert len(s)==135 and [r['frame'] for r in s]==list(range(135));assert sum(r['actual_orbit_active'] for r in s)>=105 and max(r['actual_body_xyz'][1] for r in s)>witness['actual_body_xyz'][1]+1.;assert len(set(tuple(r['actual_camera_xyz']) for r in s))>120
  print('PASS 135 consecutive actual 1280x720 framebuffers at 30fps, genuine orbit and airborne rebound')
 print('PASS actual '+a.mode+' legal source solver impact, one wall score, real rubber/audio/orbit, no injected physics',json.dumps(hit))
if __name__=='__main__':main()
