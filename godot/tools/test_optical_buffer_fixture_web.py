#!/usr/bin/env python3
"""Actual browser engine capability; captures exact production shader."""
import pathlib,sys,http.server,functools,threading,shutil,json
from playwright.sync_api import sync_playwright
from PIL import Image,ImageChops,ImageStat,ImageFilter
dist=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=str(dist)))
threading.Thread(target=server.serve_forever,daemon=True).start()
base=f'http://127.0.0.1:{server.server_port}/index.html'
rows={};logs={};errors={}
try:
 with sync_playwright() as pw:
  browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
  for kind in ('brook','pond'):
   context=browser.new_context(viewport={'width':960,'height':540},device_scale_factor=1);page=context.new_page()
   logs[kind]=[];errors[kind]=[];rows[kind]=[]
   page.on('console',lambda m,k=kind:logs[k].append(m.type+': '+m.text))
   page.on('pageerror',lambda e,k=kind:errors[k].append(str(e)))
   page.goto(base+'?shader='+kind,wait_until='domcontentloaded',timeout=90000)
   folder=out/kind;folder.mkdir()
   for phase in range(6):
    page.wait_for_function(f'()=>window.__opticalBuffer?.ready===true && window.__opticalBuffer?.phase==={phase}',timeout=120000)
    row=page.evaluate('window.__opticalBuffer');rows[kind].append(row)
    expected='res://shaders/irish_meadow_brook_optical.gdshader' if kind=='brook' else 'res://shaders/irish_meadow_pond_optical_web.gdshader'
    assert row['shader']==expected and row['renderer']=='gl_compatibility' and row['water']==(phase in (0,2,4)),row
    assert row['ground']==('res://assets/irish_meadow_material/grass001_albedo.jpg' if phase in (2,3) else 'res://assets/terrain/highland_survey/wet_mud_albedo.jpg'),row
    page.screenshot(path=str(folder/f'phase_{phase}.png'),timeout=120000)
    if phase<5:
     page.locator('#canvas').focus();page.keyboard.press('Space')
   bad=[x for x in logs[kind] if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
   assert not bad and not errors[kind],(kind,bad,errors[kind])
   context.close()
  browser.close()
finally:
 server.shutdown();(out/'browser-status.json').write_text(json.dumps(rows,indent=2));(out/'browser-console.json').write_text(json.dumps({'console':logs,'errors':errors},indent=2))
