#!/usr/bin/env python3
"""Real browser pointer / keyboard fallback with upstream Sky3D installed in source checkout."""
import functools,http.server,json,pathlib,sys,tempfile,threading
from playwright.sync_api import sync_playwright
dist,out,profile=pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2]),sys.argv[3]
# Binary packs retain a plaintext file index; native geographic bin payload is not included.
pack=(dist/'index.pck').read_bytes()
for n in (b'addons/sky_3d/assets/thirdparty/textures/milkyway/Milkyway.jpg',b'addons/sky_3d/assets/thirdparty/textures/milkyway/StarField.jpg',b'addons/sky_3d/assets/thirdparty/textures/moon/MoonMap.png',b'addons/sky_3d/shaders/SkyMaterial.gdshader',b'addons/sky_3d/src/SkyDome.gd'):
    assert n not in pack,n
del pack
expected='res://scripts/caldera_eroded_region.gd' if profile=='world-preview' else 'res://scripts/caldera_region.gd'
events=[];errors=[];samples={}
with tempfile.TemporaryDirectory() as td:
    pathlib.Path(td,'tirechaos').symlink_to(dist.resolve(),target_is_directory=True)
    server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=td))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
            page=browser.new_page(viewport={'width':960,'height':540},device_scale_factor=1)
            page.on('console',lambda msg:events.append(f'{msg.type}: {msg.text}'))
            page.on('pageerror',lambda e:errors.append(str(e)))
            page.on('requestfailed',lambda r:errors.append(f'{r.url}: {r.failure}'))
            page.on('response',lambda r:errors.append(f'{r.status} {r.url}') if r.status>=400 else None)
            def wait(pred,label):
                page.wait_for_function(pred,timeout=420000)
                d=page.evaluate('window.__tireChaosStatus');samples[label]=d;print(label,json.dumps(d),flush=True);return d
            def shot(label): page.screenshot(path=str(out/f'{label}.png'),timeout=120000)
            def click(u,v):
                r=page.locator('#canvas').bounding_box();page.mouse.click(r['x']+u*r['width'],r['y']+v*r['height'])
            try:
                page.goto(f'http://127.0.0.1:{server.server_port}/tirechaos/?qa=1',wait_until='domcontentloaded',timeout=60000)
                page.locator('#play').click(timeout=15000)
                ready=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0','ready')
                assert ready['renderer']=='gl_compatibility' and ready['sky3d_active'] is False and 'sky_3d' not in ready['sky_backend']
                assert ready['world_preview_active']==(profile=='world-preview')
                assert not any('tajogaite' in f for f in ready['world_preview_flags'])
                page.locator('#canvas').focus();page.keyboard.press('F8')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible===true','hub')
                page.keyboard.type('chaosdev',delay=80)
                garage=wait('()=>window.__tireChaosStatus?.developer_mode===true && window.__tireChaosStatus?.garage_visible===true && !!window.__tireChaosStatus?.garage_load_center_normalized','garage')
                assert garage['garage_available_stages']==[True]*6,garage
                shot('01-garage')
                click(*garage['garage_stage_center_normalized'])
                popup=wait('()=>window.__tireChaosStatus?.garage_stage_popup_visible===true','stage-dropdown-open')
                shot('01b-stage-popup')
                # Actual SwiftShader frames can be about 1 FPS: await actual
                # focused-item state after each real keyboard event.
                for i in range(8):
                    focus=popup['garage_stage_popup_focus']
                    if focus==3:break
                    direction='ArrowDown' if focus<0 or focus<3 else 'ArrowUp'
                    page.keyboard.press(direction)
                    popup=wait(f'()=>window.__tireChaosStatus?.garage_stage_popup_focus!=={focus}',f'stage-focus-{i}')
                assert popup['garage_stage_popup_focus']==3,popup
                page.keyboard.press('Enter')
                picked=wait('()=>window.__tireChaosStatus?.garage_selected_stage===3','picked-caldera')
                shot('02-caldera-selected')
                click(*picked['garage_load_center_normalized'])
                current=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.biome===3 && window.__tireChaosStatus?.garage_visible===false','caldera')
                assert current['terrain_variant']==expected,current
                assert current['world_instance_id']!=ready['world_instance_id'] and current['world_targets']>0,current
                assert current['sky3d_active'] is False and 'sky_3d' not in current['sky_backend']
                shot('03-caldera-ready')
                page.locator('#canvas').focus();page.keyboard.press('Space')
                moving=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4','caldera-moving')
                assert moving['terrain_variant']==expected and moving['tire_speed']>0 and moving['sky3d_active'] is False,moving
                shot('04-caldera-moving')
                invalid=[x for x in events if any(y in x.lower() for y in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                assert not errors and not invalid,(errors,invalid)
            finally:
                try:samples['last_observed']=page.evaluate('window.__tireChaosStatus')
                except Exception:pass
                (out/'browser-records.json').write_text(json.dumps(samples,indent=2))
                (out/'console.log').write_text('\n'.join(events+errors))
                browser.close()
    finally:server.shutdown()
