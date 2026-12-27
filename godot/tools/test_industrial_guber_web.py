#!/usr/bin/env python3
"""Actual public Web tutorial navigation, pointer click and original launch; read-only QA status."""
import argparse,functools,http.server,json,pathlib,shutil,tempfile,threading,struct
from playwright.sync_api import sync_playwright

def main():
 p=argparse.ArgumentParser();p.add_argument('--dist',type=pathlib.Path,required=True);p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 samples={};errors=[];logs=[]
 with tempfile.TemporaryDirectory() as tmp:
  pathlib.Path(tmp,'tirechaos').symlink_to(a.dist.resolve(),target_is_directory=True);httpd=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp));threading.Thread(target=httpd.serve_forever,daemon=True).start()
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
   page=browser.new_page(viewport={'width':1280,'height':720},device_scale_factor=1);page.on('console',lambda m:logs.append(f'{m.type}: {m.text}'));page.on('pageerror',lambda e:errors.append(str(e)))
   def wait(pred,label):
    page.wait_for_function('()=>('+pred+')',timeout=180000);d=page.evaluate('window.__tireChaosStatus');samples[label]=d;print(label,json.dumps(d),flush=True);return d
   try:
    page.goto(f'http://127.0.0.1:{httpd.server_port}/tirechaos/?qa=1',wait_until='domcontentloaded',timeout=60000);page.locator('#play').click(timeout=15000)
    d=wait('window.__tireChaosStatus?.state==="READY"','main-ready');assert d['renderer']=='gl_compatibility'
    page.locator('#canvas').focus(timeout=120000);page.keyboard.press('F8');d=wait('window.__tireChaosStatus?.mode_hub_visible===true','mode-hub')
    for _ in range(10):
     if d.get('tutorial_card_visible') and 0<d['tutorial_card_center'][1]<1:break
     r=page.locator('#canvas').bounding_box(timeout=120000);assert r;page.mouse.move(r['x']+r['width']*.75,r['y']+r['height']*.75);page.mouse.wheel(0,350);page.wait_for_timeout(600);d=page.evaluate('window.__tireChaosStatus')
    assert d['tutorial_card_visible'];r=page.locator('#canvas').bounding_box(timeout=120000);u,v=d['tutorial_card_center'];assert 0<u<1 and 0<v<1;page.mouse.click(r['x']+u*r['width'],r['y']+v*r['height'])
    d=wait('window.__tireChaosStatus?.industrial_tutorial_outcome==="READY"','tutorial-ready');assert d['scene']=='res://scenes/tire_lab.tscn' and d['industrial_tutorial_full_course'] and d['industrial_tutorial_target_count']==89 and not d['industrial_tutorial_source_active'] and d['score']==0
    page.screenshot(path=str(a.out/'01-tutorial-ready.png'),timeout=120000)
    page.locator('#canvas').focus(timeout=120000);page.keyboard.press('Space');d=wait('window.__tireChaosStatus?.industrial_tutorial_active===true && window.__tireChaosStatus?.industrial_tutorial_speed>0.5 && window.__tireChaosStatus?.industrial_tutorial_path_m>0.1','tutorial-rolling')
    assert not d['industrial_tutorial_source_active'] and d['industrial_tutorial_target_count']==89
    page.screenshot(path=str(a.out/'02-tutorial-rolling.png'),timeout=120000)
    for f in a.out.glob('*.png'):assert struct.unpack('>II',f.read_bytes()[16:24])==(1280,720)
    fatal=[l for l in logs if any(t in l.lower() for t in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: context lost'))];assert not errors and not fatal,(errors,fatal)
    print('ACTUAL WEB ORIGINAL TUTORIAL FALLBACK PASS',d['fps'],d['primitives'],flush=True)
   finally:
    (a.out/'samples.json').write_text(json.dumps(samples,indent=2));(a.out/'browser.log').write_text('\n'.join(logs+errors));browser.close();httpd.shutdown()
if __name__=='__main__':main()
