#!/usr/bin/env python3
"""Host the actual exported game at its Pages subpath and play it with Chrome."""
import argparse
import functools
import http.server
import json
import math
import pathlib
import shutil
import tempfile
import threading
import time
from playwright.sync_api import sync_playwright


def validate_physical_finish(data, countdown):
    """Both legitimate physical terminal outcomes must auto-return.

    A missed boundary is deliberately a failed attempt, not a physical rest.
    Prove which outcome happened using the frozen pre-reset terminal trace;
    never accept a timeout, arbitrary valley milestone or unstable state.
    These extents are the actual v0.3 regional MountainWorld constants.
    """
    motion = data["final_motion"]
    x, y, z = motion["position"]
    assert all(map(math.isfinite, (x, y, z, motion["ground_y"], motion["linear_mps"],
                                    motion["rim_mps"], motion["rest_seconds"],
                                    motion["rest_drift_m"]))), motion
    outside = x < -59.0 or x > 303.0 or abs(z) > 121.0 or y < motion["ground_y"] - 10.0
    assert motion["outside_map"] == outside, motion
    if data["reason"] == "RUN COMPLETE":
        assert not outside, motion
        assert motion["supported"] or motion["sleeping"], motion
        assert motion["rest_seconds"] >= 1.99, motion
        assert 0.0 <= motion["linear_mps"] <= .18001, motion
        assert 0.0 <= motion["rim_mps"] <= .18001, motion
        assert 0.0 <= motion["rest_drift_m"] <= .08001, motion
        assert data["bonus"] == int(data["distance"] * 2.0), data
    elif data["reason"] == "OUT OF MAP":
        assert outside and data["bonus"] == 0, (motion, data)
        assert not countdown["passed"], countdown
    else:
        raise AssertionError(f"Incorrect physical terminal reason: {data}")


def validate_terminal(complete, countdown):
    assert complete["run_id"] == 1 and countdown["run_id"] == 1, (complete, countdown)
    data = complete["data"]
    validate_physical_finish(data, countdown["data"])
    assert data["stage_score"] > 0 and data["distance"] > 4, complete
    assert countdown["data"]["score"] == data["stage_score"] and countdown["data"]["hits"] > 0, countdown
    assert countdown["data"]["shots_left"] == 4 and countdown["data"]["duration_real_s"] == 3, countdown


def validate_shadow_projection(data, require_hero=False):
    shadows=data["shadow_projection"]
    assert shadows["backend"]=="world_ground_projected_mesh" and shadows["shadow_map_enabled"] is False,shadows
    assert shadows["capacity"]==14 and 0<shadows["active"]<=shadows["capacity"] and 0<shadows["peak_active"]<=shadows["capacity"],shadows
    assert 0<shadows["peak_queries_per_tick"]<=shadows["query_budget_per_tick"]==60 and shadows["total_projected"]>0,shadows
    if require_hero:
        assert shadows["hero_visible"] and shadows["visible"]>0,shadows
        assert all(map(math.isfinite,shadows["hero_shadow_center"]+shadows["hero_body_position"])),shadows
    return shadows

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--dist', type=pathlib.Path, required=True)
    p.add_argument('--out', type=pathlib.Path, required=True)
    p.add_argument('--chromium', default=shutil.which('google-chrome') or shutil.which('chromium'))
    p.add_argument('--timeout', type=int, default=240)
    p.add_argument('--shadow-smoke-only',action='store_true',help='Local focused actual READY/moving shadow A/B; not full campaign gate')
    p.add_argument('--legacy-shadowmaps',action='store_true',help='Local comparison wrapper must explicitly pass --web-shadowmaps')
    args=p.parse_args(); args.out.mkdir(parents=True,exist_ok=True)
    events=[]; failures=[]; samples={}
    with tempfile.TemporaryDirectory() as tmp:
        pathlib.Path(tmp,'tirechaos').symlink_to(args.dist.resolve(),target_is_directory=True)
        handler=functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp)
        server=http.server.ThreadingHTTPServer(('127.0.0.1',0),handler)
        threading.Thread(target=server.serve_forever,daemon=True).start()
        base=f'http://127.0.0.1:{server.server_port}/tirechaos/'
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=args.chromium,headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
            page=browser.new_page(viewport={'width':960,'height':540},device_scale_factor=1)
            page.on('console',lambda msg: events.append(f'{msg.type}: {msg.text}'))
            page.on('pageerror',lambda error: failures.append(str(error)))
            page.on('requestfailed',lambda request: failures.append(f'{request.url}: {request.failure}'))
            page.on('response',lambda response: failures.append(f'{response.status} {response.url}') if response.status>=400 else None)
            def wait(predicate, label):
                page.wait_for_function(predicate,timeout=args.timeout*1000)
                data=page.evaluate('window.__tireChaosStatus'); samples[label]=data; print(label,json.dumps(data),flush=True); return data
            try:
                page.goto(base+'?qa=1',wait_until='domcontentloaded',timeout=60000)
                assert page.request.head(base+'index.wasm').headers['content-type'].startswith('application/wasm')
                page.screenshot(path=str(args.out/'01-launch.png'))
                page.locator('#play').click(timeout=15000)
                data=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.world_targets > 0','ready')
                assert data['renderer']=='gl_compatibility',data
                assert data['physics_engine']=='Jolt Physics',data
                assert data['physical_units'] is False,data
                assert data['physics_hz']==120,data
                assert data['terrain_shader'].endswith('irish_turf_web.gdshader'),data
                assert data['career_active'] is True and data['career_unique_hits']==0 and data['career_hit_goal']>=3,data
                if args.legacy_shadowmaps:
                    assert data['shadow_projection']=={'backend':'directional_shadow_map','shadow_map_enabled':True},data
                else:
                    data=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.shadow_projection?.hero_visible === true','shadow_ready')
                    ready_shadow=validate_shadow_projection(data,require_hero=True)
                page.screenshot(path=str(args.out/'02-ready.png'), timeout=120000)
                page.locator('#canvas').focus(); page.keyboard.press('F8')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === true && window.__tireChaosStatus?.mode_cards >= 11','mode_hub')
                page.screenshot(path=str(args.out/'02b-mode-hub.png'), timeout=120000)
                # The actual keyboard path is public gameplay only, never a JS
                # mutation of profile/UI/scene. Verify both transitions before
                # the ordinary untouched clean career attempt below.
                page.keyboard.type('chaosdev', delay=80)
                dev=wait('()=>window.__tireChaosStatus?.developer_mode === true && window.__tireChaosStatus?.career_garage_visible === true','developer_on')
                assert dev['career_mode']==2 and dev['career_available_tires']==15 and dev['career_available_stages']==6 and dev['stage_score']==0,dev
                page.locator('#canvas').focus(); page.keyboard.type('chaosdev', delay=80)
                restored=wait('()=>window.__tireChaosStatus?.developer_mode === false && window.__tireChaosStatus?.career_garage_visible === true','developer_off')
                assert restored['career_mode']==data['career_mode'] and restored['biome']==data['biome'] and restored['career_selected_tire']==data['career_selected_tire'] and restored['career_available_tires']==data['career_available_tires'] and restored['career_available_stages']==data['career_available_stages'] and restored['stage_score']==0 and restored['shots']==5,restored
                page.locator('#canvas').focus(); page.keyboard.press('Escape')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === false && window.__tireChaosStatus?.career_garage_visible === false','mode_hub_closed')
                page.locator('#canvas').focus(); page.keyboard.press('Space')
                moving=wait('()=>window.__tireChaosStatus?.state === "RUNNING" && window.__tireChaosStatus?.distance > 4','moving')
                if args.legacy_shadowmaps:
                    assert moving['shadow_projection']['shadow_map_enabled'] is True,moving
                else:
                    shadows=validate_shadow_projection(moving)
                    assert shadows['total_projected']>ready_shadow['total_projected'],shadows
                page.screenshot(path=str(args.out/'03-rolling.png'), timeout=120000)
                if args.shadow_smoke_only:
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    print('WEB SHADOW FOCUSED SMOKE PASSED',flush=True)
                    return
                impact=wait('()=>window.__tireChaosStatus?.stage_score > 0 && window.__tireChaosStatus?.audio_events > 0 && window.__tireChaosStatus?.career_unique_hits > 0','impact')
                dust=impact['rolling_ground_dust']
                assert dust['backend']=='dust_billboard_only' and dust['solid_clumps']==0 and dust['capacity']==22 and dust['contact_frames']>0 and dust['cast_shadow'] is False,dust
                page.screenshot(path=str(args.out/'04-impact.png'), timeout=120000)
                # The event ledger is emitted by the actual game state machine.
                # A three-second result may pass while a slow screenshot paints;
                # require the terminal event plus actual countdown and READY,
                # rather than granting success from a score-only snapshot.
                # SwiftShader on shared CI was observed at 1-2 FPS. The
                # simulation advanced 24 s in 240 wall seconds, not a stall.
                # Allow a bounded longer real run; retain every result assertion
                # and fail fast if the physics tick stops progressing.
                deadline=time.monotonic()+max(args.timeout,1200)
                last_tick=-1
                last_progress=time.monotonic()
                while True:
                    data=page.evaluate('window.__tireChaosStatus')
                    if data and data.get('qa_descent_events',{}).get('career_auto_countdown',{}).get('run_id')==1:
                        result=data
                        samples['result_event']=data
                        print('result_event',json.dumps(data),flush=True)
                        break
                    tick=(data or {}).get('tick',-1)
                    if tick>last_tick:
                        last_tick=tick
                        last_progress=time.monotonic()
                        print('run_progress',json.dumps({k:data.get(k) for k in ('tick','time','distance','fps','state','stage_score')}),flush=True)
                    if time.monotonic()>deadline or time.monotonic()-last_progress>90:
                        raise TimeoutError(f'Natural run did not complete; last status: {data}')
                    page.wait_for_timeout(5000)
                complete=result['qa_descent_events']['run_complete']
                countdown=result['qa_descent_events']['career_auto_countdown']
                validate_terminal(complete, countdown)
                if result['state']=='RESULTS':
                    page.screenshot(path=str(args.out/'05-results.png'), timeout=120000)
                ready=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.shots === 4 && window.__tireChaosStatus?.qa_descent_events?.career_auto_return?.run_id === 1','auto_ready')
                auto_return=ready['qa_descent_events']['career_auto_return']
                assert 'career_auto_cancel' not in ready['qa_descent_events'],ready
                assert auto_return['frame']>=countdown['frame'] and abs(auto_return['data']['delay_real_s']-3)<0.02,auto_return
                assert ready['stage_score']==countdown['data']['score'] and ready['career_unique_hits']==countdown['data']['hits'],ready
                assert ready['run_id']==1 and ready['tire_speed']==0,ready
                page.screenshot(path=str(args.out/'06-auto-ready.png'), timeout=120000)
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
                browser.close(); server.shutdown()

if __name__=='__main__': main()
