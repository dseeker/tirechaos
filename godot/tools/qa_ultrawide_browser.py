#!/usr/bin/env python3
"""Actual Chromium canvas public QA of optional horizontal expansion, same PCK.
Read-only engine status plus actual pointer/keyboard; no game-state writes."""
import functools,http.server,json,pathlib,sys,tempfile,threading,math,struct
from playwright.sync_api import sync_playwright
dist,out=pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2])
samples={};events=[];errors=[]
out.mkdir(parents=True,exist_ok=True)
def near(a,b,t=.11): return abs(a-b)<t
def inside(box,viewport):
    return box[0]>=-2 and box[1]>=-2 and box[0]+box[2]<=viewport[0]+2 and box[1]+box[3]<=viewport[1]+2
with tempfile.TemporaryDirectory() as td:
    pathlib.Path(td,'tirechaos').symlink_to(dist.resolve(),target_is_directory=True)
    server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=td))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
            for active in (False,True):
                arm='active' if active else 'baseline'
                page=browser.new_page(viewport={'width':1280,'height':720},device_scale_factor=1)
                page.on('console',lambda msg:events.append(f'{arm} {msg.type}: {msg.text}'))
                page.on('pageerror',lambda e:errors.append(str(e)))
                page.on('requestfailed',lambda r:errors.append(f'{r.url}: {r.failure}'))
                page.on('response',lambda r:errors.append(f'{r.status} {r.url}') if r.status>=400 else None)
                record={};samples[arm]=record
                def wait(expr,label):
                    page.wait_for_function(expr,timeout=420000)
                    s=page.evaluate('window.__tireChaosStatus');record[label]=s
                    print(arm,label,json.dumps(s),flush=True)
                    (out/'browser-records.json').write_text(json.dumps(samples,indent=2))
                    return s
                def shot(label,expected_width):
                    path=out/f'{arm}-{label}.png'
                    page.screenshot(path=str(path),timeout=120000)
                    png=path.read_bytes()[:24]
                    assert png[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',png[16:24])==(expected_width,720)
                def point(logical,status):
                    r=page.locator('#canvas').bounding_box();v=status['ultra_viewport']
                    scale=min(r['width']/v[0],r['height']/v[1])
                    return (r['x']+(r['width']-v[0]*scale)/2+logical[0]*scale,r['y']+(r['height']-v[1]*scale)/2+logical[1]*scale)
                def click(logical,status):page.mouse.click(*point(logical,status))
                def center(rect):return [rect[0]+rect[2]/2,rect[1]+rect[3]/2]
                def ready(s,width):
                    assert s['renderer']=='gl_compatibility' and s['ultra_active']==active
                    assert near(s['ultra_viewport'][0],width,1.1) and near(s['ultra_viewport'][1],900,1.1),s
                    assert all(inside(s[k],s['ultra_viewport']) for k in ('ultra_objective_rect','ultra_launch_rect','ultra_power_rect','ultra_aim_rect','ultra_fire_rect')),s
                try:
                    page.goto(f'http://127.0.0.1:{server.server_port}/tirechaos/?qa=1'+('&ultrawide-review=1' if active else ''),wait_until='domcontentloaded',timeout=60000)
                    page.locator('#play').click(timeout=15000)
                    s=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && !!window.__tireChaosStatus?.ultra_power_rect','ready-16x9')
                    ready(s,1600)
                    page.set_viewport_size({'width':1680,'height':720})
                    width=2100 if active else 1600
                    s=wait(f'()=>window.innerWidth===1680 && window.__tireChaosStatus?.state==="READY" && Math.abs(window.__tireChaosStatus.ultra_viewport?.[0]-{width})<1.1 && window.__tireChaosStatus.frame>{s["frame"]}+3','ready-physical-ultrawide')
                    ready(s,width)
                    assert near(s['ultra_projection']['fov'],record['ready-16x9']['ultra_projection']['fov'],.01)
                    assert near(s['ultra_projection']['vertical_sample_deg'],record['ready-16x9']['ultra_projection']['vertical_sample_deg'],.01)
                    r=page.locator('#canvas').bounding_box()
                    assert near(r['width'],1680,1.1) and near(r['height'],720,1.1),r
                    shot('00-ready',1680)
                    if active:
                        page.locator('#canvas').focus();page.keyboard.press('g')
                        s=wait('()=>window.__tireChaosStatus?.career_garage_visible===true && window.__tireChaosStatus?.ultra_garage_columns===3','garage')
                        assert all(inside(s[k],s['ultra_viewport']) for k in ('ultra_garage_catalog','ultra_garage_hero','ultra_garage_footer')),s
                        assert s['ultra_garage_focus']>=0
                        focus=s['ultra_garage_focus'];page.keyboard.press('ArrowRight')
                        s=wait(f'()=>window.__tireChaosStatus?.ultra_garage_focus>=0 && window.__tireChaosStatus.ultra_garage_focus!=={focus}','garage-keyboard')
                        shot('01-garage',1680)
                        page.keyboard.press('Escape')
                        s=wait('()=>window.__tireChaosStatus?.career_garage_visible===false','garage-closed')
                    click(center(s['ultra_power_rect']),s)
                    page.keyboard.press('Home')
                    s=wait('()=>window.__tireChaosStatus?.ultra_focus==="power" && Math.abs(window.__tireChaosStatus.ultra_power-2)<.01','keyboard-min')
                    page.keyboard.press('ArrowRight')
                    s=wait('()=>Math.abs(window.__tireChaosStatus?.ultra_power-2.1)<.01','keyboard-power')
                    base_power=s['ultra_power'];base_aim=s['ultra_aim']
                    start=[s['ultra_viewport'][0]*.5,s['ultra_viewport'][1]*.46]
                    x,y=point(start,s)
                    page.mouse.move(x,y);page.mouse.down()
                    s=wait('()=>window.__tireChaosStatus?.ultra_dragging===true','drag-start')
                    assert math.dist(s['ultra_drag_start'],start)<2,s
                    page.mouse.move(x+32,y-24,steps=4)
                    want_power=min(14,max(2,base_power+1.35))
                    want_aim=(base_aim+8)%360 if s['ultra_radial'] else min(180,max(-180,base_aim+8))
                    s=wait(f'()=>Math.abs(window.__tireChaosStatus?.ultra_power-{want_power})<.11 && Math.abs(window.__tireChaosStatus.ultra_aim-{want_aim})<.11','drag-adjust')
                    page.mouse.up()
                    s=wait('()=>window.__tireChaosStatus?.state==="RUNNING" && window.__tireChaosStatus?.distance>.15 && window.__tireChaosStatus?.tire_speed>0','actual-roll')
                    shot('02-rolling',1680)
                    if not active:continue
                    page.locator('#canvas').focus();page.keyboard.press('F8')
                    hub=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && window.__tireChaosStatus?.ultra_mode_focus===0','mode-hub')
                    shot('03-mode-hub',1680)
                    for i in range(20):
                        focus=hub['ultra_mode_focus']
                        if focus==1:break
                        page.keyboard.press('Tab')
                        hub=wait(f'()=>window.__tireChaosStatus?.ultra_mode_focus!=={focus} || window.__tireChaosStatus?.frame>{hub["frame"]}+3',f'mode-focus-{i}')
                    assert hub['ultra_mode_focus']==1,hub
                    page.keyboard.press('Enter')
                    storm=wait('()=>window.__tireChaosStatus?.scene?.endsWith("avalanche.tscn") && window.__tireChaosStatus?.phase==="PLANNING" && !!window.__tireChaosStatus?.ultra_clear','storm-planning')
                    assert storm['ultra_active'] and storm['ultra_viewport'][0]>2099 and storm['ultra_storm_center_clear']
                    assert all(inside(storm[k],storm['ultra_viewport']) for k in ('ultra_storm_title','ultra_storm_score','ultra_storm_dock')),storm
                    shot('04-storm-planning',1680)
                    click(storm['ultra_clear'],storm)
                    storm=wait('()=>window.__tireChaosStatus?.ultra_storm_layout?.length===0 && !!window.__tireChaosStatus?.ultra_storm_pick','storm-clear')
                    # Wait for the planning orbit to settle before selecting a measured ray.
                    previous=storm['frame']
                    storm=wait(f'()=>window.__tireChaosStatus?.frame>{previous}+8 && !!window.__tireChaosStatus?.ultra_storm_pick','storm-stable-ray')
                    expected=storm['ultra_storm_site'];click(storm['ultra_storm_pick'],storm)
                    storm=wait('()=>window.__tireChaosStatus?.ultra_storm_layout?.length===1','storm-ray-placement')
                    entry=storm['ultra_storm_layout'][0]
                    assert math.dist([entry['x'],entry['z']],expected)<.01,storm
                    shot('05-storm-pointer',1680)
                    click(storm['ultra_example'],storm)
                    storm=wait('()=>window.__tireChaosStatus?.ultra_storm_layout?.length>1','storm-example')
                    click(storm['ultra_preview'],storm)
                    storm=wait('()=>window.__tireChaosStatus?.ultra_storm_released>0 && window.__tireChaosStatus?.ultra_storm_preview===true','storm-physical-preview')
                    shot('06-storm-preview',1680)
                    camera=storm['ultra_storm_camera'];page.keyboard.press('c')
                    storm=wait(f'()=>window.__tireChaosStatus?.ultra_storm_camera!=={json.dumps(camera)}','storm-camera-changed')
                    page.keyboard.press('F8')
                    hub=wait('()=>window.__tireChaosStatus?.mode_hub_visible===true && window.__tireChaosStatus?.ultra_mode_focus===0','storm-main-menu')
                    page.keyboard.press('Enter')
                    wait('()=>window.__tireChaosStatus?.scene?.endsWith("descent_next_gen.tscn") && window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.ultra_active===true','back-to-descent')
                finally:
                    try:record['last_observed']=page.evaluate('window.__tireChaosStatus')
                    except Exception:pass
                    (out/'browser-records.json').write_text(json.dumps(samples,indent=2))
                    (out/'console.log').write_text('\n'.join(events+errors))
                    page.close()
            before=samples['baseline']['drag-adjust'];after=samples['active']['drag-adjust']
            assert near(before['ultra_power'],after['ultra_power'],.001) and near(before['ultra_aim'],after['ultra_aim'],.001),(before,after)
            a=samples['baseline']['ready-physical-ultrawide']['ultra_projection'];b=samples['active']['ready-physical-ultrawide']['ultra_projection']
            assert near(a['fov'],b['fov'],.01) and near(a['vertical_sample_deg'],b['vertical_sample_deg'],.01),(a,b)
            invalid=[x for x in events if any(y in x.lower() for y in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
            assert not errors and not invalid,(errors,invalid)
            browser.close()
    finally:server.shutdown()
