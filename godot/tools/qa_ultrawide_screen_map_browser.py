#!/usr/bin/env python3
"""Actual same-PCK public screen map: real controls, no physics/score injection."""
import functools,http.server,json,pathlib,sys,tempfile,threading,struct,math
from playwright.sync_api import sync_playwright
dist,out=pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2])
samples={};events=[];errors=[];defects=[]
out.mkdir(parents=True,exist_ok=True)
modes=[
(11,'descent_explore','10-atlas',('launch_controls','launch_button')),
(1,'avalanche','14-avalanche',('title_card','score_card','control_dock')),
(4,'chaos_creator','15-creator',('editor_panel','launch_button')),
(5,'tire_lab','16-tutorial',('launch_button','metrics_label')),
(2,'tire_bowling','17-bowling',('dock_panel','shot_button','power_slider')),
(3,'tire_curling','18-curling',('dock_panel','shot_button','power_slider')),
(7,'ring_toss','19-ring-toss',('trial_controls','launch_button','power_slider')),
(8,'tire_golf','20-golf',('trial_controls','launch_button','power_slider')),
(6,'dizzy_derby','21-dizzy-derby',('trial_controls','launch_button','power_slider')),
(9,'avalanche_artist','22-avalanche-artist',('trial_controls','launch_button','power_slider')),
(10,'speed_demon','23-speed-demon',('trial_controls','launch_button','power_slider'))]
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
                page=browser.new_page(viewport={'width':1280 if active else 1680,'height':720},device_scale_factor=1)
                page.on('console',lambda msg:events.append(f'{arm} {msg.type}: {msg.text}'))
                page.on('pageerror',lambda e:errors.append(str(e)))
                page.on('requestfailed',lambda r:errors.append(f'{r.url}: {r.failure}'))
                page.on('response',lambda r:errors.append(f'{r.status} {r.url}') if r.status>=400 else None)
                record={};samples[arm]=record
                def persist():
                    (out/'browser-records.json').write_text(json.dumps(samples,indent=2))
                    (out/'console.log').write_text('\n'.join(events+errors))
                    (out/'layout-findings.json').write_text(json.dumps(defects,indent=2))
                def wait(expr,label):
                    page.wait_for_function(expr,timeout=420000)
                    s=page.evaluate('window.__tireChaosStatus');record[label]=s
                    print(arm,label,json.dumps(s),flush=True);persist();return s
                def shot(label,expected_width=1680):
                    path=out/f'{arm}-{label}.png'
                    page.screenshot(path=str(path),timeout=120000)
                    png=path.read_bytes()[:24]
                    assert png[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',png[16:24])==(expected_width,720)
                def point(logical,status):
                    r=page.locator('#canvas').bounding_box();v=status['map_viewport']
                    scale=min(r['width']/v[0],r['height']/v[1])
                    return (r['x']+(r['width']-v[0]*scale)/2+logical[0]*scale,r['y']+(r['height']-v[1]*scale)/2+logical[1]*scale)
                def click(logical,status):page.mouse.click(*point(logical,status))
                def center(rect):return [rect[0]+rect[2]/2,rect[1]+rect[3]/2]
                def check_hero(s,wide):
                    h=s['map_hero'];assert h['source']==[1024,284] and s['map_mode_focus']==0
                    assert (0.20<h['anchor_left']<.40 and h['visible_source_y'][0]/h['source'][1]<62/356) if wide else abs(h['anchor_left'])<.00001,h
                    assert all(inside(h[k],s['map_viewport']) for k in ('hero','cta','title')),h
                def check_controls(s,keys,label):
                    for key in keys:
                        if key not in s['map_controls']:
                            defects.append({'surface':label,'missing':key});continue
                        c=s['map_controls'][key]
                        if c['visible'] and not inside(c['rect'],s['map_viewport']):
                            defects.append({'surface':label,'control':key,'rect':c['rect'],'viewport':s['map_viewport']})
                def open_hub():
                    page.locator('#canvas').focus();page.keyboard.press('F8')
                    return wait('()=>window.__tireChaosStatus?.map_hub_visible===true && window.__tireChaosStatus?.map_mode_focus===0','hub-reopened-'+str(len(record)))
                def focus_mode(h,target):
                    for i in range(15):
                        focus=h['map_mode_focus']
                        if focus==target:return h
                        page.keyboard.press('Tab')
                        h=wait(f'()=>window.__tireChaosStatus?.map_mode_focus!=={focus} || window.__tireChaosStatus?.frame>{h["frame"]}+3','focus-'+str(target)+'-'+str(i)+'-'+str(len(record)))
                    assert h['map_mode_focus']==target,h
                    return h
                def choose(target,path):
                    hub=open_hub()
                    focus_mode(hub,target);page.keyboard.press('Enter')
                    return wait(f'()=>window.__tireChaosStatus?.scene?.endsWith({json.dumps(path+".tscn")}) && window.__tireChaosStatus?.map_hub_visible===false && window.__tireChaosStatus?.map_viewport?.[0]>2099','scene-'+path)
                try:
                    page.goto(f'http://127.0.0.1:{server.server_port}/tirechaos/?qa=1'+('&ultrawide-review=1' if active else ''),wait_until='domcontentloaded',timeout=60000)
                    page.locator('#play').click(timeout=15000)
                    s=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && !!window.__tireChaosStatus?.map_controls?.launch_controls','career-ready')
                    assert s['renderer']=='gl_compatibility' and s['map_ultra_active']==active
                    assert s['map_viewport']==[1600,900],s
                    hub=open_hub()
                    hub=wait('()=>!!window.__tireChaosStatus?.map_hero && window.__tireChaosStatus?.map_mode_focus===0','hero-legacy-normal')
                    check_hero(hub,False)
                    if not active:
                        shot('00-hero-wide',1680)
                        page.keyboard.press('Escape')
                        wait('()=>window.__tireChaosStatus?.map_hub_visible===false','back-from-legacy-hero')
                        continue
                    shot('01-hero-normal',1280)
                    page.set_viewport_size({'width':1680,'height':720})
                    hub=wait('()=>window.innerWidth===1680 && window.__tireChaosStatus?.map_viewport?.[0]>2099 && window.__tireChaosStatus?.map_hero?.anchor_left>.20','hero-wide')
                    check_hero(hub,True);shot('00-hero-wide')
                    hub=focus_mode(hub,10);shot('02-hub-lower')
                    page.keyboard.press('Escape')
                    s=wait('()=>window.__tireChaosStatus?.map_hub_visible===false && window.__tireChaosStatus?.state==="READY"','back-ready')
                    check_controls(s,('launch_controls','launch_button','power_slider','aim_slider','objective_column'),'descent')
                    shot('03-descent-ready')
                    page.keyboard.press('Escape')
                    wait('()=>window.__tireChaosStatus?.map_pause_visible===true','pause-menu');shot('04-pause-menu')
                    page.keyboard.press('Escape')
                    wait('()=>window.__tireChaosStatus?.map_pause_visible===false','pause-closed')
                    page.keyboard.press('F12')
                    wait('()=>window.__tireChaosStatus?.settings_visible===true','settings');shot('05-settings')
                    page.keyboard.press('F12')
                    wait('()=>window.__tireChaosStatus?.settings_visible===false','settings-closed')
                    page.locator('#canvas').focus();page.keyboard.press('g')
                    s=wait('()=>window.__tireChaosStatus?.career_garage_visible===true && window.__tireChaosStatus?.map_garage_columns===3','garage')
                    assert all(inside(r,s['map_viewport']) for r in s['map_garage_rects']),s
                    shot('06-garage-style')
                    initial=s['map_garage_focus'];assert initial==0
                    page.keyboard.press('ArrowRight')
                    wait('()=>window.__tireChaosStatus?.map_garage_focus===1','garage-focus')
                    page.keyboard.press('Enter')
                    s=wait('()=>window.__tireChaosStatus?.map_garage_inspected===1','garage-inspected');shot('07-garage-inspect')
                    for tab,label in ((1,'08-garage-fitting'),(2,'09-garage-specs')):
                        click(s['map_garage_tabs'][tab],s)
                        s=wait(f'()=>window.__tireChaosStatus?.map_garage_tab==={tab}',label);shot(label)
                    page.keyboard.press('Escape')
                    wait('()=>window.__tireChaosStatus?.career_garage_visible===false','garage-closed')
                    for mode,path,label,keys in modes:
                        s=choose(mode,path)
                        if mode==11:
                            s=wait('()=>window.__tireChaosStatus?.map_atlas_visible===true && !!window.__tireChaosStatus?.map_atlas_mountain','atlas-ready')
                            assert all(inside(r,s['map_viewport']) for r in s['map_atlas_rects']),s
                            shot(label)
                            click(s['map_atlas_mountain'],s)
                            s=wait('()=>window.__tireChaosStatus?.map_atlas_choice===true','atlas-mountains');shot('11-atlas-mountains')
                            page.keyboard.press('Escape')
                            s=wait('()=>window.__tireChaosStatus?.map_atlas_visible===true && window.__tireChaosStatus?.map_atlas_choice===false','atlas-choice-close')
                            click(s['map_atlas_tire'],s)
                            s=wait('()=>window.__tireChaosStatus?.map_atlas_choice===true','atlas-tires');shot('12-atlas-tires')
                            page.keyboard.press('Escape')
                            wait('()=>window.__tireChaosStatus?.map_atlas_choice===false','atlas-tire-close')
                            page.keyboard.press('Escape')
                            s=wait('()=>window.__tireChaosStatus?.map_atlas_visible===false','atlas-closed')
                            check_controls(s,keys,'exploration-ready');shot('13-exploration-ready')
                        else:
                            # Wait for the mode's real control dock to exist and be laid out.
                            condition=' && '.join(f'!!window.__tireChaosStatus?.map_controls?.{k}' for k in keys)
                            s=wait(f'()=>window.__tireChaosStatus?.scene?.endsWith({json.dumps(path+".tscn")}) && {condition}',label)
                            check_controls(s,keys,label);shot(label)
                    returned=choose(0,'descent_next_gen')
                    assert returned['state']=='READY' and returned['map_ultra_active']
                finally:
                    try:record['last_observed']=page.evaluate('window.__tireChaosStatus')
                    except Exception:pass
                    persist();page.close()
            # At ordinary 16:9 the optional hero is exact legacy, including art
            # geometry, original source, CTA and title (same logical canvas).
            base=samples['baseline']['hero-legacy-normal']['map_hero'];normal=samples['active']['hero-legacy-normal']['map_hero']
            for k in ('anchor_left','source','visible_source_y','hero','cta','title'):
                if isinstance(base[k],list):assert math.dist(base[k],normal[k])<.1,(k,base[k],normal[k])
                else:assert abs(base[k]-normal[k])<.00001
            # Existing hero drift is time-dependent (±7 logical pixels); preserve size and y.
            assert math.dist(base['art'][1:],normal['art'][1:])<.1 and abs(base['art'][0]-normal['art'][0])<=14.1
            invalid=[x for x in events if any(y in x.lower() for y in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
            assert not errors and not invalid,(errors,invalid)
            assert not defects,defects
            browser.close()
    finally:server.shutdown()
