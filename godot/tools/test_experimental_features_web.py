#!/usr/bin/env python3
"""Actual packaged WebGL game, pointer/keyboard only; QA status is read-only."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading
from playwright.sync_api import sync_playwright
p=argparse.ArgumentParser();p.add_argument('--dist',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);args=p.parse_args();args.out.mkdir(parents=True,exist_ok=True)
assert 'const WORLD_PREVIEW_EXPORT = true;' in (args.dist/'index.html').read_text()
rows={};errors=[];console=[]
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
  review_ids=('hud_motion_review','real_carton_material')
  new_ids=promoted_ids+review_ids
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
   d=boot('default');assert d['actual_meadow_backend']['baked'],d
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
   assert s['experimental_persistence']['browser_journal_saved'] and s['experimental_persistence']['config_matches_preferences'],s
   assert not s['experimental_features']['material_shard_tier']['dependency_blocked']
   assert all(s['actual_experimental_adapters'][k] is True for k in promoted_ids)
   assert all(s['actual_experimental_adapters'][k] is False for k in review_ids)
   def to_top(s):
    r=s['experimental_layout']['list'];v=s['experimental_layout']['viewport'];rect=page.locator('#canvas').bounding_box()
    page.mouse.move(rect['x']+(r[0]+r[2]/2)/v[0]*rect['width'],rect['y']+(r[1]+r[3]/2)/v[1]*rect['height']);page.mouse.wheel(0,-5000);page.wait_for_timeout(1000)
    return page.evaluate('window.__tireChaosStatus')
   # Actual saved dependent ON survives explicit source OFF and back ON.
   s=choose_feature(to_top(s),'surface_fx_textured',False);m=s['experimental_features']['material_shard_tier'];assert m['saved'] and m['dependency_blocked'] and not m['next_effective'] and s['experimental_control_disabled']['material_shard_tier']
   s=choose_feature(s,'surface_fx_textured',True);m=s['experimental_features']['material_shard_tier'];assert m['saved'] and not m['dependency_blocked'] and m['next_effective']
   # Invert material before source, then the remaining two reviews.
   s=choose_feature(s,'material_shard_tier',False)
   s=choose_feature(to_top(s),'surface_fx_textured',False)
   s=choose_feature(s,'stable_regional_ground_stream',False)
   for key in review_ids:s=choose_feature(s,key,True)
   assert all(s['experimental_features'][k]['pending_restart'] for k in new_ids)
   assert all(s['actual_experimental_adapters'][k] is True for k in promoted_ids)
   assert all(s['actual_experimental_adapters'][k] is False for k in review_ids)
   snap('02-web-experiments-pending')
   page.keyboard.press('Escape');wait('()=>window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.experimental_page_visible','escape-to-settings');page.keyboard.press('Escape');same=wait('()=>!window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.settings_tree_paused','escape-to-game')
   assert same['world_instance_id']==d['world_instance_id'] and same['shots']==d['shots'] and same['stage_score']==d['stage_score'] and same['actual_meadow_backend']['baked']
   # No arbitrary sleep: actual rapid reload must recover the latest complete preference revision.
   d=boot('reloaded-active');assert not d['actual_meadow_backend']['baked'] and not d['experimental_features']['proton_scatter_bake']['session_requested'] and d['experimental_features']['avalanche_summit']['session_requested'] and not d['experimental_features']['avalanche_summit']['pending_restart'] and d['experimental_persistence']['config_matches_preferences'],d
   assert all(d['actual_experimental_adapters'][k] is False and not d['experimental_features'][k]['saved'] for k in promoted_ids),d
   assert all(d['actual_experimental_adapters'][k] is True and d['experimental_features'][k]['saved'] for k in review_ids),d
   assert all(not d['experimental_features'][k]['pending_restart'] for k in new_ids),d
   # Deliberately emulate an older partial preference journal at a newer
   # revision. This changes isolated QA settings storage only, never career or live game.
   revision=d['experimental_persistence']['revision']
   page.evaluate("(row)=>localStorage.setItem('tirechaos.experimental.features.v1',JSON.stringify(row))",{"version":1,"revision":revision+1,"values":{"hud_motion_review":True}})
   d=boot('partial-newer-journal');assert all(not d['experimental_features'][k]['saved'] and not d['actual_experimental_adapters'][k] for k in promoted_ids),d
   assert d['experimental_persistence']['config_matches_preferences'],d
   revision=d['experimental_persistence']['revision']
   page.evaluate("(row)=>localStorage.setItem('tirechaos.experimental.features.v1',JSON.stringify(row))",{"version":1,"revision":revision-1,"values":{"surface_fx_textured":True}})
   d=boot('stale-journal');assert all(not d['experimental_features'][k]['saved'] and not d['actual_experimental_adapters'][k] for k in promoted_ids),d
   assert d['actual_experimental_adapters']['cinematic_hud_instance']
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
   d=boot('before-reset');a=menu(d,'reset');click(a['experimental_reset_center']);r=wait('()=>window.__tireChaosStatus?.experimental_features?.proton_scatter_bake?.saved===true && window.__tireChaosStatus?.experimental_features?.avalanche_summit?.saved===false','reset-pending');assert not r['actual_meadow_backend']['baked'] and r['experimental_features']['proton_scatter_bake']['pending_restart'] and r['experimental_persistence']['browser_journal_saved'] and r['experimental_persistence']['config_matches_preferences'];snap('05-web-experiments-reset')
   d=boot('reset-reloaded');assert d['actual_meadow_backend']['baked'] and not d['experimental_features']['avalanche_summit']['session_requested'] and d['experimental_features']['proton_scatter_bake']['session_requested'] and d['experimental_persistence']['config_matches_preferences'],d
   assert all(d['actual_experimental_adapters'][k] is True and d['experimental_features'][k]['saved'] for k in promoted_ids),d
   assert all(d['actual_experimental_adapters'][k] is False and not d['experimental_features'][k]['saved'] for k in review_ids),d
   invalid=[x for x in console if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
   assert not errors and not invalid,(errors,invalid)
   print('ACTUAL WEB EXPERIMENTAL SETTINGS / PERSISTENCE / BACKENDS / RESET PASSED',flush=True)
  finally:
   (args.out/'actual-browser-status.json').write_text(json.dumps(rows,indent=2));(args.out/'browser-console.log').write_text('\n'.join(console));browser.close();server.shutdown()
