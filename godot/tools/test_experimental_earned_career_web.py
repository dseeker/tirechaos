#!/usr/bin/env python3
"""Actual packaged WebGL game, pointer/keyboard only; QA status is read-only."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,time
from test_web import validate_terminal
from playwright.sync_api import sync_playwright
p=argparse.ArgumentParser();p.add_argument('--dist',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);args=p.parse_args();args.out.mkdir(parents=True,exist_ok=True)
assert 'const WORLD_PREVIEW_EXPORT = true;' in (args.dist/'index.html').read_text()
rows={};errors=[];console=[];earned_hash=""
with tempfile.TemporaryDirectory() as tmp:
 pathlib.Path(tmp,'tirechaos').symlink_to(args.dist.resolve(),target_is_directory=True)
 server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp));threading.Thread(target=server.serve_forever,daemon=True).start();base=f'http://127.0.0.1:{server.server_port}/tirechaos/'
 with sync_playwright() as pw:
  browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
  context=browser.new_context(viewport={'width':960,'height':540},device_scale_factor=1);page=context.new_page();page.on('pageerror',lambda e:errors.append(str(e)));page.on('console',lambda m:console.append(m.type+': '+m.text))
  def wait(pred,label):
   page.wait_for_function(pred,timeout=300000);d=page.evaluate('window.__tireChaosStatus');rows[label]=d;print(label,json.dumps({k:v for k,v in d.items() if k.startswith('experimental_') or k.startswith('actual_') or k in ('scene','state','stage_score','shots','physics_engine','renderer')}),flush=True);return d
  def click(point):
   rect=page.locator('#canvas').bounding_box();u,v=point;assert 0<u<1 and 0<v<1,point;page.mouse.click(rect['x']+u*rect['width'],rect['y']+v*rect['height'])
  def find_feature(d,key):
   for _ in range(12):
    if key in d.get('experimental_feature_centers',{}):return d
    r=d['experimental_layout']['list'];v=d['experimental_layout']['viewport'];rect=page.locator('#canvas').bounding_box()
    page.mouse.move(rect['x']+(r[0]+r[2]/2)/v[0]*rect['width'],rect['y']+(r[1]+r[3]/2)/v[1]*rect['height']);page.mouse.wheel(0,300);page.wait_for_timeout(600);d=page.evaluate('window.__tireChaosStatus')
   raise AssertionError(('actual feature never visible',key,d))
  def choose_feature(d,key,value):
   d=find_feature(d,key);assert not d['experimental_control_disabled'][key],(key,d['experimental_features'][key])
   click(d['experimental_feature_centers'][key]);return wait(f'()=>window.__tireChaosStatus?.experimental_features?.{key}?.saved==={str(value).lower()}',f'{key}-saved-{value}')
  promoted_ids=('surface_fx_textured','material_shard_tier','stable_regional_ground_stream')
  def snap(name):page.screenshot(path=str(args.out/(name+'.png')),timeout=120000)
  def boot(label):
   page.goto(base+'?qa=1',wait_until='domcontentloaded',timeout=60000);page.locator('#play').click(timeout=15000)
   d=wait('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.actual_meadow_backend && !!window.__tireChaosStatus?.experimental_features',label)
   assert d['renderer']=='gl_compatibility' and d['physics_engine']=='Jolt Physics' and d['physics_hz']==120 and d['physical_units'] is False,d
   return d
  def menu(d,label):
   click(d['settings_button_center']);s=wait('()=>window.__tireChaosStatus?.settings_visible && !!window.__tireChaosStatus?.settings_experimental_button_center',label+'-settings');assert s['settings_tree_paused']
   click(s['settings_experimental_button_center']);return wait('()=>window.__tireChaosStatus?.experimental_page_visible && !!window.__tireChaosStatus?.experimental_feature_centers',label+'-experiments')
  try:
   fresh=boot('default');assert fresh['actual_meadow_backend']['baked'],fresh
   initial_hash=fresh.get('actual_career_file_sha256','') # may be absent or genuine initial default file
   # Match the existing accepted World Tour public garage/load sequence.
   old_instance=fresh['world_instance_id'];page.locator('#canvas').focus();page.keyboard.press('g')
   garage=wait('()=>window.__tireChaosStatus?.garage_visible===true && !!window.__tireChaosStatus?.garage_load_center_normalized','actual-earned-garage');assert garage['garage_selected_stage']==0,garage
   click(garage['garage_load_center_normalized']);fresh=wait(f'()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.garage_visible===false && window.__tireChaosStatus?.world_instance_id!=={old_instance}','actual-earned-garage-loaded');snap('00-web-earned-ready')
   # Earn an actual attempt using the same real public input and terminal
   # validator as the existing full Web World Tour test. No save injection.
   page.locator('#canvas').focus();page.keyboard.press('Space')
   moving=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4','actual-earned-rolling')
   deadline=time.monotonic()+2700;last_tick=-1;last_progress=time.monotonic();hit=None
   while True:
    q=page.evaluate('window.__tireChaosStatus')
    if q and hit is None and q.get('stage_score',0)>0 and q.get('career_unique_hits',0)>0:
     hit=q;assert hit['run_id']==1 and hit['shots']==4,hit;rows['actual-earned-impact']=q;print('ACTUAL EARNED SOLVER HIT',json.dumps({k:q.get(k) for k in ('tick','time','distance','stage_score','career_unique_hits','tire_position')}),flush=True);snap('00-web-actual-earned-impact')
    if q and q.get('qa_descent_events',{}).get('career_auto_countdown',{}).get('run_id')==1:break
    tick=(q or {}).get('tick',-1)
    if tick>last_tick:last_tick=tick;last_progress=time.monotonic();print('earned-run-progress',json.dumps({k:q.get(k) for k in ('tick','time','distance','fps','state','stage_score')}),flush=True)
    if time.monotonic()>deadline or time.monotonic()-last_progress>90:raise TimeoutError(f'Natural earned run did not complete: {q}')
    page.wait_for_timeout(5000)
   assert hit is not None,('Natural run had no actual scored hit',q)
   rows['actual-earned-terminal']=q;complete=q['qa_descent_events']['run_complete'];countdown=q['qa_descent_events']['career_auto_countdown'];validate_terminal(complete,countdown,fresh)
   ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.shots===4 && window.__tireChaosStatus?.qa_descent_events?.career_auto_return?.run_id===1 && !!window.__tireChaosStatus?.actual_career_file_sha256','actual-earned-persistent-profile')
   assert ready['stage_score']==countdown['data']['score'] and ready['career_unique_hits']==countdown['data']['hits'] and ready['tire_speed']==0,ready
   earned_hash=ready['actual_career_file_sha256'];assert len(earned_hash)==64 and earned_hash!=initial_hash;print('ACTUAL EARNED PROFILE SHA256',earned_hash,flush=True);snap('00-web-actual-earned-auto-ready')
   # Allow existing normal career save synchronization and independently
   # prove it survives a browser restart before touching any preferences.
   page.wait_for_timeout(10000);d=boot('earned-profile-reloaded');assert d['actual_career_file_sha256']==earned_hash,(earned_hash,d)
   a=menu(d,'fresh');assert len(a['experimental_features'])==15
   for key in ('terrain3d_swiss','terrain3d_caldera','voxel_native','photogrammetry_detail','everest_survey_relief','surveyed_cinema_lighting','standalone_daylight','outdoor_contact_grade'):
    x=a['experimental_features'][key];assert not x['available'] and x['reason'] and a['experimental_control_disabled'][key],(key,x)
   assert a['experimental_features']['proton_scatter_bake']['available'] and a['experimental_features']['avalanche_summit']['available']
   snap('01-web-experiments-default')
   if 'terrain3d_swiss' in a['experimental_feature_centers']:
    click(a['experimental_feature_centers']['terrain3d_swiss']);page.wait_for_timeout(300);assert not page.evaluate('window.__tireChaosStatus.experimental_features.terrain3d_swiss.saved')
   click(a['experimental_feature_centers']['proton_scatter_bake']);s=wait('()=>window.__tireChaosStatus?.experimental_features?.proton_scatter_bake?.saved===false','bake-toggle-off-pending')
   assert s['experimental_features']['proton_scatter_bake']['session_requested'] and s['experimental_features']['proton_scatter_bake']['pending_restart'] and s['actual_meadow_backend']['baked']
   click(s['experimental_feature_centers']['avalanche_summit']);s=wait('()=>window.__tireChaosStatus?.experimental_features?.avalanche_summit?.saved===true','summit-toggle-on-pending')
   assert not s['experimental_features']['avalanche_summit']['session_requested'] and s['experimental_features']['avalanche_summit']['pending_restart']
   assert s['experimental_persistence']['browser_journal_saved'] and s['experimental_persistence']['config_matches_preferences'] and s['actual_career_file_sha256']==earned_hash,s
   assert all(s['actual_experimental_adapters'][k] for k in promoted_ids)
   for key in ('material_shard_tier','stable_regional_ground_stream'):
    s=choose_feature(s,key,False)
   # Surface precedes the dependent row. Scroll back before switching it off.
   r=s['experimental_layout']['list'];v=s['experimental_layout']['viewport'];rect=page.locator('#canvas').bounding_box()
   page.mouse.move(rect['x']+(r[0]+r[2]/2)/v[0]*rect['width'],rect['y']+(r[1]+r[3]/2)/v[1]*rect['height']);page.mouse.wheel(0,-5000);page.wait_for_timeout(1000)
   s=choose_feature(page.evaluate('window.__tireChaosStatus'),'surface_fx_textured',False)
   assert all(not s['experimental_features'][k]['saved'] and s['experimental_features'][k]['pending_restart'] for k in promoted_ids)
   assert all(s['actual_experimental_adapters'][k] for k in promoted_ids)
   assert s['actual_career_file_sha256']==earned_hash
   snap('02-web-experiments-pending')
   page.keyboard.press('Escape');wait('()=>window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.experimental_page_visible','escape-to-settings');page.keyboard.press('Escape');same=wait('()=>!window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.settings_tree_paused','escape-to-game')
   assert same['world_instance_id']==d['world_instance_id'] and same['shots']==d['shots'] and same['stage_score']==d['stage_score'] and same['actual_meadow_backend']['baked'] and same['actual_career_file_sha256']==earned_hash
   # No arbitrary sleep: actual rapid reload must recover the latest complete preference revision.
   d=boot('reloaded-active');assert not d['actual_meadow_backend']['baked'] and not d['experimental_features']['proton_scatter_bake']['session_requested'] and d['experimental_features']['avalanche_summit']['session_requested'] and not d['experimental_features']['avalanche_summit']['pending_restart'] and d['experimental_persistence']['config_matches_preferences'] and d['actual_career_file_sha256']==earned_hash,d
   assert all(not d['actual_experimental_adapters'][k] and not d['experimental_features'][k]['saved'] for k in promoted_ids)
   a=menu(d,'persisted');snap('03-web-experiments-applied');click(a['experimental_back_center']);page.keyboard.press('Escape');wait('()=>!window.__tireChaosStatus?.settings_visible','applied-return')
   page.locator('#canvas').focus();page.keyboard.press('F8');h=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && !!window.__tireChaosStatus?.qa_mode_hub_scroll_center','actual-public-mode-hub')
   for _ in range(5):
    if 'qa_avalanche_card_center' in h:break
    rect=page.locator('#canvas').bounding_box();u,v=h['qa_mode_hub_scroll_center'];page.mouse.move(rect['x']+u*rect['width'],rect['y']+v*rect['height']);page.mouse.wheel(0,250);page.wait_for_timeout(1000);h=page.evaluate('window.__tireChaosStatus')
   assert 'qa_avalanche_card_center' in h,h
   click(h['qa_avalanche_card_center']);av=wait('()=>window.__tireChaosStatus?.scene?.endsWith("avalanche.tscn") && !!window.__tireChaosStatus?.storm_map_menu_center','actual-avalanche-mode')
   click(av['storm_map_menu_center']);m=wait('()=>window.__tireChaosStatus?.storm_map_popup===true','actual-region-dropdown')
   for i in range(5):
    focus=m['storm_map_focus']
    if focus==2:break
    page.keyboard.press('ArrowDown' if focus<2 else 'ArrowUp');m=wait(f'()=>window.__tireChaosStatus?.storm_map_focus!=={focus}',f'actual-region-focus-{i}')
   assert m['storm_map_focus']==2,m
   page.keyboard.press('Enter')
   storm=wait('()=>window.__tireChaosStatus?.actual_storm_summit?.map===2 && window.__tireChaosStatus?.actual_storm_summit?.active===true','actual-summit-map');assert storm['actual_storm_summit']['course_m']==1390,storm;snap('04-web-summit-active')
   # Actual reloading retains preferences, then experiment-only reset through UI.
   d=boot('before-reset');assert d['actual_career_file_sha256']==earned_hash,d;a=menu(d,'reset');click(a['experimental_reset_center']);r=wait('()=>window.__tireChaosStatus?.experimental_features?.proton_scatter_bake?.saved===true && window.__tireChaosStatus?.experimental_features?.avalanche_summit?.saved===false','reset-pending');assert not r['actual_meadow_backend']['baked'] and r['experimental_features']['proton_scatter_bake']['pending_restart'] and r['experimental_persistence']['browser_journal_saved'] and r['experimental_persistence']['config_matches_preferences'] and r['actual_career_file_sha256']==earned_hash;snap('05-web-experiments-reset')
   assert all(r['experimental_features'][k]['saved'] and r['experimental_features'][k]['pending_restart'] and not r['actual_experimental_adapters'][k] for k in promoted_ids)
   d=boot('reset-reloaded');assert d['actual_meadow_backend']['baked'] and not d['experimental_features']['avalanche_summit']['session_requested'] and d['experimental_features']['proton_scatter_bake']['session_requested'] and d['experimental_persistence']['config_matches_preferences'] and d['actual_career_file_sha256']==earned_hash,d
   invalid=[x for x in console if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
   assert not errors and not invalid,(errors,invalid)
   assert all(d['actual_experimental_adapters'][k] and d['experimental_features'][k]['saved'] for k in promoted_ids)
   print('ACTUAL WEB EARNED CAREER SAVE BYTE HASH PRESERVED THROUGH EXPERIMENTS / RELOAD / RESET',earned_hash,flush=True)
  except BaseException:
   try:
    rows['last_observed']=page.evaluate('window.__tireChaosStatus');print('LAST ACTUAL STATUS',json.dumps(rows['last_observed']),flush=True);snap('failure-last-observed')
   except Exception:pass
   raise
  finally:
   (args.out/'actual-browser-status.json').write_text(json.dumps(rows,indent=2));(args.out/'browser-console.log').write_text('\n'.join(console));browser.close();server.shutdown()
