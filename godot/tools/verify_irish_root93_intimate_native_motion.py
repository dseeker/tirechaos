import json,pathlib,hashlib,statistics,subprocess,sys,math
from PIL import Image,ImageDraw,ImageFont
d=pathlib.Path(sys.argv[1]); expected=sys.argv[2]; x=json.loads((d/'capture.json').read_text()); rows=x['rows'];w,h,fps=x['width'],x['height'],x['requested_encoded_fps']; n=x['frames']; size=w*h*3; raw=d/'actual-frames.rgb';errors=[]
def req(test,label):
 if not test:errors.append(label)
req(x['source']==expected and x['display']!='headless' and x['renderer']=='forward_plus','exact actual native source / renderer')
req(x['clock_feature_effective'] is False and x.get('fixed_space_feature_effective') is True and x.get('fixed_camera_feature_effective') is True and x.get('ready_operator_effective') is True and x.get('close_pair_feature_requested') is True,'old clock OFF, actual fixed-space + fixed owner + READY + close pair ON')
heading=x['heading_deg']; timeline=x['timeline']; start=x['capture_start']; total=x['timeline_count']
req(heading in (0,25) and start==(180 if heading==25 else 0) and total==start+120,'predeclared legal native capture window')
req(len(timeline)==total and all(r['timeline_index']==i for i,r in enumerate(timeline)) and all(a['process_id']<b['process_id'] for a,b in zip(timeline,timeline[1:])),'complete actual chronological render telemetry including uncaptured lead in')
req((w,h,fps,n)==(1280,720,30,120) and raw.stat().st_size==size*n,'exact 120 native 720p raw frames')
req(len(rows)==n and all(r['frame_index']==i for i,r in enumerate(rows)),'ordered frame receipts')
req(all(a['process_id']<b['process_id'] and a['wall_usec']<b['wall_usec'] and a['tick']<=b['tick'] for a,b in zip(rows,rows[1:])),'increasing actual native render/time/tick identities')
imp=[r for r in rows if r['actual_impact'].get('active') and r['actual_impact'].get('first_career_contact')]
all_imp=[r for r in timeline if r['actual_impact'].get('active')]
all_skate=[r for r in timeline if r['active']]
skate=[r for r in rows if r['active']]
req(all(r['time_scale']==1.0 and r['actual_proxy_current'] and not r['actual_owner_current'] for r in timeline),'complete real route has one render-only camera, global scale unchanged')
req(all(r['sphere_clear'] and r['near_min_clearance_m']>=.05 and r['physical_cylinder_framed'] and r['ground_ray_hits']>=1 and r['los_clear'] for r in all_skate),'every actual active skate render throughout route is ground / cylinder / LOS / sphere / near safe')
req(len(skate)>=60 if heading==25 else len(skate)>=1,'genuine photographed handheld follow')
if heading==0:
 req(45<=len(imp)<=54,'actual 1.65s first impact needs 45..54 genuine 30fps rendered frames')
 req(all(r['time_scale']==1.0 for r in rows),'actual fixed-step global Engine.time_scale unchanged')
 req(all(b['fixed_space_active_step']>=a['fixed_space_active_step'] and b['fixed_space_skipped_steps']>=a['fixed_space_skipped_steps'] for a,b in zip(rows,rows[1:])),'actual active/skipped solver counters are monotonic')
 req(bool(imp) and imp[-1]['fixed_space_skipped_steps']>imp[0]['fixed_space_skipped_steps'] and x.get('fixed_space_skipped_steps',0)>0,'actual first impact withheld real solver steps')
 req(bool(imp) and any(r['frame_index']<imp[0]['frame_index'] for r in skate) and any(r['frame_index']>imp[-1]['frame_index'] for r in skate),'actual Skate before and after first cinematic')
 req(bool(imp) and all(imp[0]['actual_impact']['id']==r['actual_impact']['id'] for r in imp),'one actual original first impact target')
 phase=[r['actual_impact']['elapsed_real_s']/r['actual_impact']['duration_real_s'] for r in imp]
 req(bool(phase) and all(any(lo<=p<hi for p in phase) for lo,hi in [(0,.33),(.33,.67),(.67,1.001)]),'actual early/mid/late first-cue frames')
 req(all(r['sphere_clear'] and r['near_min_clearance_m']>=.05 and r['physical_cylinder_framed'] and r['ground_ray_hits']>=1 and r['los_clear'] for r in skate),'strict Skate whole tire / ground / LOS / near-camera safety')
 paired=[r for r in imp if r.get('actual_pair_required') is True]
 handoff=[r for r in imp if r.get('actual_pair_required') is False]
 req(all(r.get('actual_proxy_current') and not r.get('actual_owner_current') for r in rows),'actual current render-only Camera3D throughout, no dual current owner')
 req(bool(imp) and all(r['physical_cylinder_framed'] and r['near_min_clearance_m']>=.05 and r['sphere_clear'] and r['ground_ray_hits']>=1 and r['los_clear'] for r in imp),'actual cinematic rendered whole tire/ground/LOS and near-camera safety')
 req(len(paired)>=8 and all(r['actual_render_target_mesh_points']>=8 and r['actual_render_whole_target'] and r['physical_cylinder_framed'] for r in paired),'at least 8 genuine actual visible close-pair frames, real full target mesh enclosure and tire')
 req(bool(handoff) and bool(paired) and paired[0]['frame_index']==imp[0]['frame_index'] and paired[-1]['frame_index']+1==handoff[0]['frame_index'] and all(r['frame_index']>paired[-1]['frame_index'] and bool(r['actual_pair_release_reason']) for r in handoff),'single explicit pair-to-tire handoff before any false required-pair raster; never reacquire')
 req(bool(paired) and statistics.median(r['physical_cylinder_height_fraction']*h for r in paired)>=100.,'actual median paired tire at least100 physical pixels')
 req(bool(handoff) and min(r['physical_cylinder_height_fraction']*h for r in handoff)>=70.,'actual explicit tire-only handoff remains readable >=70 physical pixels')
 req(bool(handoff) and .45<=handoff[-1]['actual_eye_m']<=1.2 and abs(handoff[-1]['fov']-67.38)<=8.,'actual handoff ends same low grounded wide operator')
else:
 paired=[];handoff=[];phase=[]
 req(bool(all_imp) and any(r['timeline_index']<all_imp[0]['timeline_index'] for r in all_skate) and any(r['timeline_index']>all_imp[-1]['timeline_index'] for r in all_skate),'actual legacy cue and actual Skate return observed in complete alternate route')
 req(bool(skate) and skate[-1]['active'] and .45<=skate[-1]['actual_eye_m']<=1.2,'actual final camera remains physically low')
 moves=[]
 for a,b in zip(skate,skate[1:]):
  if b['timeline_index']!=a['timeline_index']+1:continue
  dist=math.dist(a['camera'],b['camera']); tire=math.dist(a['tire'],b['tire'])
  moves.append((dist,tire))
 req(bool(moves) and max(a for a,b in moves)<.65,'no abrupt adjacent native handheld step')
 stale=longest=0
 for a,b in moves:
  stale=stale+1 if a<.0005 and b>.005 else 0;longest=max(longest,stale)
 req(longest<6,'no actual stationary operator >.2s while tire moves')
req(all(r['physical_cylinder_framed'] and r['ground_ray_hits']>=1 for r in [x['ready']['actual_sample']]),'actual same READY render proxy whole tire and lower ground')
hashes=[];img_by_index={};sel={}
if imp:
 for label,i in [('launch',0),('before-impact',max(0,imp[0]['frame_index']-1)),('impact-early',min(imp,key=lambda r:abs(r['actual_impact']['elapsed_real_s']/r['actual_impact']['duration_real_s']-.2))['frame_index']),('impact-mid',min(imp,key=lambda r:abs(r['actual_impact']['elapsed_real_s']/r['actual_impact']['duration_real_s']-.5))['frame_index']),('impact-late',min(imp,key=lambda r:abs(r['actual_impact']['elapsed_real_s']/r['actual_impact']['duration_real_s']-.8))['frame_index']),('return',next((r['frame_index'] for r in skate if r['frame_index']>imp[-1]['frame_index']),n-1)),('settled',n-1)]:sel[label]=i
else:sel={'alternate-window-start':0,'near-return':next((r['frame_index'] for r in skate),0),'running-1':n//3,'running-2':2*n//3,'settled':n-1}
with raw.open('rb') as f:
 for i in range(n):
  b=f.read(size);req(len(b)==size,'actual raw frame count');hashes.append(hashlib.sha256(b).hexdigest())
  if i in sel.values():img_by_index[i]=Image.frombytes('RGB',(w,h),b)
req(len(set(hashes))==n,'unique actual raster frame hashes, no interpolation or repeats')
# Losslessly retain raw actual pixels in a compact FFV1 artifact; verify a
# reverse decode of each original frame against the raw source hash.
lossless=d/'actual-native-raw-ffv1.mkv'
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','rawvideo','-pixel_format','rgb24','-video_size',f'{w}x{h}','-framerate',str(fps),'-i',str(raw),'-c:v','ffv1','-level','3','-pix_fmt','bgr0','-threads','4',str(lossless)],check=True)
decoded=subprocess.Popen(['ffmpeg','-hide_banner','-loglevel','error','-i',str(lossless),'-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
decoded_hashes=[]
for i in range(n):
 b=decoded.stdout.read(size)
 if len(b)!=size:break
 decoded_hashes.append(hashlib.sha256(b).hexdigest())
extra=decoded.stdout.read(1);decoded.stdout.close();code=decoded.wait()
lossless_exact=(code==0 and not extra and decoded_hashes==hashes)
req(lossless_exact,'lossless pixel archive reversible to every original RGB frame')

wall_deltas=[(b['wall_usec']-a['wall_usec'])/1e6 for a,b in zip(rows,rows[1:])]
actual_wall=(rows[-1]['wall_usec']-rows[0]['wall_usec'])/1e6; ratio=actual_wall/(n/fps)
cadence_review=abs(ratio-1)<=.10
# Encoded frame cadence is not claimed to be true wall time unless measured.
# Every input frame is genuine and exactly once; no frame interpolation/duplication.
out=d/'actual-native-720p30.mp4'
subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','rawvideo','-pixel_format','rgb24','-video_size',f'{w}x{h}','-framerate',str(fps),'-i',str(raw),'-c:v','libx264','-preset','fast','-crf','18','-pix_fmt','yuv420p','-movflags','+faststart',str(out)],check=True)
probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-count_frames','-show_streams','-of','json',str(out)]))['streams'][0]
req(int(probe['nb_read_frames'])==n and probe['r_frame_rate']=='30/1' and int(probe['width'])==w and int(probe['height'])==h,'encoded exactly 120 actual 720p30 frames')
bw,bh=512,288; head=55;label=28; board=Image.new('RGB',(bw*2,head+math.ceil(len(sel)/2)*(bh+label)),(18,21,24));draw=ImageDraw.Draw(board)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',18);small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',14)
draw.text((10,7),f'Actual native +{heading}° career review • {expected[:8]} • software Vulkan',font=font,fill='white')
draw.text((10,31),f'{n} actual unique renders / {n/fps:.2f}s encoded | wall {actual_wall:.2f}s (ratio {ratio:.2f}) | no timing equivalence claim',font=small,fill='#d5dadf')
for j,(name,i) in enumerate(sel.items()):
 xx=(j%2)*bw;yy=head+(j//2)*(bh+label);board.paste(img_by_index[i].resize((bw,bh),Image.Resampling.LANCZOS),(xx,yy));r=rows[i]
 draw.text((xx+6,yy+bh+5),f'{name} | frame {i} | tick {r["tick"]} | {r["speed_mps"]*3.6:.1f} km/h',font=small,fill='white')
board.save(d/'actual-native-motion-board.jpg',quality=92)
report={'source':expected,'heading_deg':heading,'capture_timeline_start':start,'full_timeline_frames':len(timeline),'actual_median_skate_tire_px':statistics.median(r['physical_cylinder_height_fraction']*h for r in skate) if skate else None,'actual_median_skate_eye_m':statistics.median(r['actual_eye_m'] for r in skate) if skate else None,'actual_skate_eye_range_m':[min(r['actual_eye_m'] for r in skate),max(r['actual_eye_m'] for r in skate)] if skate else [],'actual_skate_ground_range':[min(r['ground_ray_hits'] for r in skate),max(r['ground_ray_hits'] for r in skate)] if skate else [],'strict_capture_pass':not errors and x['failures']==0,'errors':errors,'driver_failures':x['failures'],'frames':n,'unique_raster_frames':len(set(hashes)),'encoded_width':w,'encoded_height':h,'encoded_fps':fps,'encoded_duration_s':float(probe['duration']),'actual_wall_s':actual_wall,'wall_to_encoded_duration_ratio':ratio,'wall_cadence_within_10pct':cadence_review,'actual_median_render_interval_s':statistics.median(wall_deltas),'actual_max_render_interval_s':max(wall_deltas),'actual_median_readback_ms':statistics.median(r['readback_usec'] for r in rows)/1000,'actual_first_impact_frames':len(imp),'actual_required_pair_frames':len(paired),'actual_tire_only_handoff_frames':len(handoff),'actual_pair_target_whole_frames':sum(r.get('actual_render_whole_target',False) for r in paired),'actual_paired_median_tire_px':statistics.median(r['physical_cylinder_height_fraction']*h for r in paired) if paired else None,'actual_handoff_min_tire_px':min((r['physical_cylinder_height_fraction']*h for r in handoff),default=None),'actual_pair_release_reason':handoff[0]['actual_pair_release_reason'] if handoff else None,'encoded_actual_first_impact_duration_s':len(imp)/fps,'actual_fixed_space_skipped_steps':x.get('fixed_space_skipped_steps'),'actual_global_time_scale_unchanged':all(r['time_scale']==1.0 for r in rows),'actual_impact_phase_range':[min(phase),max(phase)] if phase else [],'first_impact_actual_target':imp[0]['actual_impact']['id'] if imp else None,'impact_center_pair_fraction':sum(bool(r['actual_impact'].get('both_framed')) for r in imp)/len(imp) if imp else 0,'active_skate_frames':len(skate),'ground_ray_fraction':sum(r['ground_ray_hits']>=1 for r in skate)/len(skate) if skate else 0,'whole_skate_fraction':sum(r['physical_cylinder_framed'] for r in skate)/len(skate) if skate else 0,'minimum_skate_near_m':min((r['near_min_clearance_m'] for r in skate),default=None),'board_indexes':sel,'frame_sha256':hashes,'lossless_raw_exact':lossless_exact,'lossless_raw_archive_sha256':hashlib.sha256(lossless.read_bytes()).hexdigest(),'mp4_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'editorial_accepted':False,'same_physics_across_render_cadence_claim':False,'physical_user_gpu_qualified':False}
(d/'verification.json').write_text(json.dumps(report,indent=2)); print(json.dumps({k:v for k,v in report.items() if k!='frame_sha256'},indent=2))
sys.exit(0 if report['strict_capture_pass'] else 1)
