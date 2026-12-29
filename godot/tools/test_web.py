#!/usr/bin/env python3
"""Host the actual exported game at its Pages subpath and play it with Chrome."""
import argparse
import functools
import http.server
import json
import math
import pathlib
import shutil
import struct
import zlib
import tempfile
import threading
import time


def _finite_number(value):
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def _bounds(value):
    assert isinstance(value, (list, tuple)) and len(value) == 4, value
    assert all(map(_finite_number, value)), value
    xmin, xmax, zmin, zmax = value
    assert xmin < xmax and zmin < zmax, value
    return xmin, xmax, zmin, zmax


def validate_physical_finish(data, countdown, active_map=None):
    """Both legitimate terminal outcomes, using frozen *actual* map metadata.

    RegionalTerrainScale.outside uses strict authored x/z extent and an
    absolute -35m floor. Caldera specializes the vertical test to 10m
    below its local floor while retaining strict regional x/z extent.
    Legacy MountainWorld allows 1m x/z margin and 10m below its floor. Nothing can turn an out-of-map failure into
    a clear. Reject unstable/timeout/valley-only and unverifiable events.
    Score bonus retains existing regional compact-distance cap, plus
    the next-gen stage rested-distance PB delta.
    """
    reason = data.get("reason")
    assert reason in ("RUN COMPLETE", "OUT OF MAP"), data
    motion = data["final_motion"]
    position = motion["position"]
    assert isinstance(position, (list, tuple)) and len(position) == 3, motion
    x, y, z = position
    assert all(map(_finite_number, (x, y, z, motion["ground_y"], motion["linear_mps"],
                                    motion["rim_mps"], motion["rest_seconds"],
                                    motion["rest_drift_m"], motion["score_distance_m"],
                                    data["distance"], data["bonus"]))), motion
    assert all(motion[k] >= 0 for k in ("linear_mps", "rim_mps", "rest_seconds", "rest_drift_m", "score_distance_m")), motion
    assert data["distance"] >= 0 and data["bonus"] >= 0 and int(data["bonus"]) == data["bonus"], data
    xmin, xmax, zmin, zmax = _bounds(motion["physical_bounds"])
    regional = motion["regional_map"]
    for key in ("regional_map", "outside_map", "supported", "sleeping"):
        assert type(motion[key]) is bool, motion
    assert type(countdown["passed"]) is bool, countdown
    policy = motion["map_boundary_policy"]
    assert policy in (("regional_absolute_floor", "regional_local_floor") if regional else ("legacy_local_floor",)), motion
    if active_map is not None:
        assert _bounds(active_map["physical_bounds"]) == (xmin, xmax, zmin, zmax), (motion, active_map)
        assert type(active_map["regional_map"]) is bool and active_map["regional_map"] == regional, (motion, active_map)
        assert active_map["map_boundary_policy"] == policy, (motion, active_map)
    margin = 0.0 if regional else 1.0
    floor = -35.0 if policy == "regional_absolute_floor" else motion["ground_y"] - 10.0
    outside = x < xmin - margin or x > xmax + margin or z < zmin - margin or z > zmax + margin or y < floor
    assert motion["outside_map"] == outside, motion
    cap = motion["distance_bonus_cap_m"]
    if regional:
        assert _finite_number(cap) and cap > 0, motion
        expected_distance = min(data["distance"], cap)
    else:
        assert cap is None, motion
        expected_distance = data["distance"]
    assert math.isclose(motion["score_distance_m"], expected_distance, rel_tol=0.0, abs_tol=1e-6), (motion, data)
    bonus_policy = motion.get("distance_bonus_policy", "legacy_full_rest")
    assert bonus_policy in ("legacy_full_rest", "stage_rested_pb"), motion
    expected_bonus = int(expected_distance * 2.0) if reason == "RUN COMPLETE" else 0
    if bonus_policy == "stage_rested_pb":
        before = motion["distance_pb_before_points"]
        after = motion["distance_pb_after_points"]
        assert all(_finite_number(v) and v >= 0 and int(v) == v for v in (before, after)), motion
        if regional: assert before <= int(cap * 2.0), motion
        assert after == max(before, expected_bonus), motion
        expected_bonus = after - before
    else:
        assert "distance_pb_before_points" not in motion and "distance_pb_after_points" not in motion, motion
    if reason == "RUN COMPLETE":
        assert not outside, motion
        assert motion["supported"] or motion["sleeping"], motion
        assert motion["rest_seconds"] >= 1.99, motion
        assert 0.0 <= motion["linear_mps"] <= .18001, motion
        assert 0.0 <= motion["rim_mps"] <= .18001, motion
        assert 0.0 <= motion["rest_drift_m"] <= .08001, motion
        assert data["bonus"] == expected_bonus, data
    else:
        assert outside and data["bonus"] == 0, (motion, data)
        assert not countdown["passed"], countdown


def validate_terminal(complete, countdown, active_map=None):
    assert complete["run_id"] == 1 and countdown["run_id"] == 1, (complete, countdown)
    data = complete["data"]
    validate_physical_finish(data, countdown["data"], active_map)
    if data["final_motion"].get("distance_bonus_policy") == "stage_rested_pb": assert data["final_motion"]["distance_pb_before_points"] == 0, data
    assert data["stage_score"] > 0 and data["distance"] > 4, complete
    assert countdown["data"]["score"] == data["stage_score"] and countdown["data"]["hits"] > 0, countdown
    assert countdown["data"]["shots_left"] == 4 and countdown["data"]["duration_real_s"] == 3, countdown
    if active_map is not None:
        assert countdown["data"]["stage"] == active_map["biome"], (countdown, active_map)



def preview_rolling_visual_metrics(path):
    """Fixture-specific obstruction check on the actual original PNG.

    No game readback, image generator, skipped frame or additional browser
    dependency. In the first Irish chase view an abnormal bright lime wall
    formerly filled 89–91% of the central ROI, or became a thin tall edge.
    Inspect both occupied area and maximum vertical-column coverage.
    """
    raw = pathlib.Path(path).read_bytes()
    assert raw[:8] == b"\x89PNG\r\n\x1a\n"
    pos=8; chunks=[]; width=height=channels=0
    while pos < len(raw):
        size, tag=struct.unpack_from(">I4s",raw,pos); pos+=8
        data=raw[pos:pos+size]; pos+=size+4
        if tag==b'IHDR':
            width,height,depth,kind,compression,filt,interlace=struct.unpack(">IIBBBBB",data)
            assert depth==8 and kind in (2,6) and compression==filt==interlace==0
            channels=3 if kind==2 else 4
        elif tag==b'IDAT':chunks.append(data)
        elif tag==b'IEND':break
    decoded=zlib.decompress(b''.join(chunks)); stride=width*channels
    assert len(decoded)==height*(stride+1)
    x0,x1=round(width*100/960),round(width*860/960)
    y0,y1=round(height*95/540),round(height*385/540)
    counts=[0]*(x1-x0); prev=bytearray(stride); pos=0
    for y in range(height):
        filt=decoded[pos]; row=bytearray(decoded[pos+1:pos+1+stride]); pos+=stride+1
        for i in range(stride):
            a=row[i-channels] if i>=channels else 0
            b=prev[i]; c=prev[i-channels] if i>=channels else 0
            if filt==1: row[i]=(row[i]+a)&255
            elif filt==2: row[i]=(row[i]+b)&255
            elif filt==3: row[i]=(row[i]+((a+b)//2))&255
            elif filt==4:
                p=a+b-c; pa,pb,pc=abs(p-a),abs(p-b),abs(p-c)
                row[i]=(row[i]+(a if pa<=pb and pa<=pc else b if pb<=pc else c))&255
            else: assert filt==0
        if y0<=y<y1:
            for x in range(x0,x1):
                r,g,b=row[x*channels:x*channels+3]
                counts[x-x0]+=int(g>140 and r>100 and g>r*1.03 and b<g*.85)
        prev=row
    roi_height=y1-y0
    full_fraction=sum(counts)/(len(counts)*roi_height)
    vertical=max(counts)/roi_height
    long_columns=sum(c>roi_height*.24 for c in counts)
    return {"lime_fraction":full_fraction,"max_vertical_fraction":vertical,
            "long_columns":long_columns,
            "obstructed":full_fraction>.60 or (vertical>.25 and long_columns>=2)}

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
    # Pure physical-event validator can also run on native trace fixtures.
    from playwright.sync_api import sync_playwright
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--dist', type=pathlib.Path, required=True)
    p.add_argument('--out', type=pathlib.Path, required=True)
    p.add_argument('--chromium', default=shutil.which('google-chrome') or shutil.which('chromium'))
    p.add_argument('--timeout', type=int, default=240)
    p.add_argument('--shadow-smoke-only',action='store_true',help='Local focused actual READY/moving shadow A/B; not full campaign gate')
    p.add_argument('--settings-smoke-only',action='store_true',help='Focused actual Web settings UI/budget smoke; not full campaign gate')
    p.add_argument('--skate-smoke',action='store_true',help='Actual default Skate Cam and manual human-eye on exported Compatibility')
    p.add_argument('--vegetation-smoke',action='store_true',help='Actual moving browser camera vegetation root-stream stability and reset')
    p.add_argument('--vegetation-legacy',action='store_true',help='Explicit isolated legacy vegetation comparison export only')
    p.add_argument('--film-smoke',action='store_true',help='Actual Web film preview settings and reduced grade; no unsupported temporal blur or DOF')
    p.add_argument('--lens-smoke', action='store_true', help='Exercise opt-in reduced optical pass through the real keyboard; not a terminal gate')
    p.add_argument('--legacy-shadowmaps',action='store_true',help='Local comparison wrapper must explicitly pass --web-shadowmaps')
    p.add_argument('--world-preview', action='store_true', help='explicit separate regional preview smoke; does not replace stable full terminal gate')
    p.add_argument('--world-preview-full', action='store_true', help='require real terminal and automatic retry in the v0.4 world tour; not smoke-only')
    args=p.parse_args(); args.out.mkdir(parents=True,exist_ok=True)
    if args.world_preview_full and not args.world_preview: p.error("--world-preview-full requires --world-preview")
    expected=f'const WORLD_PREVIEW_EXPORT = {str(args.world_preview).lower()};'
    assert (args.dist/'index.html').read_text().count(expected)==1, 'Wrong explicit export profile'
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
                glyphs=data['ui_glyphs']
                assert glyphs['complete'] and glyphs['shaped']==glyphs['expected']==33 and glyphs['bundled']==11 and not glyphs['missing'],glyphs
                # Fresh actual WebGL default remains inside the agreed cap.
                assert data['settings_quality']==2 and math.isclose(data['render_scale'],.80,abs_tol=1e-5),data
                assert data['render_msaa']==0 and data['render_taa'] is False,data
                assert data['physics_engine']=='Jolt Physics',data
                assert data['physical_units'] is False,data
                assert data['physics_hz']==120,data
                assert data['world_preview_active'] is args.world_preview,data
                if args.world_preview:
                    assert data['regional_map'] is True,data
                    assert data['terrain_variant']=='res://scripts/irish_regional_terrain.gd',data
                    assert data['terrain_shader']=='res://shaders/regional_landcover_web.gdshader',data
                    assert data['camera_far_m']>4000 and data['physical_bounds']==[-160,1280,-480,480],data
                    assert set(('--irish-scale','--regional-landcover-art','--regional-horizon-art','--highland-scale','--dolomite-strata','--caldera-eroded','--swiss-survey-detail')).issubset(data['world_preview_flags']),data
                    assert '--swiss-terrain3d' not in data['world_preview_flags'],data
                else:
                    assert not data['world_preview_flags'],data
                assert data['terrain_shader'] in ('res://shaders/irish_turf_web.gdshader','res://shaders/regional_landcover_web.gdshader'),data
                assert type(data['regional_map']) is bool,data
                _bounds(data['physical_bounds'])
                assert data['map_boundary_policy'] in (('regional_absolute_floor','regional_local_floor') if data['regional_map'] else ('legacy_local_floor',)),data
                if not data['regional_map']:
                    assert data['terrain_shader']=='res://shaders/irish_turf_web.gdshader',data
                assert data['career_active'] is True and data['career_unique_hits']==0 and data['career_hit_goal']>=3,data
                if args.legacy_shadowmaps:
                    assert data['shadow_projection']=={'backend':'directional_shadow_map','shadow_map_enabled':True},data
                else:
                    data=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.shadow_projection?.hero_visible === true','shadow_ready')
                    ready_shadow=validate_shadow_projection(data,require_hero=True)
                # Actual browser UI only: use a real canvas pointer to open
                # settings and the native dropdown keyboard focus to select
                # each tier. QA status reports only actual UI/viewport state.
                def click_settings_point(point):
                    rect=page.locator('#canvas').bounding_box()
                    u,v=point
                    assert 0<u<1 and 0<v<1,point
                    page.mouse.click(rect['x']+u*rect['width'],rect['y']+v*rect['height'])
                click_settings_point(data['settings_button_center'])
                setting=wait('()=>window.__tireChaosStatus?.settings_visible===true','settings_open')
                assert setting['settings_tree_paused'] is True,setting
                for index,scale in enumerate((.60,.70,.80)):
                    click_settings_point(setting['settings_quality_center'])
                    selected=wait('()=>window.__tireChaosStatus?.settings_quality_popup===true',f'quality_popup_{index}')
                    # PopupMenu starts at the selected row or no row. Use
                    # actual arrows until the reported focused row matches.
                    for _ in range(5):
                        focus=selected['settings_quality_focus']
                        if focus==index:break
                        direction='ArrowDown' if focus<0 or focus<index else 'ArrowUp'
                        page.keyboard.press(direction)
                        selected=wait(f'()=>window.__tireChaosStatus?.settings_quality_focus!=={focus}',f'quality_focus_{index}_{_}')
                    assert selected['settings_quality_focus']==index,selected
                    page.keyboard.press('Enter')
                    setting=wait(f'()=>window.__tireChaosStatus?.settings_quality_popup===false && window.__tireChaosStatus?.settings_quality==={index}',f'quality_applied_{index}')
                    assert math.isclose(setting['render_scale'],scale,abs_tol=1e-5) and setting['render_msaa']==0 and setting['render_taa'] is False,setting
                    if index==1:page.screenshot(path=str(args.out/'02-settings-balanced.png'),timeout=120000)
                if args.film_smoke:
                    current=wait('()=>window.__tireChaosStatus?.settings_visible===true && !!window.__tireChaosStatus?.settings_film_center','film_setting_ready')
                    assert current['settings_film_value'] is False,current
                    rect=page.locator('#canvas').bounding_box();u,v=current['settings_film_center']
                    assert 0<u<1 and 0<v<1,current
                    page.mouse.click(rect['x']+u*rect['width'],rect['y']+v*rect['height'])
                    film=wait('()=>window.__tireChaosStatus?.settings_film_value===true','film_opt_in')
                    assert film['settings_quality']==2,film
                    page.screenshot(path=str(args.out/'02-film-preview-settings.png'),timeout=120000)
                page.keyboard.press('Escape')
                resumed=wait('()=>window.__tireChaosStatus?.settings_visible===false && window.__tireChaosStatus?.settings_tree_paused===false','settings_restored')
                assert resumed['world_instance_id']==data['world_instance_id'] and resumed['shots']==data['shots'] and resumed['stage_score']==data['stage_score'],resumed
                assert resumed['settings_quality']==2 and math.isclose(resumed['render_scale'],.80,abs_tol=1e-5),resumed
                if args.settings_smoke_only:
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    print('WEB SETTINGS FOCUSED SMOKE PASSED',flush=True)
                    return
                page.screenshot(path=str(args.out/'02-ready.png'), timeout=120000)
                page.locator('#canvas').focus(); page.keyboard.press('F8')
                wait('()=>window.__tireChaosStatus?.mode_hub_visible === true && window.__tireChaosStatus?.mode_cards === 12','mode_hub')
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
                if args.world_preview:
                    # Real G opens the current career garage; don't unlock a
                    # later mountain via injected profile or fake DOM control.
                    old_instance=restored['world_instance_id']
                    page.locator('#canvas').focus(); page.keyboard.press('g')
                    garage=wait('()=>window.__tireChaosStatus?.garage_visible===true && !!window.__tireChaosStatus?.garage_load_center_normalized','garage_visible')
                    assert garage['garage_selected_stage']==0,garage
                    assert garage['garage_available_stages']==[True,False,False,False,False,False],garage
                    page.screenshot(path=str(args.out/'02c-garage.png'),timeout=120000)
                    if args.world_preview_full:
                        # Exported Compatibility renderer: real pointer activates
                        # actual visible Detail / True Scale; read-only QA status.
                        assert garage['controller_menu_active'] is False,garage
                        initial=garage['garage_detail'];studio=initial['actual_studio']
                        assert initial['enabled'] is True and initial['active'] is False and 'TRUE SCALE' in initial['label'],initial
                        assert studio['detail'] is False and studio['scale']==[1,1,1] and math.isclose(studio['fov'],46,abs_tol=1e-6),studio
                        assert all(math.isclose(x,y,abs_tol=1e-6) for x,y in zip(studio['camera_position'],[0,1.65,7.25])),studio
                        assert studio['tire']==garage['career_selected_tire'] and min(studio['viewport'])>0,studio
                        controls=('career_selected_tire','actual_career_file_sha256','career_mode','stage_score','shots','world_instance_id')
                        before={k:garage[k] for k in controls}
                        click_settings_point(initial['detail_center'])
                        detail=wait('()=>window.__tireChaosStatus?.garage_detail?.active === true && window.__tireChaosStatus?.garage_detail?.actual_studio?.detail === true','garage_web_detail_actual')
                        close=detail['garage_detail']['actual_studio']
                        assert 'NOT SCALE COMPARABLE' in detail['garage_detail']['label'] and close['camera_position']!=studio['camera_position'],detail
                        assert close['fov']==studio['fov'] and close['scale']==studio['scale'] and close['tire']==studio['tire'] and {k:detail[k] for k in controls}==before,detail
                        page.screenshot(path=str(args.out/'02d-garage-detail.png'),timeout=120000)
                        click_settings_point(detail['garage_detail']['true_center'])
                        true=wait('()=>window.__tireChaosStatus?.garage_detail?.active === false && window.__tireChaosStatus?.garage_detail?.actual_studio?.detail === false','garage_web_true_restored')
                        assert true['garage_detail']['actual_studio']['camera_position']==studio['camera_position'] and {k:true[k] for k in controls}==before,true
                        # Reopen while Detail is active: no persistent camera change.
                        click_settings_point(true['garage_detail']['detail_center'])
                        wait('()=>window.__tireChaosStatus?.garage_detail?.active===true','garage_web_detail_before_close')
                        page.locator('#canvas').focus();page.keyboard.press('Escape')
                        wait('()=>window.__tireChaosStatus?.garage_visible===false','garage_web_detail_closed')
                        page.locator('#canvas').focus();page.keyboard.press('g')
                        garage=wait('()=>window.__tireChaosStatus?.garage_visible===true && window.__tireChaosStatus?.garage_detail?.active===false','garage_web_reopen_true')
                        assert garage['garage_detail']['actual_studio']['camera_position']==studio['camera_position'] and {k:garage[k] for k in controls}==before,garage
                        page.screenshot(path=str(args.out/'02e-garage-true-restored.png'),timeout=120000)
                    rect=page.locator('#canvas').bounding_box()
                    u,v=garage['garage_load_center_normalized']
                    assert 0<u<1 and 0<v<1,garage
                    page.mouse.click(rect['x']+u*rect['width'],rect['y']+v*rect['height'])
                    reloaded=wait(f'()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.garage_visible===false && window.__tireChaosStatus?.world_instance_id!=={old_instance}','garage_loaded_irish')
                    assert reloaded['terrain_variant']==data['terrain_variant'] and reloaded['stage_score']==0,reloaded
                page.locator('#canvas').focus(); page.keyboard.press('Space')
                moving=wait('()=>window.__tireChaosStatus?.state === "RUNNING" && window.__tireChaosStatus?.distance > 4','moving')
                if args.legacy_shadowmaps:
                    assert moving['shadow_projection']['shadow_map_enabled'] is True,moving
                else:
                    shadows=validate_shadow_projection(moving)
                    assert shadows['total_projected']>ready_shadow['total_projected'],shadows
                page.screenshot(path=str(args.out/'03-rolling.png'), timeout=120000)
                if args.vegetation_smoke:
                    expected='false' if args.vegetation_legacy else 'true'
                    v0=wait('()=>window.__tireChaosStatus?.regional_ground_ecology?.stable_stream==='+expected+' && window.__tireChaosStatus?.regional_ground_ecology?.total_instances>0','vegetation_actual_start')
                    start=v0['regional_ground_ecology']
                    assert start['low'] and start['total_instances']<=4200 and start['total_triangles']<=590000,start
                    for distance in [12,22,32]:
                        v=wait(f'()=>window.__tireChaosStatus?.run_id==={moving["run_id"]} && window.__tireChaosStatus?.distance>={distance} && window.__tireChaosStatus?.regional_ground_ecology?.total_instances>0',f'vegetation_actual_{distance}m')
                        ec=v['regional_ground_ecology']
                        assert ec['stable_stream']==(not args.vegetation_legacy) and ec['total_instances']<=4200 and ec['total_triangles']<=590000 and ec['peak_total_instances']<=4200 and ec['peak_total_triangles']<=590000,ec
                        if not args.vegetation_legacy: assert ec['near_stream_removed']==0,ec
                        print('ACTUAL WEB VEGETATION',distance,json.dumps(ec),flush=True)
                        page.screenshot(path=str(args.out/f'vegetation-{distance}m.png'),timeout=120000)
                if args.skate_smoke:
                    skate=wait('()=>window.__tireChaosStatus?.camera_mode_label==="SKATE CAM" && window.__tireChaosStatus?.camera_skate?.ground_eye_m >= .27 && window.__tireChaosStatus?.camera_skate?.ground_eye_m < 1.3 && window.__tireChaosStatus?.camera_skate?.framed===true && window.__tireChaosStatus?.camera_skate?.camera_sphere_clear===true && window.__tireChaosStatus?.camera_actual_fov>65','actual_default_skate')
                    assert skate['run_id']==moving['run_id'] and skate['renderer']=='gl_compatibility',skate
                    page.screenshot(path=str(args.out/'03-default-skate-web.png'),timeout=120000)
                    page.locator('#canvas').focus();page.keyboard.press('c')
                    chase=wait('()=>window.__tireChaosStatus?.camera_mode_label==="CHASE" && window.__tireChaosStatus?.camera_ground_eye?.eye_m>1.5 && window.__tireChaosStatus?.camera_actual_fov<55','actual_human_eye_chase')
                    assert chase['run_id']==moving['run_id'] and abs(chase['camera_ground_eye']['horizontal_m']-7.5)<.1,chase
                    page.screenshot(path=str(args.out/'03-human-eye-chase-web.png'),timeout=120000)
                if args.lens_smoke:
                    assert moving['lens_toggle'] is False and moving['lens_optics']['visible'] is False,moving
                    page.locator('#canvas').focus(); page.keyboard.press('l')
                    optics=wait('()=>window.__tireChaosStatus?.lens_toggle===true && window.__tireChaosStatus?.lens_optics?.visible===true','lens_enabled')
                    optical=optics['lens_optics']
                    assert optical['reduced_backend'] is True and optical['dirt']==0 and abs(optical['distortion'])>0.0001 and optical['fringe']>0,optical
                    if args.film_smoke:
                        assert math.isclose(optical['film_grade_strength'],.58,abs_tol=.01) and optical['film_motion']=={},optical
                    page.screenshot(path=str(args.out/'03b-web-optics-enabled.png'),timeout=120000)
                    page.locator('#canvas').focus(); page.keyboard.press('l')
                    optics_off=wait('()=>window.__tireChaosStatus?.lens_toggle===false && window.__tireChaosStatus?.lens_optics?.visible===false','lens_disabled')
                    assert optics_off['run_id']==moving['run_id'] and optics_off['world_instance_id']==moving['world_instance_id'] and optics_off['lens_optics']['flare']==0,optics_off
                    page.screenshot(path=str(args.out/'03c-web-optics-disabled.png'),timeout=120000)
                    if args.film_smoke:assert optics_off['lens_optics']['film_grade_strength']==0 and optics_off['lens_optics']['film_motion']=={},optics_off
                if args.shadow_smoke_only:
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    print('WEB SHADOW FOCUSED SMOKE PASSED',flush=True)
                    return
                if args.world_preview:
                    samples['rolling_visual']=preview_rolling_visual_metrics(args.out/'03-rolling.png')
                    print('rolling_visual',json.dumps(samples['rolling_visual']),flush=True)
                impact=wait('()=>window.__tireChaosStatus?.stage_score > 0 && window.__tireChaosStatus?.audio_events > 0 && window.__tireChaosStatus?.career_unique_hits > 0','impact')
                if args.vegetation_smoke:
                    assert impact['run_id']==moving['run_id'] and impact['stage_score']>0,impact
                    page.locator('#canvas').focus();page.keyboard.press('r')
                    reset=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.stage_score===0 && window.__tireChaosStatus?.regional_ground_ecology?.total_instances>0','vegetation_actual_reset')
                    assert reset['regional_ground_ecology']['stable_stream']==(not args.vegetation_legacy),reset
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    page.screenshot(path=str(args.out/'vegetation-reset.png'),timeout=120000)
                    delta=impact['regional_ground_ecology']['near_stream_added']-start['near_stream_added']
                    print('ACTUAL WEB VEGETATION NEAR ADD DELTA',delta,flush=True)
                    assert delta<=10 and impact['regional_ground_ecology']['near_stream_removed']==0 and impact['regional_ground_ecology']['blocked_near']==0,(start,impact['regional_ground_ecology'])
                    print('ACTUAL WEB VEGETATION MOVEMENT/REAL HIT/RESET PASSED',flush=True)
                    return
                if args.skate_smoke:
                    assert impact['career_unique_hits']>0 and impact['stage_score']>0,impact
                    page.locator('#canvas').focus();page.keyboard.press('r')
                    reset=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.stage_score===0','skate_actual_reset')
                    assert reset['camera_mode_label'] in ("LAUNCH","CHASE") and reset['camera_skate']=={} and abs(reset['camera_ground_eye']['horizontal_m']-7.5)<.1,reset
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    page.screenshot(path=str(args.out/'05-skate-web-actual-reset.png'),timeout=120000)
                    print('WEB DEFAULT SKATE, HUMAN EYE, L OPTICS, ACTUAL FIRST HIT AND RESET PASSED',flush=True)
                    return
                if args.film_smoke:
                    assert impact['career_unique_hits']>0 and impact['stage_score']>0 and impact['settings_film_value'] is True,impact
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    page.screenshot(path=str(args.out/'04-film-web-actual-first-hit.png'),timeout=120000)
                    page.locator('#canvas').focus();page.keyboard.press('r')
                    reset=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.stage_score===0','film_web_actual_reset')
                    assert reset['settings_film_value'] is True and reset['lens_optics']['film_grade_strength']==0 and reset['lens_optics']['film_motion']=={},reset
                    page.screenshot(path=str(args.out/'05-film-web-actual-reset.png'),timeout=120000)
                    print('WEB FILM PREVIEW ACTUAL OPT-IN GRADE, LEGAL FIRST HIT AND RESET PASSED',flush=True)
                    return
                dust=impact['rolling_ground_dust']
                assert dust['backend']=='dust_billboard_only' and dust['solid_clumps']==0 and dust['capacity']==22 and dust['contact_frames']>0 and dust['cast_shadow'] is False,dust
                page.screenshot(path=str(args.out/'04-impact.png'), timeout=120000)
                if args.world_preview and not args.world_preview_full:
                    # A regional kilometre-scale natural run is a separate
                    # full-career gate. This deliberately does not pretend a
                    # first hit is a terminal result or weaken stable QA.
                    impact=samples['impact']
                    assert impact['distance']>4 and impact['run_id']==1 and impact['shots']==4,impact
                    assert impact['tire_position']!=samples['ready']['tire_position'],impact
                    assert impact['stage_score']>0 and impact['career_unique_hits']>0,impact
                    page.locator('#canvas').focus(); page.keyboard.press('r')
                    reset=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.stage_score===0 && window.__tireChaosStatus?.career_unique_hits===0 && window.__tireChaosStatus?.shots===5','preview_reset')
                    assert reset['world_instance_id']!=impact['world_instance_id'] and reset['regional_map'] is True,reset
                    page.screenshot(path=str(args.out/'05-preview-reset.png'), timeout=120000)
                    invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                    assert not failures and not invalid,(failures,invalid)
                    assert not samples['rolling_visual']['obstructed'],samples['rolling_visual']
                    print('WEB WORLD PREVIEW LAUNCH/NAVIGATION SMOKE PASSED (not terminal gate)',flush=True)
                    return
                # The event ledger is emitted by the actual game state machine.
                # A three-second result may pass while a slow screenshot paints;
                # require the terminal event plus actual countdown and READY,
                # rather than granting success from a score-only snapshot.
                # SwiftShader on shared CI was observed at 1-2 FPS. The
                # simulation advanced 24 s in 240 wall seconds, not a stall.
                # Allow a bounded longer real run; retain every result assertion
                # and fail fast if the physics tick stops progressing.
                # A full regional run can take >158 simulated seconds and
                # still have substantial physical speed on shared software GL.
                # Increase only this wall budget; the unchanged 90-second
                # no-physics-progress guard and terminal/score/retry checks
                # remain mandatory. Short non-regional runs keep their budget.
                deadline=time.monotonic()+max(args.timeout,2700 if args.world_preview_full else 1200)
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
                validate_terminal(complete, countdown, samples['ready'])
                if result['state']=='RESULTS':
                    page.screenshot(path=str(args.out/'05-results.png'), timeout=120000)
                ready=wait('()=>window.__tireChaosStatus?.state === "READY" && window.__tireChaosStatus?.shots === 4 && window.__tireChaosStatus?.qa_descent_events?.career_auto_return?.run_id === 1','auto_ready')
                auto_return=ready['qa_descent_events']['career_auto_return']
                assert 'career_auto_cancel' not in ready['qa_descent_events'],ready
                assert auto_return['frame']>=countdown['frame'] and abs(auto_return['data']['delay_real_s']-3)<0.02,auto_return
                assert ready['stage_score']==countdown['data']['score'] and ready['career_unique_hits']==countdown['data']['hits'],ready
                assert ready['run_id']==1 and ready['tire_speed']==0,ready
                page.screenshot(path=str(args.out/'06-auto-ready.png'), timeout=120000)
                if args.world_preview_full:
                    # Same isolated browser context with its real existing saved
                    # preferences. Query switches are session-only. This proves
                    # actual exported flag precedence and ordinary input, NOT
                    # physical-controller hardware/Gamepad API acceptance.
                    saved={k:v['saved'] for k,v in ready['experimental_features'].items()}
                    assert saved and False in saved.values(),saved
                    for label,query,controller,detail_enabled in (
                        ('active_controller_hidden_detail','&controller-menu-review=1&no-garage-detail-view-review=1',True,False),
                        ('explicit_negatives','&controller-menu-review=1&no-controller-menu-review=1&garage-detail-view-review=1&no-garage-detail-view-review=1',False,False),
                        ('session_flags_cleared','',False,True)):
                        page.goto(base+'?qa=1'+query,wait_until='domcontentloaded',timeout=60000)
                        page.locator('#play').click(timeout=15000)
                        current=wait('()=>window.__tireChaosStatus?.state==="READY" && window.__tireChaosStatus?.world_targets>0 && window.__tireChaosStatus?.controller_menu_active!==undefined','garage_web_flags_'+label+'_ready')
                        assert current['renderer']=='gl_compatibility' and current['controller_menu_active'] is controller,current
                        assert {k:v['saved'] for k,v in current['experimental_features'].items()}==saved,current
                        assert current['settings_quality']==ready['settings_quality'] and current['settings_film_value']==ready['settings_film_value'],current
                        page.locator('#canvas').focus();page.keyboard.press('g')
                        flagged=wait('()=>window.__tireChaosStatus?.garage_visible===true && window.__tireChaosStatus?.garage_detail!==undefined','garage_web_flags_'+label)
                        d=flagged['garage_detail']
                        assert d['enabled'] is detail_enabled and d['active'] is False and d['actual_studio']['detail'] is False and d['actual_studio']['scale']==[1,1,1],d
                        assert ('true_center' in d)==detail_enabled and ('detail_center' in d)==detail_enabled,d
                        assert all(math.isclose(x,y,abs_tol=1e-6) for x,y in zip(d['actual_studio']['camera_position'],[0,1.65,7.25])),d
                        assert flagged['controller_menu_active'] is controller and flagged['career_selected_tire']==current['career_selected_tire'] and flagged['actual_career_file_sha256']==current['actual_career_file_sha256'],flagged
                        page.screenshot(path=str(args.out/('07-garage-'+label+'.png')),timeout=120000)
                        page.locator('#canvas').focus();page.keyboard.press('Escape')
                        wait('()=>window.__tireChaosStatus?.garage_visible===false','garage_web_flags_'+label+'_closed')
                    print('ACTUAL WEB GARAGE DETAIL / TRUE SCALE AND SESSION FLAG PRECEDENCE; SAVED OFF VALUES PRESERVED',flush=True)
                invalid=[s for s in events if any(x in s.lower() for x in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                assert not failures and not invalid,(failures,invalid)
                print('WEB WORLD TOUR FULL TERMINAL PASSED' if args.world_preview_full else 'WEB SMOKE PASSED',flush=True)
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
