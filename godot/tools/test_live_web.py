#!/usr/bin/env python3
"""Play the actual public deployed game with WebGL-enabled Chrome; record live experience."""
import argparse
import functools
import http.server
import json
import pathlib
import shutil
import tempfile
import threading
import time
import statistics
from playwright.sync_api import sync_playwright


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--url', default='https://dseeker.github.io/tirechaos/')
    p.add_argument('--out', type=pathlib.Path, required=True)
    p.add_argument('--chromium', default=shutil.which('google-chrome') or shutil.which('chromium'))
    p.add_argument('--timeout', type=int, default=240)
    args=p.parse_args(); args.out.mkdir(parents=True,exist_ok=True)
    events=[]; failures=[]; samples={}
    base=args.url.rstrip('/')+'/'
    timings={}
    with tempfile.TemporaryDirectory():
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=args.chromium,headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
            page=browser.new_page(viewport={'width':960,'height':540},device_scale_factor=1)
            page.on('console',lambda msg: events.append(f'{msg.type}: {msg.text}'))
            page.on('pageerror',lambda error: failures.append(str(error)))
            page.on('requestfailed',lambda request: failures.append(f'{request.url}: {request.failure}'))
            page.on('response',lambda response: failures.append(f'{response.status} {response.url}') if response.status>=400 else None)
            def wait(predicate, label):
                page.wait_for_function(predicate,timeout=args.timeout*1000)
                data=page.evaluate('window.__tireChaosStatus'); samples[label]=data; timings[label]=round(time.monotonic()-started,2); print(label,json.dumps(data),flush=True); return data
            try:
                started=time.monotonic()
                page.goto(base,wait_until='domcontentloaded',timeout=60000)
                assert page.locator('#play').is_enabled(),page.locator('#notice').inner_text()
                page.screenshot(path=str(args.out/'00-public-launch.png'))
                page.goto(base+'?qa=1',wait_until='domcontentloaded',timeout=60000)
                timings['landing']=round(time.monotonic()-started,2)
                assert page.request.head(base+'index.wasm').headers['content-type'].startswith('application/wasm')
                page.screenshot(path=str(args.out/'01-launch.png'))
                timings['play_click']=round(time.monotonic()-started,2)
                page.locator('#play').click(timeout=15000)
                data=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.world_targets > 0','ready')
                assert data['renderer']=='gl_compatibility',data
                assert data['physics_engine']=='Jolt Physics',data
                assert data['physical_units'] is False,data
                assert data['physics_hz']==120,data
                assert data['terrain_shader'].endswith('irish_turf_web.gdshader'),data
                assert data['career_active'] is True and data['career_unique_hits']==0 and data['career_hit_goal']>=3,data
                page.screenshot(path=str(args.out/'02-ready.png'), timeout=120000)
                samples['resources']=page.evaluate("performance.getEntriesByType('resource').map(e=>({name:e.name,transferSize:e.transferSize,encodedBodySize:e.encodedBodySize,duration:e.duration}))")
                page.locator('#canvas').focus(); page.keyboard.press('G')
                page.wait_for_timeout(1200)
                page.screenshot(path=str(args.out/'02a-garage.png'),timeout=120000)
                page.keyboard.press('Escape')
                page.locator('#canvas').focus(); page.keyboard.press('F8')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === true && window.__tireChaosStatus?.mode_cards >= 11','mode_hub')
                page.screenshot(path=str(args.out/'02b-mode-hub.png'), timeout=120000)
                page.keyboard.press('Escape')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === false','mode_hub_closed')
                page.locator('#canvas').focus(); page.keyboard.press('Space')
                wait('()=>window.__tireChaosStatus?.state === "RUNNING" && window.__tireChaosStatus?.distance > 4','moving')
                page.screenshot(path=str(args.out/'03-rolling.png'), timeout=120000)
                wait('()=>window.__tireChaosStatus?.stage_score > 0 && window.__tireChaosStatus?.audio_events > 0 && window.__tireChaosStatus?.career_unique_hits > 0','impact')
                page.screenshot(path=str(args.out/'04-impact.png'), timeout=120000)
                # The event ledger is emitted by the actual game state machine.
                # A three-second result may pass while a slow screenshot paints;
                # require the terminal event plus actual countdown and READY,
                # rather than granting success from a score-only snapshot.
                result=wait('()=>window.__tireChaosStatus?.qa_descent_events?.career_auto_countdown?.run_id === 1','result_event')
                complete=result['qa_descent_events']['run_complete']
                countdown=result['qa_descent_events']['career_auto_countdown']
                assert complete['run_id']==1 and complete['data']['reason']=='RUN COMPLETE',complete
                assert complete['data']['stage_score']>0 and complete['data']['distance']>4,complete
                assert countdown['data']['score']==complete['data']['stage_score'] and countdown['data']['hits']>0,countdown
                assert countdown['data']['shots_left']==4 and countdown['data']['duration_real_s']==3,countdown
                if result['state']=='RESULTS':
                    page.screenshot(path=str(args.out/'05-results.png'), timeout=120000)
                ready=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.shots === 4 && window.__tireChaosStatus?.qa_descent_events?.career_auto_return?.run_id === 1','auto_ready')
                auto_return=ready['qa_descent_events']['career_auto_return']
                assert 'career_auto_cancel' not in ready['qa_descent_events'],ready
                assert auto_return['frame']>=countdown['frame'] and abs(auto_return['data']['delay_real_s']-3)<0.02,auto_return
                assert ready['stage_score']==countdown['data']['score'] and ready['career_unique_hits']==countdown['data']['hits'],ready
                assert ready['run_id']==1 and ready['tire_speed']==0,ready
                page.screenshot(path=str(args.out/'06-auto-ready.png'), timeout=120000)
                page.locator('#canvas').focus(); page.keyboard.press('F8')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === true','hub_again')
                # Genuine click on the second card in the known 3-column game HUD.
                page.mouse.click(480,132)
                wait('()=>window.__tireChaosStatus?.scene?.endsWith("avalanche.tscn")','avalanche')
                page.screenshot(path=str(args.out/'07-avalanche.png'),timeout=120000)
                page.keyboard.press('F8')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === true','avalanche_hub')
                page.screenshot(path=str(args.out/'08-avalanche-menu.png'),timeout=120000)
                page.mouse.click(190,132)
                wait('()=>window.__tireChaosStatus?.scene?.endsWith("descent.tscn") && window.__tireChaosStatus?.state === "READY"','return_descent')
                page.screenshot(path=str(args.out/'09-descent-return.png'),timeout=120000)
                invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                assert not failures and not invalid,(failures,invalid)
                print('WEB SMOKE PASSED',flush=True)
            except BaseException:
                try:
                    samples['last_observed']=page.evaluate('window.__tireChaosStatus')
                    print('last_observed',json.dumps(samples['last_observed']),flush=True)
                    page.screenshot(path=str(args.out/'failure.png'),timeout=20000)
                except Exception: pass
                raise
            finally:
                (args.out/'runtime.log').write_text('\n'.join(events+failures))
                (args.out/'status.json').write_text(json.dumps(samples,indent=2))
                (args.out/'timings.json').write_text(json.dumps(timings,indent=2))
                browser.close()

if __name__=='__main__': main()
