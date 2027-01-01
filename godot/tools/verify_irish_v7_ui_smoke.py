#!/usr/bin/env python3
"""Independent byte/identity and actual input receipt verifier; no editorial pass."""
import hashlib,json,math,sys,struct,zlib
from pathlib import Path
from PIL import Image
raw,source,arm=Path(sys.argv[1]),sys.argv[2],sys.argv[3]
profile=json.loads(Path(sys.argv[4]).read_text())
d=raw/'capture'; errors=[]
def ck(ok,msg):
    if not ok: errors.append(msg)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
try:
    r=json.loads((d/'report.json').read_text())
    ck(r['source']==source and r['arm']==arm,'exact source/arm')
    ck((d/'native.exit').read_text().strip()=='0','actual native process exited 0')
    ck(r['renderer']=='forward_plus' and r['driver']=='vulkan' and any(v in r['adapter'].lower() for v in ('llvmpipe','lavapipe')),'independent software Vulkan identity')
    ck(r['engine']['major']==4 and r['engine']['minor']==8 and r['taa'] is True and r['msaa']==1 and r['scale']==1.0,'original full quality TAA/2x/native render scale')
    ck(r['failures']==0 and r['checks']>=20 and not r['editorial_accepted'],'all actual native gates; no editorial claim')
    ui=['career_launch_instrument','career_stock_compact_ready','hud_motion_review']
    expected=profile+[('--' if arm=='positive' else '--no-')+x.replace('_','-') for x in ui]
    ck((d/'flags.txt').read_text().splitlines()==expected,'exact common profile plus exclusive UI changes')
    ck(r['cli_args'][:len(expected)]==expected,'actual process accepted exact start args')
    f=r['feature_state']
    ck(len(f)==93,'actual complete source registry')
    for key in ui:
        ck(f[key]['runtime_effective']==(arm=='positive') and f[key]['cli_locked'] and not f[key]['saved'],'actual effective UI '+key)
    g=r['ready_geometry']; ck(g['inside'] and not g['overlap'] and g['nav_clear'],'actual controls contained/separated')
    ck(g['instrument_active']==(arm=='positive') and not g['stock_active'],'one authoritative READY owner')
    ck(r['observed_legacy_modes']['actual_garage'] and not r['observed_legacy_modes']['actual_global_menu'],'existing Modes-to-Garage contradiction independently observed')
    start=r['initial']
    ck(start['state']=='READY' and start['power']==12 and start['aim']==0 and start['hits']==0 and start['score']==0,'ordinary initial launch state')
    names=['00-actual-ready','running-040','running-110','running-180']
    ck([q['name'] for q in r['rows']]==names,'exact four original views')
    hashes=[]
    for i,q in enumerate(r['rows']):
        p=d/q['path']; ck(p.parent==d and p.name==names[i]+'.png','original frame path')
        im=Image.open(p);im.load();ck(im.size==(1280,720) and im.format=='PNG','native exact PNG size/format')
        h=sha(p);ck(h==q['sha256'],'exact original PNG SHA256');hashes.append(h)
        ck(q['hud_class'].endswith('/cinematic_hud_art.gd' if arm=='positive' else '/descent_hud_art.gd'),'actual existing HUD class')
        b=q['body']; ck(all(math.isfinite(x) for key in ['position','velocity','angular'] for x in b[key]),'finite actual tire state')
        ck(all(math.isfinite(x) for x in q['camera']),'finite actual camera')
        if i:
            ck(b['state']=='RUNNING' and b['run']==start['run']+1 and b['shots']==start['shots']-1,'single real authoritative launch')
            ck(q['observed_engine_tick']>=[40,110,180][i-1],'actual motion sampling')
            ck(not q['launch_controls_visible'],'READY controls hidden during actual run')
        else:ck(b['state']=='READY' and q['launch_controls_visible'],'actual stock READY')
    ck(len(set(hashes))==4,'four distinct original PNGs')
    ck(r['rows'][-1]['body']['path']>1,'genuine motion no synthetic scene')
    ck((d/'actual.jsonl').stat().st_size>0,'original actual gameplay trace')
    ck(r['same_physics_across_render_cadence_claim'] is False,'no cadence parity claim')
except Exception as exc:errors.append(str(exc))
report={'source':source,'arm':arm,'errors':errors,'result':'PASS' if not errors else 'FAIL','editorial_accepted':False}
(raw/'independent.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2));sys.exit(bool(errors))
