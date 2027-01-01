#!/usr/bin/env python3
"""Actual native dry relief source and unchanged protected materials/game."""
import json,sys,pathlib,statistics,importlib.util,hashlib
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]);errors=[];out={};arms=('stock','positive','negative')
def ck(ok,msg):
 if not ok:errors.append(str(msg))
def mad(a,b):
 return sum(ImageStat.Stat(ImageChops.difference(a,b)).mean)/3
def delta_summary(a,b):
 d=ImageChops.difference(a,b);stats=ImageStat.Stat(d);hist=d.histogram();count=a.width*a.height*3;cum=0
 for value in range(256):
  cum+=sum(hist[c*256+value] for c in range(3))
  if cum>=.99*count:return {'MAD':sum(stats.mean)/3,'p99':value}
 return {'MAD':sum(stats.mean)/3,'p99':255}
rows={a:json.loads((root/a/'views.json').read_text()) for a in arms}
for a,r in rows.items():
 ck(r['renderer']=='forward_plus' and r['actual_relief']==(a=='positive') and r['score']==0 and r['hits']==0 and r['save_absent'] and r['initial']==r['final'],a+' actual source and no game/ledger change')
 ck(r['actual_shader']==('res://shaders/irish_field_wetbed_relief.gdshader' if a=='positive' else 'res://shaders/irish_field_wetbed.gdshader'),a+' actual exact shader selection')
 ck(len(r['views'])==11,a+' all actual camera frames')
 ck(all(hashlib.sha256((root/a/(v['name']+'.png')).read_bytes()).hexdigest()==v['sha256'] for v in r['views']),a+' exact recorded native PNG bytes')
 for k in ('physical','atlas_sha','metric_scale','grazed','grazed_actual_field','dense','dense_actual_field','dirt','wet','initial','final'):ck(r[k]==rows['stock'][k],a+' exact '+k)
for i in range(len(rows['stock']['views'])):
 v=[rows[a]['views'][i] for a in arms]
 ck(all({k:y for k,y in x.items() if k!='sha256'}=={k:y for k,y in v[0].items() if k!='sha256'} for x in v),'actual exact camera pose '+v[0]['name'])
 name=v[0]['name'];ims={a:Image.open(root/a/(name+'.png')).convert('RGB') for a in arms}
 ck(ImageChops.difference(ims['stock'],ims['negative']).getbbox() is None,'stock explicit negative actual exact '+name)
 out[name]=delta_summary(ims['stock'],ims['positive'])
 if name in ('03-grazed-close','07-dense-close'):
  crop=(0,ims['stock'].height//2,ims['stock'].width,ims['stock'].height)
  out[name]['foreground']=delta_summary(ims['stock'].crop(crop),ims['positive'].crop(crop))
  ck(out[name]['foreground']['MAD']>.2,'actual close source relief visible '+name)
 if name in ('09-dry-dirt-protected','10-far-no-relief','11-wet-bed-protected'):
  ck(out[name]['MAD']<=.01 and out[name]['p99']<=1,'protected actual non-grass/wet/far material unchanged '+name)
# Same camera after real 18/36 cm inspection translations; this is a
# native software-raster stability signal, not a physical GPU FPS claim.
temporal={}
for a in arms:
 aa=Image.open(root/a/'03-grazed-close.png').convert('RGB');bb=Image.open(root/a/'06-grazed-return.png').convert('RGB')
 crop=(aa.width//5,aa.height//2,4*aa.width//5,aa.height)
 temporal[a]=delta_summary(aa.crop(crop),bb.crop(crop))
ck(temporal['positive']['MAD']<=temporal['stock']['MAD']+.15 and temporal['positive']['p99']<=temporal['stock']['p99']+1,'actual return pose no excess temporal source shimmer')
# Fixed120 real first-career route, same original strict reader.
spec=importlib.util.spec_from_file_location('original_first_run_verifier',pathlib.Path(__file__).with_name('verify_irish_first_run.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
route_reports={};raw={};source_receipts={}
for a in arms:
 p=root/'source'/a/'run.log';r=json.loads(next(l.split(' ',1)[1]for l in p.read_text().splitlines()if l.startswith('IRISH_TURF_RELIEF_ACTUAL_SOURCE ')));source_receipts[a]=r
 ck(r['active']==(a=='positive') and r['failure_count']==0 and r['score']==0 and r['hits']==0,a+' actual independent source receipt')
 ck(r['shader']==rows[a]['actual_shader'],a+' exact actual source shader')
 for k in ('geometry','atlas','score','hits','metric_scale','tire'):ck(r[k]==source_receipts['stock'][k],a+' independent actual source parity '+k)
for arm in arms:
 p=root/'route'/arm/'h0';r=mod.read_arm(root/'route'/arm,0)
 ck(r['duration_solver_s']==10 and len(r['physical_hit_ids'])>=2 and r['physical_hit_times_s'][0]<=2.5 and r['max_heading_change_deg']>=8 and r['first_cinematic']['actual_cue'] and r['first_cinematic']['actual_same_tick_material_fx'] and r['first_cinematic']['paired_samples']>=3 and r['first_cinematic']['camera_span_m']>=.5 and r['first_cinematic']['completed_return'],arm+' actual original route strict gameplay')
 raw[arm]=json.loads(next(l.split(' ',1)[1]for l in (p/'run.log').read_text().splitlines()if l.startswith('IRISH_FIRST_RUN_ROUTE ')));route_reports[arm]=r
 for k in ('ledger','score','save_after'):ck(raw[arm][k]==raw['stock'][k],arm+' actual route exact '+k)
 ck(raw[arm]['save_after']=='absent',arm+' actual route no career save')
 ck(len(raw[arm]['observations'])==len(raw['stock']['observations']) and all(all(x[k]==y[k]for k in ['step','position','velocity','speed_mps','score','hit_count','state','game_s','scale'])for x,y in zip(raw[arm]['observations'],raw['stock']['observations'])),arm+' exact actual fixed120 route')
print(json.dumps({'strict_source_raster_pass':not errors,'errors':errors,'actual_raster':out,'actual_return_pose':temporal,'actual_routes':route_reports,'actual_source_receipts':source_receipts,'actual_dry_sites':{k:rows['positive'][k] for k in ('grazed','grazed_actual_field','dense','dense_actual_field','dirt','wet')},'editorial_pass':False,'physical_windows_gpu_qualified':False},indent=2));sys.exit(bool(errors))
