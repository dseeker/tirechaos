#!/usr/bin/env python3
"""Tiny real WebGL diagnostic for the existing projected tire shadow.
Uses supplied official same-version Godot Web engine JS/WASM; no game PCK
or hosted service. Raw frames and exact proof retained. Requires playwright,
Pillow and numpy, with explicit browser runtime and Godot 4.8 binary.
"""
import argparse
import functools
import hashlib
import http.server
import json
from pathlib import Path
import shutil
import subprocess
import threading
import numpy as np
from PIL import Image
from playwright.sync_api import sync_playwright

ap=argparse.ArgumentParser(description=__doc__)
ap.add_argument('--godot',required=True,type=Path)
ap.add_argument('--browser',required=True,type=Path)
ap.add_argument('--engine-dir',required=True,type=Path,help='Same-version actual public Godot index.js and index.wasm; exact hashes checked')
ap.add_argument('--out',required=True,type=Path,help='New isolated empty directory')
a=ap.parse_args()
root=Path(__file__).resolve().parents[1];fixture=Path(__file__).with_name('web_shadow_shape_fixture')
work=a.out.resolve()
assert not work.exists() or not any(work.iterdir()),'Output must be new or empty'
work.mkdir(parents=True,exist_ok=True);project=work/'project';engine=work/'engine';captures=work/'captures'
for p in (project,engine,captures,project/'scripts',project/'shaders'):p.mkdir(parents=True,exist_ok=True)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
expected={'index.js':'c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16','index.wasm':'ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0'}
for name,digest in expected.items():
 source=(a.engine_dir/name).resolve();assert sha(source)==digest,f'Expected exact released engine bytes: {name}'
 (engine/name).symlink_to(source)
for name in ('project.godot','export_presets.cfg','fixture.tscn','fixture.gd'):shutil.copy2(fixture/name,project/name)
shutil.copy2(fixture/'index.html',engine/'index.html')
shutil.copy2(root/'scripts/web_stable_ground_shadows.gd',project/'scripts/web_stable_ground_shadows.gd')
shutil.copy2(root/'shaders/web_projected_ground_shadow.gdshader',project/'shaders/web_projected_ground_shadow.gdshader')
with (work/'import.log').open('w') as f:subprocess.run([str(a.godot),'--headless','--path',str(project),'--editor','--import','--quit'],stdout=f,stderr=subprocess.STDOUT,check=True,timeout=60)
with (work/'pack.log').open('w') as f:subprocess.run([str(a.godot),'--headless','--path',str(project),'--export-pack','Web',str(engine/'index.pck')],stdout=f,stderr=subprocess.STDOUT,check=True,timeout=60)
class Handler(http.server.SimpleHTTPRequestHandler):
 def end_headers(self):
  self.send_header('Cross-Origin-Opener-Policy','same-origin');self.send_header('Cross-Origin-Embedder-Policy','require-corp');super().end_headers()
 def log_message(self,*a):pass
server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Handler,directory=str(engine)))
thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start();rows={};error={}
try:
 with sync_playwright() as pw:
  browser=pw.chromium.launch(executable_path=str(a.browser),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
  for arm in ['default','active','negative']:
   ctx=browser.new_context(viewport={'width':640,'height':480},device_scale_factor=1);page=ctx.new_page();logs=[];page.on('console',lambda msg:logs.append(msg.text));page.on('pageerror',lambda e:logs.append(str(e)));target=captures/arm;target.mkdir()
   try:
    page.goto(f'http://127.0.0.1:{server.server_port}/index.html?arm={arm}',wait_until='domcontentloaded',timeout=30000)
    page.wait_for_function('()=>window.__shadowFixtureStatus?.ready || window.__fixtureError',timeout=65000)
    assert not page.evaluate('window.__fixtureError'),page.evaluate('window.__fixtureError')
    arm_rows=[]
    for i in range(10):
     page.evaluate('(i)=>{window.__shadowFixtureRequest=i}',i)
     page.wait_for_function('(i)=>window.__shadowFixtureStatus?.ready && window.__shadowFixtureStatus.phase===i',arg=i,timeout=14000)
     state=page.evaluate('window.__shadowFixtureStatus')
     assert state['renderer']=='gl_compatibility' and state['feature_web'] and state['active_bounds']==(arm=='active'),state
     assert state['snapshot']['hero_visible'] and state['snapshot']['backend']=='world_ground_projected_mesh' and not state['snapshot']['shadow_map_enabled'],state
     page.wait_for_timeout(120)
     file=target/f'{i:02}.png';page.locator('canvas').screenshot(path=str(file),timeout=10000)
     state['png_sha256']=sha(file);arm_rows.append(state)
    rows[arm]=arm_rows;print(arm,'actual frames',len(arm_rows),'engine',arm_rows[0]['engine'],'shape bounds',arm_rows[0]['active_bounds'],flush=True)
   except Exception as e:
    error[arm]=str(e);print(arm,'ERROR',e,flush=True)
   finally:
    (target/'console.log').write_text('\n'.join(logs));ctx.close()
  browser.close()
finally:
 server.shutdown();server.server_close();(captures/'proof.json').write_text(json.dumps({'pck_sha256':sha(engine/'index.pck'),'engine_js_sha256':sha(engine/'index.js'),'engine_wasm_sha256':sha(engine/'index.wasm'),'source_blob_sha256':sha(project/'scripts/web_stable_ground_shadows.gd'),'arms':rows,'errors':error},indent=2))
if error:raise SystemExit(1)
metrics={}
for arm in ['default','active','negative']:
 ims=[np.asarray(Image.open(captures/arm/f'{i:02}.png').convert('RGB')).astype(np.float64) for i in range(10)]
 assert all(im.shape==(480,640,3) for im in ims),'actual screenshot dimensions changed'
 counts=[];darkness=[]
 for im in ims:
  luma=np.dot(im,[.2126,.7152,.0722]);neutral=(im.max(axis=2)-im.min(axis=2))<18;mask=neutral&(luma<211)
  counts.append(int(mask.sum()));darkness.append(float((217-luma[mask]).sum()))
 metrics[arm]={'visible_shadow_pixels':counts,'integrated_neutral_darkness':darkness,'fixed_same_pose_changed_pixels':[int(np.any(im!=ims[0],axis=2).sum()) for im in ims[:7]],'translated_camera_same_pose_spin_delta_pixels':int(np.any(ims[7]!=ims[8],axis=2).sum()),'return_to_original_delta_pixels':int(np.any(ims[0]!=ims[9],axis=2).sum())}
assert all((captures/'default'/f'{i:02}.png').read_bytes()==(captures/'negative'/f'{i:02}.png').read_bytes() for i in range(10)),'explicit negative changed actual pixel output'
assert (captures/'default'/'00.png').read_bytes()==(captures/'active'/'00.png').read_bytes(),'candidate changed actual baseline orientation'
base=metrics['default'];candidate=metrics['active'];assert max(base['visible_shadow_pixels'][:7])/min(base['visible_shadow_pixels'][:7])>1.8 and max(base['fixed_same_pose_changed_pixels'])>2000,'old breathing not reproduced'
assert candidate['visible_shadow_pixels'][0]>1000 and all(x==candidate['visible_shadow_pixels'][0] for x in candidate['visible_shadow_pixels'][:7]) and max(candidate['fixed_same_pose_changed_pixels'])==0,'candidate must retain visible shadow and same-pose pixel stability'
assert base['translated_camera_same_pose_spin_delta_pixels']>2000 and candidate['translated_camera_same_pose_spin_delta_pixels']==0 and candidate['return_to_original_delta_pixels']==0,'moving camera comparison'
(captures/'pixel-review.json').write_text(json.dumps(metrics,indent=2)+'\n');print(json.dumps(metrics,indent=2))
