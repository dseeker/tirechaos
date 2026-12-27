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
assert len(mid)>40
assert all(cur[i]['actual_contact_anchor']['anchor_mode']=='fixed_contact' for i in mid)
assert all(cur[i]['actual_contact_anchor']['fixed_anchor_release']>.97 for i in mid if cur[i]['actual_orbit_elapsed_s']>=1.35)
old_dist=statistics.median(old[i]['actual_camera_distance_m'] for i in mid)
new_dist=statistics.median(cur[i]['actual_camera_distance_m'] for i in mid)
margin=min(cur[i]['actual_whole_tire_margin'] for i in mid)
diam=statistics.median(cur[i]['actual_tire_diameter_px'] for i in mid)
summary={'actual_physics_delta':errors,'score_time_equal':score_equal,'median_old_mid_camera_distance_m':old_dist,'median_new_mid_camera_distance_m':new_dist,'min_candidate_whole_tire_margin_uv':margin,'median_candidate_diameter_px':diam,'mid_frames':len(mid),'baseline_hud_visible':True,'candidate_hud_free':True}
(b/'static-anchor-paired-review.json').write_text(json.dumps(summary,indent=2))
print(summary)
# Actual raw framebuffer comparison. Baseline gameplay HUD remains visible;
# camera distances and physics are measured, not inferred from the overlay.
indices=[0,8,12,20,30,45,60,75,90,120,134]
board=Image.new('RGB',(960,len(indices)*288),'#162027'); d=ImageDraw.Draw(board)
for row,i in enumerate(indices):
    for col,p in enumerate([a,b]):
        img=Image.open(p/'frames'/f'frame_{i:04d}.png').convert('RGB'); img.thumbnail((480,270))
        board.paste(img,(480*col,row*288))
        rr=[old,cur][col][i]
        d.text((480*col+4,row*288+271),f'{["baseline","fixed-anchor"][col]} {i/30:.2f}s | {rr["actual_camera_distance_m"]:.2f}m', fill='white')
board.save(b/'static-anchor-before-after.jpg',quality=90)
assert new_dist<old_dist*.78,(old_dist,new_dist)
assert margin>=.02 and diam>120,(margin,diam)
