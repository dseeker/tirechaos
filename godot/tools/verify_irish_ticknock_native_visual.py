#!/usr/bin/env python3
"""Actual native photographed Irish daylight, matched original scene. Editorial held."""
import json,sys,pathlib,importlib.util,hashlib
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]);errors=[];out={};arms=('stock','positive','negative')
def ck(ok,msg):
 if not ok:errors.append(str(msg))
rows={a:json.loads((root/a/'views.json').read_text()) for a in arms}
for a,r in rows.items():
 ck(r['renderer']=='forward_plus' and r['weather_actual']['actual_weather_active']==(a=='positive') and r['score']==0 and r['hits']==0 and r['save_absent'] and r['initial_tire']==r['final_tire'],f'{a} actual source and no game/ledger change')
 ck(len(r['views'])==11,f'{a} actual matched cameras')
 ck(all(hashlib.sha256((root/a/(x['name']+'.png')).read_bytes()).hexdigest()==x['sha256'] for x in r['views']),a+' exact recorded native PNG bytes')
for key in ('mesh','physical_shapes','landcover_actual','expected_camera_far_m','initial_tire','final_tire'):
 ck(rows['stock'][key]==rows['positive'][key]==rows['negative'][key],key+' exact geometry/collision/source parity')
m={a:r['weather_actual'] for a,r in rows.items()}
ck(m['stock']==m['negative'],'exact stock negative actual light')
p=m['positive']
ck(p['sky']=='res://assets/skies/ticknock_04_directional_sky_v4.hdr' and p['actual_sky_raw_sha256']=='d1d7e1ce437b353835e00718d9e3321076cfd3a05ea0a217b644715d2c9978df' and p['sky_size']==[2048,1024] and len(p['water'])>=4 and all(x==p['sky'] for x in p['water']),'actual source sky and water reflections exact')
ck(p['actual_lux']==5500 and p['actual_temperature']==8500 and abs(p['actual_angular_distance']-18)<.00001,'actual measured broad cloud source only')
for key in ('ambient_source','exposure','agx','white','shadow_enabled'):ck(p[key]==m['stock'][key],key+' unchanged stock quality/tone')
for i in range(len(rows['stock']['views'])):
 v=[rows[a]['views'][i] for a in arms]
 ck(all({k:y for k,y in x.items() if k!='sha256'}=={k:y for k,y in v[0].items() if k!='sha256'} for x in v),'exact actual camera pose '+v[0]['name'])
 name=v[0]['name'];ims={a:Image.open(root/a/(name+'.png')).convert('RGB') for a in arms}
 ck(ImageChops.difference(ims['stock'],ims['negative']).getbbox() is None,'stock explicit negative actual exact '+name)
 diff=ImageChops.difference(ims['stock'],ims['positive']);mad=sum(ImageStat.Stat(diff).mean)/3;out[name]={'positive_stock_MAD':mad}
 if name in ('01-launch-center','07-wide-layered-landscape','09-near-pond','10-measured-cloud-opening'):
  ck(mad>2.,'actual visible source weather change '+name)
# Exact original actual solver route reader, same strict first-career gates.
spec=importlib.util.spec_from_file_location('original_first_run_verifier',pathlib.Path(__file__).with_name('verify_irish_first_run.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
route_reports={};raw={};source_receipts={}
for a in arms:
 p=root/'source'/a/'run.log';r=json.loads(next(l.split(' ',1)[1]for l in p.read_text().splitlines()if l.startswith('TICKNOCK_ACTUAL_SOURCE ')));source_receipts[a]=r
 ck(r['active']==(a=='positive') and r['failure_count']==0 and r['score']==0 and r['hits']==0,a+' actual independent source receipt')
 ck(r['sky']==rows[a]['weather_actual']['sky'] and r['water']==rows[a]['weather_actual']['water'],a+' exact source/actual native sky and water')
 for k in ('geometry','ground_atlas','score','hits','tire'):ck(r[k]==source_receipts['stock'][k],a+' independent actual source parity '+k)
for arm in arms:
 p=root/'route'/arm/'h0';r=mod.read_arm(root/'route'/arm,0)
 ck(r['duration_solver_s']==10 and len(r['physical_hit_ids'])>=2 and r['physical_hit_times_s'][0]<=2.5 and r['max_heading_change_deg']>=8 and r['first_cinematic']['actual_cue'] and r['first_cinematic']['actual_same_tick_material_fx'] and r['first_cinematic']['paired_samples']>=3 and r['first_cinematic']['camera_span_m']>=.5 and r['first_cinematic']['completed_return'],arm+' actual original route strict gameplay')
 raw[arm]=json.loads(next(l.split(' ',1)[1]for l in (p/'run.log').read_text().splitlines()if l.startswith('IRISH_FIRST_RUN_ROUTE ')));route_reports[arm]=r
 for k in ('ledger','score','save_after'):ck(raw[arm][k]==raw['stock'][k],arm+' actual route exact '+k)
 ck(raw[arm]['save_after']=='absent',arm+' actual route no career save')
 ck(len(raw[arm]['observations'])==len(raw['stock']['observations']) and all(all(x[k]==y[k]for k in ['step','position','velocity','speed_mps','score','hit_count','state','game_s','scale'])for x,y in zip(raw[arm]['observations'],raw['stock']['observations'])),arm+' exact actual fixed120 route')
print(json.dumps({'strict_source_raster_pass':not errors,'errors':errors,'actual_source':m,'views':out,'actual_routes':route_reports,'actual_source_receipts':source_receipts,'editorial_pass':False,'physical_windows_gpu_qualified':False},indent=2));sys.exit(bool(errors))
