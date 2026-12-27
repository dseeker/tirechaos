#!/usr/bin/env python3
"""Actual Chromium canvas UI, no game-state writes or synthetic score."""
import functools,http.server,json,pathlib,sys,tempfile,threading
from playwright.sync_api import sync_playwright
dist,out,arm=pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2]),sys.argv[3]
candidate=arm=="candidate"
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
            def inside(box,viewport):
                return box[0]>=-2 and box[1]>=-2 and box[0]+box[2]<=viewport[0]+2 and box[1]+box[3]<=viewport[1]+2
            def check_ready(d):
                assert d['renderer']=='gl_compatibility' and d['hud_review_active']==candidate
                assert d['hud_launch_enabled'] and all(inside(d[k],d['hud_viewport']) for k in ('hud_objective_rect','hud_launch_rect','hud_power_rect','hud_aim_rect','hud_fire_rect')),d
            try:
                page.goto(f'http://127.0.0.1:{server.server_port}/tirechaos/?qa=1'+('&hud-motion-review=1' if candidate else ''),wait_until='domcontentloaded',timeout=60000)
                page.locator('#play').click(timeout=15000)
                d=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && !!window.__tireChaosStatus?.hud_power_center','ready-small')
                check_ready(d);shot('00-ready-960x540')
                page.set_viewport_size({'width':1440,'height':620})
                d=wait('()=>window.__tireChaosStatus?.state==="READY" && window.innerWidth===1440 && !!window.__tireChaosStatus?.hud_power_center','ready-ultrawide')
                check_ready(d);shot('01-ready-ultrawide')
                page.set_viewport_size({'width':960,'height':540})
                d=wait('()=>window.__tireChaosStatus?.state==="READY" && window.innerWidth===960 && !!window.__tireChaosStatus?.hud_power_center','ready-restored')
                click(*d['hud_power_center'])
                page.keyboard.press('Home')
                d=wait('()=>Math.abs(window.__tireChaosStatus?.hud_power-window.__tireChaosStatus?.hud_power_min)<.001','minimum-power')
                page.keyboard.press('End')
                d=wait('()=>Math.abs(window.__tireChaosStatus?.hud_power-window.__tireChaosStatus?.hud_power_max)<.001','maximum-power')
                assert d['hud_power']>d['hud_power_min']
                click(*d['hud_aim_center'])
                d=wait('()=>window.__tireChaosStatus?.hud_focus==="aim"','aim-focused')
                original=d['hud_aim']
                direction='ArrowLeft' if original>179. else 'ArrowRight'
                page.keyboard.press(direction)
                d=wait(f'()=>Math.abs(window.__tireChaosStatus?.hud_aim-({original}))>.01','aim-adjusted')
                page.keyboard.press('ArrowRight' if direction=='ArrowLeft' else 'ArrowLeft')
                d=wait(f'()=>Math.abs(window.__tireChaosStatus?.hud_aim-({original}))<.01','aim-restored')
                shot('02-real-launch-controls')
                click(*d['hud_fire_center'])
                moving=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>4','actual-roll')
                assert moving['tire_speed']>0 and moving['hud_review_active']==candidate
                if candidate:
                    assert moving['hud_visual']['displayed_speed']>0
                    assert abs(moving['hud_visual']['displayed_speed']-moving['tire_speed']*3.6)<2
                shot('03-actual-rolling')
                click(*moving['settings_button_center'])
                d=wait('()=>window.__tireChaosStatus?.settings_visible===true && !!window.__tireChaosStatus?.settings_reduce_center','settings')
                if not d['settings_reduce_motion']:
                    click(*d['settings_reduce_center'])
                    d=wait('()=>window.__tireChaosStatus?.settings_reduce_motion===true','reduce-on')
                page.keyboard.press('F12')
                d=wait('()=>window.__tireChaosStatus?.settings_visible===false','settings-closed')
                if candidate:
                    d=wait('()=>window.__tireChaosStatus?.hud_visual?.reduced===true','actual-reduced')
                    assert d['hud_visual']['impact_pulse']==0 and d['hud_visual']['score_pulse']==0 and abs(d['hud_visual']['displayed_speed']-d['hud_visual']['gauge_speed'])<.001
                page.locator('#canvas').focus();page.keyboard.press('F8')
                hub=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true','mode-hub')
                for i in range(18):
                    focus=hub['mode_focus_index']
                    if focus==1:break
                    page.keyboard.press('Tab')
                    hub=wait(f'()=>window.__tireChaosStatus?.mode_focus_index!=={focus} || window.__tireChaosStatus?.frame>{hub["frame"]}+3',f'mode-focus-{i}')
                assert hub['mode_focus_index']==1,hub
                page.keyboard.press('Enter')
                storm=wait('()=>window.__tireChaosStatus?.scene?.endsWith("avalanche.tscn") && window.__tireChaosStatus?.phase==="PLANNING" && !!window.__tireChaosStatus?.storm_example_center','storm-planning')
                assert storm['hud_review_active']==candidate and storm['storm_center_clear']
                assert all(inside(storm[k],storm['hud_viewport']) for k in ('storm_title_rect','storm_score_rect','storm_dock_rect')),storm
                shot('04-avalanche-planning')
                click(*storm['storm_example_center'])
                storm=wait('()=>window.__tireChaosStatus?.storm_layout_items>0','storm-example')
                click(*storm['storm_preview_center'])
                storm=wait('()=>window.__tireChaosStatus?.storm_released>0 && window.__tireChaosStatus?.storm_preview===true','storm-physical-preview')
                assert storm['storm_center_clear'] and storm['storm_dock_alpha']==1.0,storm
                shot('05-avalanche-preview')
                camera=storm['storm_camera']
                page.keyboard.press('c')
                storm=wait(f'()=>window.__tireChaosStatus?.storm_camera!=={json.dumps(camera)}','storm-camera-changed')
                page.keyboard.press('F8')
                hub=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true','storm-main-menu')
                assert hub['mode_focus_index']==0
                page.keyboard.press('Enter')
                ready=wait('()=>window.__tireChaosStatus?.scene?.endsWith("descent_next_gen.tscn") && window.__tireChaosStatus?.state==="READY"','back-to-descent')
                assert ready['hud_review_active']==candidate
                invalid=[x for x in events if any(y in x.lower() for y in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                assert not errors and not invalid,(errors,invalid)
            finally:
                try:samples['last_observed']=page.evaluate('window.__tireChaosStatus')
                except Exception:pass
                (out/'browser-records.json').write_text(json.dumps(samples,indent=2))
                (out/'console.log').write_text('\n'.join(events+errors))
                browser.close()
    finally:server.shutdown()
