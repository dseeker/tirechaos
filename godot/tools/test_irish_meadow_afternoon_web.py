#!/usr/bin/env python3
"""Actual exported WebGL2 playtest with fixed QA-only loader arguments. No game state writes."""
import hashlib,functools,http.server,json,pathlib,shutil,sys,tempfile,threading,math
from PIL import Image,ImageChops,ImageStat
from playwright.sync_api import sync_playwright
dist=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
manifest=json.loads((dist/'build-manifest.json').read_text())
for name in ('index.pck','index.wasm','index.js','index.html'):
    data=(dist/name).read_bytes()
    assert len(data)==manifest[name]['bytes'] and hashlib.sha256(data).hexdigest()==manifest[name]['sha256'],name
html=(dist/'index.html').read_text()
assert html.count('const WORLD_PREVIEW_EXPORT = true;')==1
marker='"--", "--v04-world-preview"'
assert html.count(marker)==1
# Same immutable exported binaries/resource pack; only fixed local loader
# args differ, no URL or arbitrary input passes to the engine.
common=['--irish-rolling-meadows','--irish-starter-playfield','--irish-meadow-habitat-art','--irish-meadow-daylight-review','--irish-living-meadow','--skate-handheld-review','--irish-meadow-water-art','--irish-meadow-render-lod-review']
rows={};console={};errors={}
with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp,'tirechaos');root.mkdir()
    for file in dist.iterdir():
        if file.is_file(): (root/file.name).symlink_to(file.resolve())
    for arm in ('stock','positive','negative'):
        flags=common+(['--irish-meadow-afternoon-review'] if arm!='stock' else [])+(['--no-irish-meadow-afternoon-review'] if arm=='negative' else [])
        (root/(arm+'.html')).write_text(html.replace(marker,marker+', '+', '.join(json.dumps(x) for x in flags)))
    server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
    threading.Thread(target=server.serve_forever,daemon=True).start();base=f'http://127.0.0.1:{server.server_port}/tirechaos/'
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
            for arm in ('stock','positive','negative'):
                con=browser.new_context(viewport={'width':960,'height':540},device_scale_factor=1);page=con.new_page()
                console[arm]=[];errors[arm]=[]
                page.on('console',lambda m,a=arm:console[a].append(m.type+': '+m.text))
                page.on('pageerror',lambda e,a=arm:errors[a].append(str(e)))
                page.goto(base+arm+'.html?qa=1',wait_until='domcontentloaded',timeout=90000);page.locator('#play').click(timeout=15000)
                page.wait_for_function('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.afternoon_qa_actual && !!window.__tireChaosStatus?.experimental_features',timeout=360000)
                d=page.evaluate('window.__tireChaosStatus');on=arm=='positive';actual=d['afternoon_qa_actual']
                assert d['renderer']=='gl_compatibility' and d['physics_engine']=='Jolt Physics' and d['physics_hz']==120 and d['physical_units'] is False,d
                assert d['biome']==0 and d['stage_score']==0 and d['shots']>0 and d['career_selected_tire']=='child_bike',d
                feature=d['experimental_features']['irish_meadow_afternoon_review']
                assert feature['runtime_effective'] is on and feature['saved'] is False and feature['default_on'] is False,feature
                path='res://assets/skies/'+('rustig_koppie_puresky.hdr' if on else 'sunflowers_puresky.hdr')
                assert actual['active'] is on and actual['sky_photo']==path,actual
                assert actual['sky_shader']==('res://shaders/irish_afternoon_horizon.gdshader' if on else 'res://shaders/irish_regional_sky.gdshader'),actual
                if on:assert actual['sky_size']==[2048,1024],actual
                az=math.radians(214.892578125 if on else 216.);e=math.radians(28.388671875 if on else 43.1)
                direction=[math.sin(az)*math.cos(e),math.sin(e),-math.cos(az)*math.cos(e)]
                assert max(abs(a-b) for a,b in zip(actual['direction'],direction))<1e-5 and max(abs(a-b) for a,b in zip(actual['light_direction'],direction))<1e-5,actual
                assert len(actual['water'])==4 and all(x['photo']==path and max(abs(a-b) for a,b in zip(x['direction'],direction))<1e-5 for x in actual['water']),actual
                assert math.isclose(actual['energy'],.98 if on else .88,abs_tol=1e-5),actual
                page.screenshot(path=str(out/(arm+'-ready.png')),timeout=120000)
                canvas=page.locator('#canvas');canvas.focus();page.keyboard.press('Space')
                page.wait_for_function('()=>window.__tireChaosStatus?.afternoon_qa_actual?.motion?.length===5',timeout=360000)
                motion=page.evaluate('window.__tireChaosStatus')
                samples=motion['afternoon_qa_actual']['motion']
                assert [x['tick'] for x in samples]==[30,60,120,180,240] and all(x['state']=='RUNNING' for x in samples),samples
                assert math.dist(samples[0]['p'],samples[-1]['p'])>1.0 and all(math.isfinite(v) for x in samples for v in x['p']+x['v']),samples
                page.screenshot(path=str(out/(arm+'-run.png')),timeout=120000)
                rows[arm]={'ready':d,'run':motion,'motion':samples}
                bad=[x for x in console[arm] if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
                assert not bad and not errors[arm],(arm,bad,errors[arm])
                print('WEB ACTUAL',arm,json.dumps({'sky':actual,'ticks':samples,'renderer':d['renderer'],'world':d['physical_bounds']}),flush=True)
                con.close()
            browser.close()
    finally:
        server.shutdown()
        (out/'browser-status.json').write_text(json.dumps(rows,indent=2));(out/'browser-console.json').write_text(json.dumps({'console':console,'errors':errors},indent=2))
assert len(rows)==3
for key in ('physical_bounds','terrain_variant','terrain_shader','world_targets','career_selected_tire','tire_position','shots','stage_score','render_scale','render_msaa','render_taa'):
    assert rows['stock']['ready'][key]==rows['positive']['ready'][key]==rows['negative']['ready'][key],key
for key in ('backend','shadow_map_enabled','capacity','query_budget_per_tick'):
    assert rows['stock']['ready']['shadow_projection'].get(key)==rows['positive']['ready']['shadow_projection'].get(key)==rows['negative']['ready']['shadow_projection'].get(key),key
# Real physics samples at exact game ticks, not wall-clock/browser render times.
for a,b,c in zip(rows['stock']['motion'],rows['positive']['motion'],rows['negative']['motion']):
    assert a['tick']==b['tick']==c['tick'] and a['score']==b['score']==c['score'] and a['hit_ids']==b['hit_ids']==c['hit_ids'],(a,b,c)
    assert max(math.dist(a['p'],b['p']),math.dist(a['p'],c['p']),math.dist(a['v'],b['v']),math.dist(a['v'],c['v']))<=0.0001,(a,b,c)
# Asynchronous browser frames are not claimed exact whole-frame matches.
# Fixed sky crop excludes HUD; original source is static and view is READY.
ready={a:Image.open(out/(a+'-ready.png')).convert('RGB') for a in rows}
assert all(im.size==(960,540) for im in ready.values())
def mad(a,b,roi):
    return sum(ImageStat.Stat(ImageChops.difference(ready[a].crop(roi),ready[b].crop(roi))).mean)/3.
sky=(285,100,675,175);ground=(260,325,700,460)
metrics={'stock_negative_sky_abs':mad('stock','negative',sky),'positive_sky_abs':mad('stock','positive',sky),'positive_ground_abs':mad('stock','positive',ground)}
# Original rejected cobalt response at this actual screenshot ROI was
# blue-red135, std0.  Preserve this gate.  But a physically neutral
# *below-tangent* hemisphere must not retain stretched azimuth columns.
horizon=ready['positive'].crop((300,132,650,151));stat=ImageStat.Stat(horizon)
metrics['corrected_horizon_mean_rgb']=stat.mean
metrics['corrected_horizon_stddev_rgb']=stat.stddev
metrics['corrected_horizon_blue_minus_red']=stat.mean[2]-stat.mean[0]
rays=rows['positive']['ready']['afternoon_qa_actual']['sky_rays']
metrics['actual_camera_rays']=rays
# Known unobstructed left streak from exact previous raw at y150,160;
# only assess real camera rays beyond the shader 2.6-degree fade.
# Prior raw RGB span at y150, x60..300 is (56,50,37).
deep_rows={}
for y in (150,160):
    candidates=[q for q in rays if q['pixel'][1]==y and q['pixel'][0] in (60,100,150,200,250,300) and q['y']<-.045]
    if len(candidates)>=3:
        samples=[ready['positive'].getpixel(tuple(q['pixel'])) for q in candidates]
        deep_rows[y]={'samples':samples,'max_rgb_spread':max(max(c)-min(c) for c in zip(*samples))}
metrics['deep_actual_sky_rows']=deep_rows
# True above-tangent sky must retain source colour variation.  Check actual
# rays rather than incorrectly requiring variation in synthetic lower sky.
high=[q for q in rays if q['pixel'][1]==100 and q['pixel'][0] in (60,100,150,200,250,300) and q['y']>0.004]
high_rgb=[ready['positive'].getpixel(tuple(q['pixel'])) for q in high]
metrics['actual_above_tangent_samples']=high_rgb
metrics['actual_above_tangent_rgb_spread']=max((max(c)-min(c) for c in zip(*high_rgb)),default=0)
(out/'browser-raster.json').write_text(json.dumps(metrics,indent=2))
assert metrics['corrected_horizon_blue_minus_red']<=100.0,metrics
assert deep_rows and all(row['max_rgb_spread']<=20 for row in deep_rows.values()),metrics
assert len(high_rgb)>=3 and metrics['actual_above_tangent_rgb_spread']>=8,metrics
assert metrics['stock_negative_sky_abs']<=2.0 and metrics['positive_sky_abs']>=4.0 and metrics['positive_ground_abs']>=2.0,metrics
print('ACTUAL WEB SAME PACK SOURCE HDR, WATER REFLECTION AND EXACT-TICK SOLVER PARITY GREEN',flush=True)
