#!/usr/bin/env python3
import argparse,json,hashlib,struct
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('trace',type=Path);p.add_argument('--mode',choices=['legacy','scaled'],required=True);p.add_argument('--log',type=Path,required=True);p.add_argument('--frames',type=Path);a=p.parse_args();rows=[json.loads(l) for l in a.trace.read_text().splitlines()];text=a.log.read_text();assert 'SCRIPT ERROR:' not in text and 'FAIL ' not in text
source=[r['data'] for r in rows if r['event']=='dingle_source_wall_impact'];flecks=[r['data'] for r in rows if r['event']=='rubber_fleck_burst'];ledger=[r['data'] for r in rows if r['event']=='career_hit' and r['data']['target']=='rigid:dingle-source-wall'];assert len(source)==len(flecks)==len(ledger)==1
x=source[0];f=flecks[0];assert abs(x['solver_impulse_ns']-302.191741943359)<.001 and abs(f['impulse_ns']-x['solver_impulse_ns'])<1e-6 and f['position']==x['position'] and f['particles']==65 and f['visual_strength']>2.9 and f['visual_only'] and not x['physical_state_changed'];assert len([r for r in rows if r['event']=='impact_cinematic_enter' and r['data']['id']=='rigid:dingle-source-wall'])==1
v=f['rubber_fleck_presentation'];assert bool(v['legacy'])==(a.mode=='legacy');assert v['max_chip_length_m']>.11 if a.mode=='legacy' else v['max_chip_length_m']<.031
if a.frames:
 m=f['actual_bound_fleck_mesh'];assert m['actual_particle_count']==65 and m['visual_only'];assert m['type']=='BoxMesh' and m['actual_max_extent_m']>.11 if a.mode=='legacy' else m['type']=='ArrayMesh' and m['actual_max_extent_m']<.031
 frames=sorted((a.frames/'frames').glob('frame_*.png'));assert len(frames)==30 and len(set(hashlib.sha256(f.read_bytes()).digest() for f in frames))>=28
 for f0 in frames:assert struct.unpack('>II',f0.read_bytes()[16:24])==(1280,720)
 s=json.loads((a.frames/'frame-samples.json').read_text());assert len(s)==30 and sum(r['actual_orbit_active'] for r in s)>=20 and max(r['actual_body_xyz'][1] for r in s)>1.5
 print('PASS 30 real native consecutive 720p frames; actual bound particle geometry',json.dumps(m))
print('PASS actual unchanged source wall rebound and 65 hard-impact rubber particles, presentation only',json.dumps(v))
