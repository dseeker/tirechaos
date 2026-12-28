#!/usr/bin/env python3
"""Actual WebGL same PCK, source ground-contact opt-in vs explicit negative.
Public keyboard/pointer, ordinary child or legal Free Exploration mining tire.
Read-only QA reports actual controls, solver contacts and bound shader.
"""
import argparse, functools, hashlib, http.server, json, math, pathlib, shutil, tempfile, threading
from playwright.sync_api import sync_playwright
p=argparse.ArgumentParser();p.add_argument('--dist',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);p.add_argument('--stage',type=int,choices=(0,1),required=True);p.add_argument('--timeout',type=int,default=600);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
original=(a.dist/'index.html').read_text();needle='[...(GODOT_CONFIG.args || []), "--", "--v04-world-preview"]';assert original.count(needle)==1
summary={'same_pck_sha256':hashlib.sha256((a.dist/'index.pck').read_bytes()).hexdigest(),'stage':a.stage}
with tempfile.TemporaryDirectory() as tmp:
 root=pathlib.Path(tmp)
 for arm in ('baseline','candidate'):
  dest=root/arm;dest.mkdir()
  for f in a.dist.iterdir():
   if f.name!='index.html':(dest/f.name).symlink_to(f.resolve())
  flags=', "--stable-regional-ground-stream", "--open-grass-tread", "--open-grass-ground-contact"'+(', "--no-open-grass-ground-contact"' if arm=='baseline' else '')
  (dest/'index.html').write_text(original.replace(needle,needle[:-1]+flags+']'))
 server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp));threading.Thread(target=server.serve_forever,daemon=True).start()
 try:
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
   for arm in ('baseline','candidate'):
    out=a.out/arm;out.mkdir(exist_ok=True);page=browser.new_page(viewport={'width':1280,'height':720},device_scale_factor=1);events=[];errors=[];page.on('console',lambda msg:events.append(f'{msg.type}: {msg.text}'));page.on('pageerror',lambda e:errors.append(str(e)))
    def wait(expr,label):
     page.wait_for_function(expr,timeout=a.timeout*1000);d=page.evaluate('window.__tireChaosStatus');print(arm,label,json.dumps(d),flush=True);return d
    def click(center):
     x,y=center;assert 0<x<1 and 0<y<1,center
     r=page.locator('#canvas').bounding_box();page.mouse.click(r['x']+x*r['width'],r['y']+y*r['height'])
    def field(center,value):
     click(center);page.keyboard.press('Control+a');page.keyboard.type(str(value),delay=30);page.keyboard.press('Enter')
    def verify_bound(status):
     eco=status['regional_ground_ecology'];grass=eco['open_grass'];active=arm=='candidate'
     assert eco['stable_stream'] and eco['low'] and grass['enabled'],eco
     assert grass['ground_contact_active']==active and grass['ground_contact_requested']==active,grass
     assert grass['ground_contact_shader']==(status['terrain_shader'] if active else ''),grass
    try:
     page.goto(f'http://127.0.0.1:{server.server_port}/{arm}/?qa=1',wait_until='domcontentloaded',timeout=60000);page.locator('#play').click(timeout=15000)
     ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.regional_ground_ecology?.open_grass?.enabled','actual_irish_ready')
     assert ready['renderer']=='gl_compatibility' and not ready['physical_units'];verify_bound(ready)
     if a.stage==1:
      page.locator('#canvas').focus();page.keyboard.press('F8');hub=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && !!window.__tireChaosStatus?.free_explore_card_center','actual_mode_hub');click(hub['free_explore_card_center'])
      atlas=wait('()=>window.__tireChaosStatus?.ground_review_explore?.visible===true && window.__tireChaosStatus?.biome===0','actual_free_explore_irish')
      click(atlas['ground_review_explore']['stage_next']);atlas=wait('()=>window.__tireChaosStatus?.ground_review_explore?.stage_index===1','actual_highland_select');click(atlas['ground_review_explore']['stage_load'])
      atlas=wait('()=>window.__tireChaosStatus?.biome===1 && window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.ground_review_explore?.visible===true','actual_highland_atlas')
      click(atlas['ground_review_explore']['tire_previous']);atlas=wait('()=>window.__tireChaosStatus?.ground_review_explore?.tire_index===14','actual_ultra_mining_select')
      field(atlas['ground_review_explore']['x_center'],1640);atlas=wait('()=>window.__tireChaosStatus?.ground_review_explore?.x===1640','actual_legal_X')
      field(atlas['ground_review_explore']['z_center'],-530);atlas=wait('()=>window.__tireChaosStatus?.ground_review_explore?.z===-530 && window.__tireChaosStatus?.ground_review_explore?.valid===true','actual_legal_Z')
      click(atlas['ground_review_explore']['confirm']);ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.career_selected_tire==="ultra_mining_truck" && window.__tireChaosStatus?.ground_review_explore?.visible===false && Math.abs(window.__tireChaosStatus?.tire_position?.[0]-1640)<.1','actual_legal_mining_placement');verify_bound(ready)
      # Free Exploration placement has already validated exact real ground.
      # Use the normal public aim slider, not an injected heading or physics.
      launch=ready['ground_review_launch'];left,top,width,height=launch['aim_rect'];click([left+width*((10.5+180)/360),top+height/2]);state=wait(f'()=>window.__tireChaosStatus?.frame>{ready["frame"]} && !!window.__tireChaosStatus?.ground_review_launch','actual_aim_focused');aim=state['ground_review_launch']['aim_deg']
      key='ArrowRight' if aim<10.5 else 'ArrowLeft';steps=round(abs(aim-10.5)*10);assert steps<=300,(aim,steps)
      for _ in range(steps):page.keyboard.press(key)
      ready=wait('()=>Math.abs(window.__tireChaosStatus?.ground_review_launch?.aim_deg-10.5)<.11','actual_heading_10_5')
     assert ready['career_selected_tire']==('ultra_mining_truck' if a.stage else 'child_bike'),ready
     click(ready['ground_review_launch']['power_center']);page.keyboard.press('End');ready=wait('()=>Math.abs(window.__tireChaosStatus?.ground_review_launch?.power-window.__tireChaosStatus?.ground_review_launch?.power_max)<.001','actual_max_public_power');verify_bound(ready)
     page.screenshot(path=str(out/'01-ready.png'),timeout=120000);page.locator('#canvas').focus();page.keyboard.press('Space')
     rolling=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4 && window.__tireChaosStatus?.regional_ground_ecology?.open_grass?.trail?.stamps>0','actual_roll_contact');verify_bound(rolling)
     page.screenshot(path=str(out/'02-contact-roll.png'),timeout=120000);samples=[]
     for m in ((6,10,12) if a.stage else (12,22,32)):
      st=wait(f'()=>window.__tireChaosStatus?.run_id==={rolling["run_id"]} && window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>={m} && window.__tireChaosStatus?.regional_ground_ecology?.open_grass?.trail?.stamps>0',f'actual_{m}m');verify_bound(st);eco=st['regional_ground_ecology'];t=eco['open_grass']['trail'];assert t['contacts']>0 and t['stamps']>0 and t['airborne_writes']==0 and t['cell_m']==.03125 and t['last']['width_m']>(.9 if a.stage else .025),t
      assert eco['near_stream_added']==rolling['regional_ground_ecology']['near_stream_added'] and eco['near_stream_removed']==rolling['regional_ground_ecology']['near_stream_removed'] and eco['blocked_near']==0 and eco['peak_total_instances']<=165000 and eco['peak_total_triangles']<=590000,eco
      samples.append(st);page.screenshot(path=str(out/f'03-{m}m.png'),timeout=120000)
     invalid=[x for x in events if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))];assert not errors and not invalid,(errors,invalid)
     summary[arm]={'ready':ready,'rolling':rolling,'samples':samples};(a.out/'summary.json').write_text(json.dumps(summary,indent=2))
    finally:
     (out/'browser-console.log').write_text('\n'.join(events));(out/'browser-errors.log').write_text('\n'.join(errors));page.close()
   browser.close()
 finally:server.shutdown()
x,y=[summary[arm]['ready'] for arm in ('baseline','candidate')];assert x['career_selected_tire']==y['career_selected_tire'] and x['tire_position']==y['tire_position'] and x['ground_review_launch']['aim_deg']==y['ground_review_launch']['aim_deg'] and x['ground_review_launch']['power']==y['ground_review_launch']['power'],(x,y)
print('ACTUAL WEB SAME-PCK GROUND CONTACT VERIFIED',json.dumps({'stage':a.stage,'pck':summary['same_pck_sha256'],'tire':x['career_selected_tire']}),flush=True)
