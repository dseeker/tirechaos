#!/usr/bin/env python3
"""Actual exported browser wetbed source + ordinary Free Exploration UI. No game state writes."""
import hashlib,functools,http.server,json,pathlib,shutil,sys,tempfile,threading,math
from PIL import Image,ImageChops,ImageStat
from playwright.sync_api import sync_playwright
dist=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
manifest=json.loads((dist/'build-manifest.json').read_text())
for name in ('index.pck','index.wasm','index.js','index.html'):
 data=(dist/name).read_bytes();assert len(data)==manifest[name]['bytes'] and hashlib.sha256(data).hexdigest()==manifest[name]['sha256'],name
html=(dist/'index.html').read_text();marker='"--", "--v04-world-preview"'
assert html.count(marker)==1 and html.count('const WORLD_PREVIEW_EXPORT = true;')==1
common=['--irish-rolling-meadows','--irish-meadow-habitat-art','--irish-meadow-daylight-review','--irish-living-meadow','--skate-handheld-review','--irish-meadow-water-art','--irish-meadow-render-lod-review','--irish-meadow-distance-habitat-review']
rows={};console={};errors={}
with tempfile.TemporaryDirectory() as tmp:
 root=pathlib.Path(tmp,'tirechaos');root.mkdir()
 for file in dist.iterdir():
  if file.is_file():(root/file.name).symlink_to(file.resolve())
 for arm in ('stock','positive','negative'):
  flags=common+(['--irish-meadow-wetbed-review'] if arm!='stock' else [])+(['--no-irish-meadow-wetbed-review'] if arm=='negative' else [])
  (root/(arm+'.html')).write_text(html.replace(marker,marker+', '+', '.join(json.dumps(x) for x in flags)))
 server=http.server.ThreadingHTTPServer(('127.0.0.1',0),functools.partial(http.server.SimpleHTTPRequestHandler,directory=tmp))
 threading.Thread(target=server.serve_forever,daemon=True).start();base=f'http://127.0.0.1:{server.server_port}/tirechaos/'
 try:
  with sync_playwright() as pw:
   browser=pw.chromium.launch(executable_path=shutil.which('google-chrome') or shutil.which('chromium'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'])
   for arm in ('stock','positive','negative'):
    context=browser.new_context(viewport={'width':960,'height':540},device_scale_factor=1);page=context.new_page()
    console[arm]=[];errors[arm]=[]
    page.on('console',lambda m,a=arm:console[a].append(m.type+': '+m.text))
    page.on('pageerror',lambda e,a=arm:errors[a].append(str(e)))
    def wait(expr):
     page.wait_for_function(expr,timeout=360000);return page.evaluate('window.__tireChaosStatus')
    def coords(rect,d,frac=.5):
     vx,vy,vw,vh=d['qa_desktop_p0']['viewport'];cx,cy,cw,ch=rect
     canvas=page.locator('#canvas').bounding_box();return (canvas['x']+(cx+cw*frac-vx)*canvas['width']/vw,canvas['y']+(cy+ch*.5-vy)*canvas['height']/vh)
    def click_control(row,d):
     assert row.get('visible') and row['clipped'][2]>2 and row['clipped'][3]>2,row
     x,y=coords(row['clipped'],d);page.mouse.click(x,y)
    def snap(name):page.screenshot(path=str(out/(arm+'-'+name+'.png')),timeout=120000)
    def source_actual(d):
     on=arm=='positive';a=d['wetbed_qa_actual'];f=d['experimental_features']['irish_meadow_wetbed_review']
     assert a['active'] is on and f['runtime_effective'] is on and f['saved'] is False and f['default_on'] is False,(a,f)
     assert a['shader']==('res://shaders/irish_meadow_wetbed_web.gdshader' if on else 'res://shaders/regional_landcover_web.gdshader'),a
     if on:
      assert a['sites']==3 and len(a['textures'])==3,a
      for t in a['textures']:
       path='res://assets/terrain/highland_survey/wet_mud_'+('albedo' if t['key']=='color' else t['key'])+'.jpg'
       assert t['path']==path and t['size']==[2048,2048],t
     else:assert a['textures']==[],a
    page.goto(base+arm+'.html?qa=1',wait_until='domcontentloaded',timeout=90000);page.locator('#play').click(timeout=15000)
    d=wait('()=>window.__tireChaosStatus?.state==="READY" && !!window.__tireChaosStatus?.wetbed_qa_actual && !!window.__tireChaosStatus?.qa_desktop_p0')
    source_actual(d)
    assert d['renderer']=='gl_compatibility' and d['physics_engine']=='Jolt Physics' and d['physics_hz']==120 and d['physical_units'] is False,d
    snap('dry-ready');start=d
    # Ordinary F8 -> public Free Exploration card (actual current bounds).
    page.locator('#canvas').focus();page.keyboard.press('F8')
    d=wait('()=>window.__tireChaosStatus?.mode_hub_visible && !!window.__tireChaosStatus?.qa_desktop_p0_mode_cards')
    for _ in range(20):
     card=d['qa_desktop_p0_mode_cards'].get('11',{})
     if card.get('fully_visible'):break
     ux,uy=d['qa_mode_hub_scroll_center'];canvas=page.locator('#canvas').bounding_box();page.mouse.move(canvas['x']+ux*canvas['width'],canvas['y']+uy*canvas['height']);page.mouse.wheel(0,320)
     page.wait_for_timeout(650);d=page.evaluate('window.__tireChaosStatus')
    assert card.get('fully_visible'),card
    click_control(card,d)
    d=wait('()=>window.__tireChaosStatus?.scene?.endsWith("descent_explore.tscn") && window.__tireChaosStatus?.wetbed_qa_map?.visible')
    source_actual(d)
    # Enter the independently source-qualified dry-bank coordinates in the
    # actual product SpinBox text controls; never use a game-state setter.
    for key,value in [('x',127),('z',-58)]:
     for _ in range(12):
      row=d['wetbed_qa_map'][key]
      if row.get('fully_visible'):break
      sc=d['wetbed_qa_map']['scroll'];x,y=coords(sc['clipped'],d);page.mouse.move(x,y);page.mouse.wheel(0,220);page.wait_for_timeout(550);d=page.evaluate('window.__tireChaosStatus')
     assert row.get('fully_visible'),row
     click_control(row,d);page.keyboard.press('Control+A');page.keyboard.type(str(value),delay=40);page.keyboard.press('Enter')
     idx=0 if key=='x' else 1
     d=wait(f'()=>Math.abs(window.__tireChaosStatus?.wetbed_qa_map?.selected?.[{idx}]-({value}))<0.05')
    assert d['wetbed_qa_map']['confirm']['enabled'],d['wetbed_qa_map']
    click_control(d['wetbed_qa_map']['confirm'],d)
    d=wait('()=>window.__tireChaosStatus?.wetbed_qa_map?.visible===false && window.__tireChaosStatus?.state==="READY" && Math.abs(window.__tireChaosStatus?.tire_position?.[0]-127)<0.20 && Math.abs(window.__tireChaosStatus?.tire_position?.[2]+58)<0.20')
    assert d['career_selected_tire']=='child_bike',d
    # Actual source slider user input. Click toward 69.4°, then discrete
    # keyboard step correction with read-only real range values.
    want=69.4
    aim=d['qa_desktop_p0']['controls']['aim_slider'];assert aim['fully_visible'],aim
    lo,hi,step,value=aim['range']
    # Reset through the visible slider, then apply identical input history.
    x,y=coords(aim['bounds'],d,0.01);page.mouse.click(x,y)
    page.keyboard.press('Home')
    d=wait(f'()=>Math.abs(window.__tireChaosStatus?.qa_desktop_p0?.controls?.aim_slider?.range?.[3]-({lo}))<0.051')
    aim=d['qa_desktop_p0']['controls']['aim_slider']
    x,y=coords(aim['bounds'],d,(want-lo)/(hi-lo));page.mouse.click(x,y)
    page.wait_for_timeout(450);d=page.evaluate('window.__tireChaosStatus')
    for _ in range(50):
     value=d['qa_desktop_p0']['controls']['aim_slider']['range'][3]
     if abs(value-want)<=max(.051,step*.51):break
     page.keyboard.press('ArrowRight' if value<want else 'ArrowLeft')
     page.wait_for_timeout(260);d=page.evaluate('window.__tireChaosStatus')
    assert abs(value-want)<=max(.051,step*.51),(value,want)
    assert abs(d['qa_desktop_p0']['career_speed']-12.)<.01,d['qa_desktop_p0']
    # Require the actual server and node transforms to agree and remain
    # stable across at least 5 genuine physics frames after the final input.
    d=wait("""()=>{const h=window.__tireChaosStatus?.wetbed_qa_actual?.ready_history;
    if(!h || h.length<6)return false;const a=h.slice(-6),r=a[5];
    return r.freeze && r.time_scale===1 && a.every((q,i)=>q.freeze && q.time_scale===1 &&
    q.physics_frame===r.physics_frame-5+i && q.node.every((v,j)=>Math.abs(v-q.server[j])<=1e-6 && Math.abs(v-r.node[j])<=1e-6));}""")
    source_actual(d);snap('bank');bank=d
    page.locator('#canvas').focus();page.keyboard.press('Space')
    d=wait('()=>window.__tireChaosStatus?.wetbed_qa_actual?.motion?.some(x=>x.wet && x.site===0) && window.__tireChaosStatus?.wetbed_qa_actual?.motion?.some(x=>x.tick>=180 && !x.wet && x.entries>0)')
    m=d['wetbed_qa_actual']['motion']
    assert any(x['wet'] and x['site']==0 for x in m) and any(x['tick']>=180 and not x['wet'] and x['entries']>0 for x in m),m
    snap('run');rows[arm]={'start':start,'bank':bank,'run':d,'motion':m}
    bad=[x for x in console[arm] if any(k in x.lower() for k in ('script error','shader error','failed to compile','uncaught runtimeerror','webgl: invalid_operation','webgl: context lost'))]
    assert not bad and not errors[arm],(arm,bad,errors[arm])
    print('ACTUAL WEB WETBED SOURCE AND REAL UI WATER ROUTE',arm,json.dumps({'source':bank['wetbed_qa_actual'],'motion':m}),flush=True)
    context.close()
   browser.close()
 finally:
  server.shutdown();(out/'browser-status.json').write_text(json.dumps(rows,indent=2));(out/'browser-console.json').write_text(json.dumps({'console':console,'errors':errors},indent=2))
assert len(rows)==3
for key in ('tire_position','career_selected_tire','physical_bounds','terrain_variant','render_scale','render_msaa','render_taa','actual_career_file_sha256'):
 assert rows['stock']['bank'][key]==rows['positive']['bank'][key]==rows['negative']['bank'][key],key
for row in rows.values():assert row['bank']['actual_career_file_sha256']==row['run']['actual_career_file_sha256']
for key in ('node','server','mass','freeze','time_scale'):
 assert rows['stock']['bank']['wetbed_qa_actual']['ready_body'][key]==rows['positive']['bank']['wetbed_qa_actual']['ready_body'][key]==rows['negative']['bank']['wetbed_qa_actual']['ready_body'][key],key
for key in ('aim','career_speed'):
 assert rows['stock']['bank']['qa_desktop_p0'][key]==rows['positive']['bank']['qa_desktop_p0'][key]==rows['negative']['bank']['qa_desktop_p0'][key],key
# Compare shared actual exact solver ticks; asynchronous render capture may
# observe different terminal sample count but never manufacture physics.
by={a:{x['tick']:x for x in r['motion'] if x['tick']<=180} for a,r in rows.items()}
assert all(set(x)=={1,2,3,6,12,30,60,90,120,150,180} for x in by.values()),by
for k in by['stock']:
 a,b,c=(by[x][k] for x in ('stock','positive','negative'))
 assert all(a[t]==b[t]==c[t] for t in ('wet','site','entries','surface')) and max(math.dist(a['p'],b['p']),math.dist(a['p'],c['p']),math.dist(a['v'],b['v']),math.dist(a['v'],c['v']))<=.0001,(a,b,c)
# Browser near foreground must retain actual dry source appearance.
ims={a:Image.open(out/(a+'-dry-ready.png')).convert('RGB') for a in rows}
roi=(310,260,650,400)
mean=lambda a,b:sum(ImageStat.Stat(ImageChops.difference(ims[a].crop(roi),ims[b].crop(roi))).mean)/3.
report={'dry_positive_mad':mean('stock','positive'),'dry_negative_mad':mean('stock','negative')}
(out/'browser-raster.json').write_text(json.dumps(report,indent=2));assert max(report.values())<=2.0,report
# Browser source shader and water path are actual; native fixed overhead
# shots are the controlled substrate raster comparison.
print('ACTUAL WEB WETBED SOURCE AND EXACT-TICK REAL WATER ROUTE GREEN',flush=True)
