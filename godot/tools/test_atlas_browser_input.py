#!/usr/bin/env python3
"""Actual exported WebGL canvas pointer/scroll review; observer is read-only."""
import argparse, functools, http.server, json, shutil, tempfile, threading, time
from pathlib import Path
from playwright.sync_api import sync_playwright
p=argparse.ArgumentParser();p.add_argument('--dist',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=True)
events=[];notes=[]
def note(s):notes.append(s);print(s,flush=True)
with tempfile.TemporaryDirectory() as tmp:
    Path(tmp,'tirechaos').symlink_to(a.dist.resolve(),target_is_directory=True)
    server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        with sync_playwright() as pw:
            chrome=shutil.which('google-chrome') or shutil.which('chromium')
            browser=pw.chromium.launch(executable_path=chrome,headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
            page=browser.new_page(viewport={'width':960,'height':540},device_scale_factor=1)
            page.on('console',lambda msg:events.append(f'{msg.type}: {msg.text}'))
            page.on('pageerror',lambda error:events.append(f'pageerror: {error}'))
            page.on('requestfailed',lambda request:events.append(f'requestfailed: {request.url} {request.failure}'))
            def state():return page.evaluate('window.__atlasQa')
            def wait(expr,timeout=90000):
                page.wait_for_function('window.__atlasQa && ('+expr+')',timeout=timeout)
                return state()
            def center(r):
                box=page.locator('#canvas').bounding_box();assert box and len(r)==4,r
                return box['x']+(r[0]+r[2]/2)*box['width'],box['y']+(r[1]+r[3]/2)*box['height']
            def inside(inner,outer):
                x,y=inner[0]+inner[2]/2,inner[1]+inner[3]/2
                return outer[0]<x<outer[0]+outer[2] and outer[1]<y<outer[1]+outer[3]
            def click(r):page.mouse.click(*center(r));page.wait_for_timeout(450)
            def wheel(r,direction):
                page.mouse.move(*center(r));page.mouse.wheel(0,direction*300);page.wait_for_timeout(450)
            def reveal(item,scroll,guard=None):
                for _ in range(18):
                    s=state();r=item(s);c=scroll(s)
                    if guard:assert guard(s),'scroll changed selected draft'
                    if inside(r,c):return r
                    wheel(c,1 if r[1]+r[3]/2>c[1]+c[3] else -1)
                raise AssertionError('target not revealed by actual wheel')
            def enclosed(r):return len(r)==4 and min(r[0],r[1])>=-.002 and r[0]+r[2]<=1.002 and r[1]+r[3]<=1.002
            def shot(name):page.screenshot(path=str(a.out/(name+'.png')))
            page.goto(f'http://127.0.0.1:{server.server_port}/tirechaos/?qa=1',wait_until='domcontentloaded',timeout=60000)
            shot('00-web-play-shell')
            page.locator('#play').click(timeout=15000)
            wait('window.__atlasQa.renderer==="gl_compatibility" && window.__tireChaosStatus?.state==="READY"',120000)
            page.locator('#canvas').focus();page.keyboard.press('F8')
            wait('window.__atlasQa.hub')
            click(reveal(lambda s:s['explore_card'],lambda s:s['hub_scroll']))
            s=wait('window.__atlasQa.atlas && window.__atlasQa.stage===0')
            assert s['read_only'] and s['tire_count']==15
            assert all(enclosed(s[k]) for k in ['zoom','fit','confirm','return']),s
            note('PASS actual exported Web menu -> Irish atlas, fully visible map controls at 960x540')
            shot('01-web-atlas960')
            old=s['tire'];id0=s['career_id'];at=s['position']
            click(s['tire_button'])
            s=wait('window.__atlasQa.chooser')
            note('PASS actual browser mouse opens same-layer tire chooser')
            shot('02-web-chooser')
            last=reveal(lambda s:s['rows'][14],lambda s:s['choice_scroll'],lambda s:s['tire']==old and s['chooser'])
            assert state()['scroll_value']>0 and state()['tire']==old
            note('PASS actual browser wheel reveals largest tire without selecting it')
            shot('03-web-list-scroll')
            click(last)
            s=wait('window.__atlasQa.tire===14 && !window.__atlasQa.chooser')
            assert s['career_id']==id0 and max(abs(x-y) for x,y in zip(s['position'],at))<.01
            note('PASS actual browser mouse chooses largest tire draft only')
            click(s['previous']);s=wait('window.__atlasQa.tire===13')
            click(s['stage_button']);wait('window.__atlasQa.chooser')
            click(reveal(lambda s:s['rows'][1],lambda s:s['choice_scroll']))
            s=wait('window.__atlasQa.mountain===1 && !window.__atlasQa.chooser')
            click(s['load']);s=wait('window.__atlasQa.atlas && window.__atlasQa.stage===1',120000)
            assert s['read_only']
            note('PASS actual browser mountain selection and Load Mountain reaches Highland')
            page.set_viewport_size({'width':800,'height':450});page.wait_for_timeout(1500)
            s=state();assert all(enclosed(s[k]) for k in ['zoom','fit','confirm','return']),s
            shot('04-web-highland800')
            z=s['zoom'];box=page.locator('#canvas').bounding_box()
            page.mouse.click(box['x']+(z[0]+z[2]*.4)*box['width'],box['y']+(z[1]+z[3]/2)*box['height'])
            s=wait('window.__atlasQa.zoom_value>1')
            click(s['fit']);wait('window.__atlasQa.zoom_value===1')
            note('PASS actual browser zoom and Full Map reset at 800x450')
            (a.out/'final-state.json').write_text(json.dumps(state(),indent=2))
            invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost','pageerror:'))]
            assert not invalid,invalid[:10]
            browser.close()
    finally:
        server.shutdown()
        (a.out/'browser-console.log').write_text('\n'.join(events))
        (a.out/'browser-checks.txt').write_text('\n'.join(notes))
