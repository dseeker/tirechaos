"""Real independent process ordinary verge contact comparison."""
import argparse,json,math
from pathlib import Path
MARK="SWISS SOURCE VERGE REAL ARM "
def read(p):
 text=Path(p).read_text()
 assert "FAIL " not in text and "SCRIPT ERROR" not in text and "SWISS SOURCE VERGE BEND QA " in text,p
 lines=[x for x in text.splitlines() if x.startswith(MARK)];assert len(lines)==1,p
 return json.loads(lines[0][len(MARK):])
ap=argparse.ArgumentParser()
ap.add_argument('--baseline',required=True);ap.add_argument('--candidate',required=True);ap.add_argument('--out',required=True)
a=ap.parse_args();b=read(a.baseline);c=read(a.candidate)
assert b['arm']=='baseline' and c['arm']=='candidate'
assert b['launch']==c['launch']=={'x':3623.0,'z':900.5,'heading':310.0,'speed':5.0}
assert b['initial_source_positions_sha']==c['initial_source_positions_sha'] and len(c['initial_source_positions_sha'])==64
assert len(b['rows'])==len(c['rows'])==180
if c.get('initial_density',{}).get('enabled'):
 assert c['initial_density']==b['initial_density'] and c['initial_density']['actual_near_extra_roots']>0 and c['initial_density']['max_extra_per_cell']<=160 and c['initial_density']['physical_colliders']==0
first=None;peak=[0.,0.,0.]
for i,(x,y) in enumerate(zip(b['rows'],c['rows']),1):
 ds=[math.dist(x[k],y[k]) for k in ('position','velocity','angular_velocity')]
 peak=[max(v,w) for v,w in zip(peak,ds)]
 if (x['tick']!=i or y['tick']!=i or max(ds)>.001 or any(x[k]!=y[k] for k in ('score','hits','contact','role','actual_physical_surface'))) and first is None:
  first={'tick':i,'baseline':x,'candidate':y,'deltas':ds}
assert c['bend']['no_contact_stamps']==0 and c['contact']['airborne_emissions']==0 and c['actual_affected_seats_peak']>0 and c['actual_recovering_marks_peak']>0
assert all(w['actual_contact'] and w['fx_positive_impulse_ns']>0 for w in c['witnesses'] if w['blade']['last_new_stamp'])
out={'physical_path_baseline_m':b['path_m'],'physical_path_candidate_m':c['path_m'],'score_baseline':b['score'],'score_candidate':c['score'],'max_position_delta_m':peak[0],'max_velocity_delta_mps':peak[1],'max_spin_delta_radps':peak[2],'first_difference':first,'actual_affected_source_seats':c['actual_affected_seats_peak'],'actual_recovering_marks':c['actual_recovering_marks_peak'],'candidate_contact':c['contact'],'candidate_bend':c['bend'],'initial_same_source_positions_sha':c['initial_source_positions_sha'],'method':'two genuinely independent Godot processes with identical prewarmed visual root field, actual public launch, reference press observer disabled only'}
Path(a.out).write_text(json.dumps(out,indent=2))
assert first is None and abs(b['path_m']-c['path_m'])<.001 and b['score']==c['score'] and b['hits']==c['hits'],'independent ordinary real Jolt route parity failed'
print('Swiss measured source verge actual independent process physical and visual-source proof passed: 180 actual ticks.')
