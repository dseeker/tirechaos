import json,pathlib,math,statistics,sys,argparse
p=argparse.ArgumentParser();p.add_argument('raw',type=pathlib.Path);p.add_argument('source');p.add_argument('--require-all',action='store_true');a=p.parse_args()
errors=[];reports={};raws={}
def req(v,n):
 if not v:errors.append(n)
def norm(a,b):return math.dist(a,b)
def active(r):return bool(r.get('active'))
def cpx(r):return 720*r['physical_cylinder_height_fraction']
def safe(r):
 return r.get('sphere_clear') and r.get('near_min_clearance_m',-1)>=.05 and r.get('physical_cylinder_framed') and r.get('sphere_envelope_framed') and r.get('ground_ray_hits',0)>=1 and r.get('los_clear')
for file in sorted(a.raw.glob('*/route.json')):
 x=json.loads(file.read_text());name=file.parent.name;raws[name]=x
 req(x['source']==a.source and x['failures']==0,name+' exact actual driver/source')
 req(x['arm']=='positive' and x['standoff_effective'],name+' same handheld/standoff base')
 rdy=x['ready_rows']; run=x['rows'];rr=x['ready'];initial=rr['initial_ready_sample'];settled=rr['actual_ready_sample']
 req(len(rdy)>=18 and len(run)>=30,name+' actual READY/launch samples')
 req(x['ready_effective']==(x['ready_arm']=='positive'),name+' actual option decision')
 if x.get('native'):
  req(x.get('renderer')=='forward_plus' and x.get('display')!='headless' and len(x.get('ready_native_captures',[]))==2 and len(x.get('captures',[]))>=3,name+' actual native READY + early launch original raster receipts')
  from PIL import Image
  for q in x.get('ready_native_captures',[])+x.get('captures',[]):
   image=Image.open(file.parent/q['file']);req(image.size==(1280,720),name+' exact 720p actual raster '+q['file'])
   if x['ready_arm']=='positive':req(safe(q),name+' actual original captured frame safety '+q['file'])
 report={'kind':x['kind'],'tire':x['tire_id'],'heading':x['heading'],'ready_arm':x['ready_arm'],'native':x.get('native',False),'ready_samples':len(rdy),'running_samples':len(run),'ready_safety':x['ready_frame_safety'],'running_safety':x['frame_safety'],'ready_eye_m':rr['eye_m'],'ready_distance_m':norm(rr['camera'],rr['position']),'ready_fov':settled.get('fov'),'score':x['score'],'state':x['state']}
 if x['ready_arm']=='positive':
  req(all(active(q) and safe(q) for q in rdy+[settled,initial]),name+' every sampled actual READY frame whole cylinder/sphere, ground, LOS and near')
  req(x['ready_frame_safety']['active_frames']>=50 and x['ready_frame_safety']['failures']==0,name+' actual READY every-frame camera collision/near safety')
  req(settled.get('ready_primed') and all(q.get('ready_primed') for q in rdy),name+' same rig primed throughout actual READY')
  req(all(q.get('ready_launch_hud_overlap_fraction',0)<.001 and q.get('ready_launch_hud_inside_viewport',False) for q in rdy+[settled]),name+' actual physical tire not under visible launch panel and controls inside viewport')
  req(.55<=rr['eye_m']<=.85,name+' actual same fixed physical eye at settled READY')
  req(all(q['director']['skate'].get('emergency_cuts',0)==0 for q in rdy+[settled]),name+' no READY camera emergency cuts')
  live=[q for q in run if active(q)]
  req(bool(live),name+' actual active Skate after release')
  if live:
   first=live[0];req(all(safe(q) for q in live),name+' actual running whole cylinder/sphere/ground/LOS and near')
   req(x['frame_safety']['failures']==0,x['kind']+' actual running camera every-frame safety '+name)
   req(all(q['director']['skate'].get('emergency_cuts',0)==0 for q in live),name+' no running emergency cuts')
   req(abs(first['fov']-settled['fov'])<=1.,name+' same wide physical glass through launch')
   req(cpx(first)>=.78*cpx(settled),name+' first actual launch tire retains >=78% READY projected physical cylinder')
   max_step=(first['tick']/x['physics_hz'])*(first['speed_mps']+8.)+.16
   req(norm(first['camera'],rr['camera'])<=max_step,name+' first actual camera handoff bounded by motion/lag, no wide reset')
   req(cpx(initial)>=.78*cpx(settled) if x['kind']=='career' and x['heading']==0 else True,name+' first ordinary default READY tire already readable')
   report.update({'first_launch_tick':first['tick'],'first_launch_eye_m':first['actual_eye_m'],'first_launch_camera_step_m':norm(first['camera'],rr['camera']),'first_launch_step_bound_m':max_step,'initial_ready_cylinder_px':cpx(initial),'settled_ready_cylinder_px':cpx(settled),'first_launch_cylinder_px':cpx(first),'ready_max_hud_overlap_fraction':max(q.get('ready_launch_hud_overlap_fraction',0) for q in rdy+[settled]),'ready_min_near_m':min(q['near_min_clearance_m'] for q in rdy+[settled]),'ready_max_frame_step_m':max(q['director']['skate'].get('camera_step_m',0) for q in rdy),'ready_max_angular_speed_deg_s':max(abs(q['director']['skate'].get('ready_angular_speed_deg_s',0)) for q in rdy),'running_min_near_m':min(q['near_min_clearance_m'] for q in live),'running_median_eye_m':statistics.median(q['actual_eye_m'] for q in live if q['tick']>=60),'running_cylinder_median_px':statistics.median(cpx(q) for q in live)})
 reports[name]=report
def same_physics(a,b):
 keys=('tick','tire','velocity','score','hits','state','time_scale')
 return len(a['rows'])==len(b['rows']) and all(all(x[k]==y[k] for k in keys) for x,y in zip(a['rows'],b['rows']))
def exact_camera(a,b):
 return a['ready']==b['ready'] and a['ready_rows']==b['ready_rows'] and a['rows']==b['rows']
by={}
for name,x in raws.items():by[(x['kind'],x['stage'],x['tire_id'],x['heading'],x.get('native',False),x['ready_arm'])]=(name,x)
for key,(name,x) in by.items():
 if key[-1]!='stock':continue
 neg=by.get(key[:-1]+('negative',));pos=by.get(key[:-1]+('positive',))
 if neg:
  nn,n=neg;req(exact_camera(x,n),name+' stock vs explicit-negative exact raw camera/READY physics')
  req(x['hit_ledger']==n['hit_ledger'] and x['save_after']==n['save_after'],name+' stock vs negative original raw ledger/save')
 if pos:
  pn,z=pos;req(same_physics(x,z),name+' camera-only positive exact sampled physical route')
  req(x['hit_ledger']==z['hit_ledger'] and x['save_after']==z['save_after'],name+' camera-only positive exact raw ledger/save')
 if a.require_all and not x.get('native'):req(bool(neg and pos),name+' expected exact control trios')
career=[v for v in reports.values() if v['kind']=='career' and v['ready_arm']=='positive']
catalog=[v for v in reports.values() if v['kind']=='free' and v['ready_arm']=='positive']
if a.require_all:
 req(len([v for v in reports.values() if v['native']])>=7,'seven actual native READY/launch raster witnesses')
 req({v['heading'] for v in career}.issuperset({-45,-25,-10,0,10,25,45}),'all seven actual career aim headings')
 req(len({v['tire'] for v in catalog})==15,'all15 physical catalog sizes actual legal Free Exploration')
 if catalog:
  req(max(v['ready_eye_m'] for v in catalog)-min(v['ready_eye_m'] for v in catalog)<=.12,'common fixed READY operator eye across actual catalog')
  small=next((v for v in catalog if v['tire']=='child_bike'),None);big=next((v for v in catalog if v['tire']=='ultra_mining_truck'),None)
  req(small and big and big.get('settled_ready_cylinder_px',0)/max(.01,small.get('settled_ready_cylinder_px',0))>=3,'actual giant READY visual size at same physical eye')
out={'source':a.source,'strict_pass':not errors,'errors':errors,'reports':reports,'editorial_camera_accepted':False,'physical_gpu_qualified':False}
(a.raw/'ready-operator-verification.json').write_text(json.dumps(out,indent=2));print(json.dumps(out,indent=2));sys.exit(0 if not errors else 1)
