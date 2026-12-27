"""Real independent process ordinary Swiss source tread parity."""
import argparse,json,math
from pathlib import Path
MARK="SWISS SOURCE TREAD REAL ARM "
def read(p):
 text=Path(p).read_text()
 assert "FAIL " not in text and "SCRIPT ERROR" not in text and "SWISS SOURCE TREAD QA " in text,p
 lines=[x for x in text.splitlines() if x.startswith(MARK)];assert len(lines)==1,p
 return json.loads(lines[0][len(MARK):])
ap=argparse.ArgumentParser()
ap.add_argument('--baseline',required=True);ap.add_argument('--candidate',required=True);ap.add_argument('--out',required=True)
a=ap.parse_args();b=read(a.baseline);c=read(a.candidate)
assert b['arm']=='baseline' and c['arm']=='candidate'
assert b['launch']==c['launch'] and math.dist([b['launch']['x'],b['launch']['z']],[3618.6,893.0])<.001 and abs(b['launch']['heading']-313.3)<.001 and b['launch']['speed']==14.0
assert len(b['rows'])==len(c['rows'])==180
first=None;peak=[0.,0.,0.]
for i,(x,y) in enumerate(zip(b['rows'],c['rows']),1):
 ds=[math.dist(x[k],y[k]) for k in ('position','velocity','angular_velocity')]
 peak=[max(v,w) for v,w in zip(peak,ds)]
 if (x['tick']!=i or y['tick']!=i or max(ds)>.001 or any(x[k]!=y[k] for k in ('score','hits','contact','role','actual_physical_surface'))) and first is None:
  first={'tick':i,'baseline':x,'candidate':y,'deltas':ds}
track=c['track'];assert b['track']['stamps']==0 and track['stamps']>0 and track['continuous_stamps']>0 and track['single_contact_stamps']>0
assert b['track']['raster_written_pixels']==0 and track['raster_written_pixels']>0 and track['integrated_source_compaction'] and track['raster_geometry_count']==0 and track['raster_atlas_bytes']==524288 and track['raster_texel_m']==.03125 and track['resident_stamps']<=256 and track['batches']<=8
assert track['physical_colliders']==0 and track['visual_only'] and track['bridged_airborne_gaps']==0 and c['bad_airborne_marks']==0
assert abs(track['tread_width_min_m']-c['actual_tread_width_m'])<1e-6 and abs(track['tread_width_max_m']-c['actual_tread_width_m'])<1e-6
assert track['max_visual_seat_offset_m']<=.0101 and track['max_visual_batches']==8
assert all(w['actual_contact'] and w['positive_impulse_ns']>0 for w in c['witnesses'])
out={'physical_path_baseline_m':b['path_m'],'physical_path_candidate_m':c['path_m'],'score_baseline':b['score'],'score_candidate':c['score'],'max_position_delta_m':peak[0],'max_velocity_delta_mps':peak[1],'max_spin_delta_radps':peak[2],'first_difference':first,'candidate_track':track,'actual_tread_width_m':c['actual_tread_width_m'],'source_contact':c['source_contact'],'method':'two independently initialized Godot processes with identical source track setup and genuine ordinary release, reference observer disabled only'}
Path(a.out).write_text(json.dumps(out,indent=2))
assert first is None and abs(b['path_m']-c['path_m'])<.001 and b['score']==c['score'] and b['hits']==c['hits'],'independent ordinary real Jolt route parity failed'
print('Swiss source actual contact tread independent physical and source-width proof passed: 180 real ticks.')
