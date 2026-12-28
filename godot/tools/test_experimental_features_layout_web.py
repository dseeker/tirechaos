#!/usr/bin/env python3
"""Actual packaged WebGL experiment settings layout and keyboard navigation."""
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
   page.wait_for_function(pred,timeout=300000);d=page.evaluate('window.__tireChaosStatus');rows[label]=d;print(label,json.dumps(d.get('experimental_layout',{})),flush=True);return d
  def click(point):
   rect=page.locator('#canvas').bounding_box();u,v=point;assert 0<u<1 and 0<v<1,point;page.mouse.click(rect['x']+u*rect['width'],rect['y']+v*rect['height'])
  def snap(name):page.screenshot(path=str(args.out/(name+'.png')),timeout=120000)
  try:
   page.goto(base+'?qa=1',wait_until='domcontentloaded',timeout=60000);page.locator('#play').click(timeout=15000)
   start=wait('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.settings_button_center','actual-public-start')
   assert start['renderer']=='gl_compatibility' and start['physics_engine']=='Jolt Physics'
   click(start['settings_button_center']);s=wait('()=>window.__tireChaosStatus?.settings_visible && !!window.__tireChaosStatus?.settings_experimental_button_center','actual-settings');click(s['settings_experimental_button_center'])
   order=['Feature_proton_scatter_bake','Feature_avalanche_summit','ResetExperimentalFeatures','BackFromExperimentalFeatures']
   for width,height in ((960,540),(1280,720),(1440,540)):
    page.set_viewport_size({'width':width,'height':height});page.wait_for_timeout(2000)
    a=wait('()=>window.__tireChaosStatus?.experimental_page_visible && window.__tireChaosStatus?.experimental_layout?.all_in_view===true && window.__tireChaosStatus?.experimental_layout?.focus_visible===true',f'actual-layout-{width}x{height}')
    layout=a['experimental_layout'];assert layout['page'][2]>=layout['viewport'][0]*.5 and layout['list'][3]>=layout['viewport'][1]*.45,layout
    assert all(a['experimental_control_disabled'][key] for key in ('terrain3d_swiss','terrain3d_caldera','voxel_native','photogrammetry_detail','everest_survey_relief','surveyed_cinema_lighting','standalone_daylight','outdoor_contact_grade')),a
    assert layout['focus']==order[0],layout;snap(f'actual-{width}x{height}-top')
    # Standard keyboard Down and Up traverse only actual enabled controls.
    for i,expected in enumerate(order[1:]+order[:1]):
     page.keyboard.press('ArrowDown');a=wait(f'()=>window.__tireChaosStatus?.experimental_layout?.focus==={json.dumps(expected)} && window.__tireChaosStatus?.experimental_layout?.focus_visible===true',f'actual-focus-{width}x{height}-{i}')
     if expected==order[-1]:snap(f'actual-{width}x{height}-footer')
    page.keyboard.press('ArrowDown');wait(f'()=>window.__tireChaosStatus?.experimental_layout?.focus==={json.dumps(order[1])}','actual-keyboard-next');page.keyboard.press('ArrowUp');wait(f'()=>window.__tireChaosStatus?.experimental_layout?.focus==={json.dumps(order[0])}','actual-keyboard-previous')
   page.keyboard.press('Escape');wait('()=>window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.experimental_page_visible','actual-escape-settings');page.keyboard.press('Escape');end=wait('()=>!window.__tireChaosStatus?.settings_visible && !window.__tireChaosStatus?.settings_tree_paused','actual-escape-game')
   assert end['world_instance_id']==start['world_instance_id'] and end['stage_score']==start['stage_score'] and end['shots']==start['shots']
   invalid=[x for x in console if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
   assert not errors and not invalid,(errors,invalid)
   print('ACTUAL WEB UI LAYOUT / KEYBOARD / SAME GAME PASSED',flush=True)
  finally:
   (args.out/'actual-browser-layout-status.json').write_text(json.dumps(rows,indent=2));(args.out/'browser-console.log').write_text('\n'.join(console));browser.close();server.shutdown()
