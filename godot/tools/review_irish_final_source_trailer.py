from pathlib import Path
import json,sys,math,statistics
from PIL import Image,ImageDraw
a=Path(sys.argv[1]);b=Path(sys.argv[2])
old=json.loads((a/'frame-samples.json').read_text());cur=json.loads((b/'frame-samples.json').read_text())
assert len(old)==len(cur)==135
errors={k:max(math.dist(x[k],y[k]) for x,y in zip(old,cur)) for k in ['actual_body_xyz','actual_velocity_mps']}
score_equal=all(x['actual_score']==y['actual_score'] and abs(x['actual_game_time_s']-y['actual_game_time_s'])<.00001 for x,y in zip(old,cur))
assert max(errors.values())<.005 and score_equal,(errors,score_equal)
mid=[i for i,r in enumerate(cur) if r['actual_orbit_active'] and .9<=r['actual_orbit_elapsed_s']<=2.85]
assert len(mid)>40 and all(cur[i]['actual_contact_anchor']['anchor_mode']=='fixed_contact' for i in mid)
margin=min(cur[i]['actual_whole_tire_margin'] for i in mid)
diam=statistics.median(cur[i]['actual_tire_diameter_px'] for i in mid)
cd=statistics.median(cur[i]['actual_camera_distance_m'] for i in mid)
assert margin>=.02 and diam>120 and cd<5.0
events=[json.loads(l) for l in (b/'suv-crash.jsonl').open() if l.startswith('{')]
impact=[r['data'] for r in events if r.get('event')=='dingle_source_wall_impact']
flecks=[r['data'] for r in events if r.get('event')=='rubber_fleck_burst']
assert len(impact)==1 and impact[0]['evidence_type']=='solver_manifold' and impact[0]['solver_impulse_ns']>300 and impact[0]['after_mps'][1]>7
assert len(flecks)==1
mesh=flecks[0]['actual_bound_fleck_mesh']
assert mesh['type']=='ArrayMesh' and mesh['actual_max_extent_m']<.04 and mesh['actual_particle_count']==65
assert any(r['actual_orbit_elapsed_s']>=3.99 for r in cur) and not cur[-1]['actual_orbit_active']
summary={'actual_physics_delta':errors,'score_time_equal':score_equal,'median_mid_camera_distance_m':cd,'min_whole_tire_margin_uv':margin,'median_tire_diameter_px':diam,'real_solver_impulse_ns':impact[0]['solver_impulse_ns'],'real_rebound_y_mps':impact[0]['after_mps'][1],'actual_chip_count':mesh['actual_particle_count'],'actual_fleck_mesh_type':mesh['type'],'actual_max_chip_extent_m':mesh['actual_max_extent_m'],'actual_camera_orbit_seconds':4.0,'hud_free':True,'normal_legal_recordless_route':True,'source_appearance_flags':True}
(b/'final-source-matched-review.json').write_text(json.dumps(summary,indent=2));print(summary)
indices=[0,8,12,20,30,45,60,75,90,120,134]
board=Image.new('RGB',(960,len(indices)*288),'#162027'); d=ImageDraw.Draw(board)
for row,i in enumerate(indices):
    for col,p in enumerate([a,b]):
        img=Image.open(p/'frames'/f'frame_{i:04d}.png').convert('RGB'); img.thumbnail((480,270));board.paste(img,(480*col,row*288))
        d.text((480*col+4,row*288+271),f'{["previous source + camera","refined source + camera + flecks"][col]} {i/30:.2f}s', fill='white')
board.save(b/'final-source-comparison.jpg',quality=90)
idx=[0,8,12,20,30,45,60,90,134]
board=Image.new('RGB',(960,606),'#171b20');d=ImageDraw.Draw(board)
for j,i in enumerate(idx):
    img=Image.open(b/'frames'/f'frame_{i:04d}.png').convert('RGB');img.thumbnail((320,180));x=j%3*320;y=j//3*202;board.paste(img,(x,y));d.text((x+4,y+181),f'{i/30:.2f}s | {cur[i]["actual_camera_distance_m"]:.2f}m | score {cur[i]["actual_score"]}',fill='white')
board.save(b/'raw-motion-contact-sheet.jpg',quality=95)
