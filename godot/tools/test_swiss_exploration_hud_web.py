#!/usr/bin/env python3
"""Actual exported WebGL game, public mode navigation and real pointer controls."""
import argparse, functools, http.server, json, pathlib, shutil, tempfile, threading
from playwright.sync_api import sync_playwright

def main():
 p=argparse.ArgumentParser();p.add_argument('--dist',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);p.add_argument('--width',type=int,required=True);p.add_argument('--height',type=int,required=True);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 logs=[];errors=[];samples={}
 with tempfile.TemporaryDirectory() as tmp:
  pathlib.Path(tmp,'tirechaos').symlink_to(a.dist.resolve(),target_is_directory=True)
  handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp);httpd=http.server.ThreadingHTTPServer(('127.0.0.1',0),handler);threading.Thread(target=httpd.serve_forever,daemon=True).start()
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
   page=browser.new_page(viewport={'width':a.width,'height':a.height},device_scale_factor=1)
   page.on('console',lambda m:logs.append(f'{m.type}: {m.text}'));page.on('pageerror',lambda e:errors.append(str(e)))
   def wait(pred,label):
    try:page.wait_for_function('()=>('+pred+')',timeout=180000)
    except Exception:
     samples[label+'-last']=page.evaluate('window.__tireChaosStatus');page.screenshot(path=str(a.out/(label+'-failed.png')),timeout=120000);print(label+'-last',json.dumps(samples[label+'-last']),flush=True);raise
    data=page.evaluate('window.__tireChaosStatus');samples[label]=data;print(label,json.dumps(data),flush=True);return data
   def click(key,data):
    r=page.locator('#canvas').bounding_box();u,v=data[key];assert 0<u<1 and 0<v<1,(key,u,v);page.mouse.click(r['x']+u*r['width'],r['y']+v*r['height'])
   def choose(key,data,index,selected_key):
    prefix=selected_key.removesuffix('_selected');popup=prefix+'_popup';focus_key=prefix+'_focus'
    click(key,data);data=wait(f'window.__tireChaosStatus?.{popup}===true',key+'-popup')
    for step in range(20):
     focus=data[focus_key]
     if focus==index:break
     direction='ArrowDown' if focus<0 or focus<index else 'ArrowUp'
     page.keyboard.press(direction);data=wait(f'window.__tireChaosStatus?.{focus_key}!=={focus} && window.__tireChaosStatus?.{popup}===true',key+'-focus-'+str(step))
    assert data[focus_key]==index,data
    page.keyboard.press('Enter');return wait(f'window.__tireChaosStatus?.{selected_key}==={index} && window.__tireChaosStatus?.{popup}===false',key+'-selected')
   def coords(key,data,val,field):
    click(key,data);page.keyboard.press('Control+a');page.keyboard.type(str(val),delay=90);page.keyboard.press('Enter');return wait(f'window.__tireChaosStatus?.{field}==={val}',field)
   try:
    page.goto(f'http://127.0.0.1:{httpd.server_port}/tirechaos/?qa=1',wait_until='domcontentloaded',timeout=60000);page.locator('#play').click(timeout=15000)
    data=wait('window.__tireChaosStatus?.state==="READY"','initial-ready');assert data['renderer']=='gl_compatibility'
    page.locator('#canvas').focus();page.keyboard.press('F8');data=wait('window.__tireChaosStatus?.mode_hub_visible===true','mode-hub')
    for _ in range(8):
     if data.get('free_explore_card_visible') and 0<data['free_explore_card_center'][1]<1:break
     r=page.locator('#canvas').bounding_box();page.mouse.move(r['x']+r['width']*.75,r['y']+r['height']*.75);page.mouse.wheel(0,350);page.wait_for_timeout(500);data=page.evaluate('window.__tireChaosStatus')
    assert data.get('free_explore_card_visible'),data
    click('free_explore_card_center',data);data=wait('window.__tireChaosStatus?.exploration_visible===true','actual-exploration-map')
    data=choose('exploration_stage_center',data,4,'exploration_stage_selected')
    click('exploration_load_center',data);data=wait('window.__tireChaosStatus?.exploration_stage===4 && window.__tireChaosStatus?.exploration_visible===true','actual-swiss-map')
    data=choose('exploration_tire_center',data,6,'exploration_tire_selected')
    data=coords('exploration_x_center',data,3380,'exploration_x');data=coords('exploration_z_center',data,430,'exploration_z')
    assert not data['exploration_confirm_disabled'],data
    click('exploration_confirm_center',data);data=wait('window.__tireChaosStatus?.exploration_visible===false && window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.exploration_hud_fits===true && window.__tireChaosStatus?.exploration_launch_fits===true','ready-hud')
    assert data['exploration_launch_visible'] and 'swisstopo' in data['exploration_hud_status_text'] and not data['exploration_launch_disabled'],data
    page.screenshot(path=str(a.out/'01-ready.png'),timeout=120000)
    before=data['exploration_power'];click('exploration_power_center',data);data=wait(f'Math.abs(window.__tireChaosStatus?.exploration_power-{before})>0.1 && window.__tireChaosStatus?.state==="READY"','pointer-power')
    click('exploration_launch_center',data);data=wait('window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.exploration_hud_fits===true && window.__tireChaosStatus?.exploration_launch_visible===false','running-hud')
    assert data['tire_speed']>0 and 'swisstopo' in data['exploration_hud_status_text'],data
    page.screenshot(path=str(a.out/'02-running.png'),timeout=120000)
    assert page.viewport_size=={'width':a.width,'height':a.height}
    from struct import unpack
    for f in a.out.glob('*.png'):
     raw=f.read_bytes();assert unpack('>II',raw[16:24])==(a.width,a.height),f
    fatal=[l for l in logs if any(t in l.lower() for t in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: context lost'))]
    assert not errors and not fatal,(errors,fatal)
    print('ACTUAL WEB SWISS EXPLORATION HUD PASS',a.width,a.height)
   finally:
    (a.out/'samples.json').write_text(json.dumps(samples,indent=2));(a.out/'browser.log').write_text('\n'.join(logs+errors));browser.close();httpd.shutdown()
if __name__=='__main__':main()
