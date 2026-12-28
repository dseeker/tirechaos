"""QA-only raw witness verifier. No accepted trailer or synthetic raster."""
import hashlib
import json
import math
import pathlib
import sys
import numpy as np
from PIL import Image

def require(cond, msg):
    if not cond:
        raise ValueError(msg)

def actual_image(path, sha):
    require(path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == sha, f"missing/mismatched raw {path}")
    with Image.open(path) as im:
        require(im.format == "PNG" and im.size == (1280,720), "not actual raw 720p PNG")
        return np.asarray(im.convert("RGB"), dtype=np.int16)

def moving(take_path):
    doc=json.loads(take_path.read_text())
    require(doc['renderer']=='forward_plus' and doc['driver']=='vulkan' and doc['display']!='headless', 'not native render')
    releases=[r for r in doc['actual_runtime_events'] if r['event']=='snow_avalanche_release' and r['data']['impulse_ns']>0 and r['data']['chunks']>=3]
    require(releases, 'no independent actual physical release')
    actual={}
    for row in doc['rows']:
        for w in row.get('snow_plume_live_witness',[]):
            if w['amount'] != 190 or not w['qualified']: continue
            require(w['frame']==row['frame'] and w['process_frame']==row['engine_process_frame'] and w['physics_tick']==row['physics_tick'], 'plume not bound to actual same frame')
            require(w['one_shot'] and not w['finished'] and w['visible'] and 0<=w['observed_age_s']<=w['lifetime_s'] and w['excess_extent_m']>.05, 'lifecycle or AABB implausible')
            require(math.isclose(w['excess_extent_m'],max(w['local_aabb'][1])-2*w['mesh_padding_m'],abs_tol=1e-5), 'AABB padding mismatch')
            require(w['projected']['on_screen_px2']>=16, 'not projected')
            require(any(0<=w['first_tick']-r['physics_tick']<=4 and math.dist(w['origin'],r['data']['position'])<=0.6 for r in releases),'no exact physical slab release provenance')
            actual_image(take_path.parent/f"frame_{row['frame']:04d}.png",row['sha256'])
            actual[row['frame']]=(row['sha256'],w['projected']['clipped'])
    require(len(actual)>=2 and len({v[0] for v in actual.values()})>=2, 'missing two distinct actual qualified raw frames')
    return {'native_frames_for_human_review':actual, 'visual_acceptance':'pending independent pixel and human review'}

def frozen(path):
    doc=json.loads(path.read_text())
    source=json.loads((path.parent/'source.json').read_text())
    require(source['separate_replay'] and source['renderer']=='forward_plus' and source['driver']=='vulkan' and source['display']!='headless','not separate actual native replay')
    require(len(source['source_sha'])==40 and source['route']['id']=='EVEREST-TARGET-1474' and source['route']['actual_named_swept_contact'],'incorrect source/route')
    runtime=path.parent.parent/'runtime.jsonl'
    require(hashlib.sha256(runtime.read_bytes()).hexdigest()==source['runtime_sha256'],'runtime hash mismatch')
    events=[json.loads(line) for line in runtime.read_text().splitlines() if line]
    live=source['live']
    require(live['id']==doc['id'] and live['amount']==190 and live['qualified'] and any(r['event']=='snow_avalanche_release' and r['data']['impulse_ns']>0 and r['data']['chunks']>=3 and 0<=live['first_tick']-r['physics_tick']<=4 and math.dist(live['origin'],r['data']['position'])<=.6 for r in events),'missing actual slab release provenance')
    require(any(r['event']=='physical_target_hit' and r['data']['id']=='EVEREST-TARGET-1474' and r['data']['speed_mps']>=25 and r['data']['normal_impulse_ns']>0 for r in events),'missing actual named physical hit')
    require(doc['accepted_source'] and doc['restored'] and len(doc['arms'])==3,'frozen source witness failed')
    a,b,c=doc['arms']
    require([r['name'] for r in [a,b,c]]==['a','off','a_repeat'], 'wrong arms')
    require([r['actual_visible'] for r in [a,b,c]]==[True,False,True] and all(r['speed_scale']==0 for r in [a,b,c]),'not isolated visible control')
    require(a['process_frame']<b['process_frame']<c['process_frame'] and all(r['state']==doc['before'] for r in [a,b,c]),'view or physics changed')
    require(a['aabb']==c['aabb']==doc['aabb'],'live AABB not repeatable')
    x,y,w,h=doc['roi']['clipped']
    require(all(math.isfinite(v) for v in [x,y,w,h]) and x>=0 and y>=0 and x+w<=1280.001 and y+h<=720.001,'bad ROI')
    x0,y0,x1,y1=math.floor(x),math.floor(y),math.ceil(x+w),math.ceil(y+h)
    require((x1-x0)*(y1-y0)>=16,'tiny ROI')
    ims=[actual_image(path.parent/(r['name']+'.png'),r['sha256']) for r in [a,b,c]]
    aa=np.max(np.abs(ims[0]-ims[2]),axis=2)
    ab=np.max(np.abs(ims[0]-ims[1]),axis=2)
    ac=np.max(np.abs(ims[2]-ims[1]),axis=2)
    roi=np.zeros((720,1280),dtype=bool)
    roi[y0:y1,x0:x1]=True
    repeat=float(aa[roi].mean())
    off=float(min(ab[roi].mean(),ac[roi].mean()))
    changed=int(((ab>=8)&(ac>=8)&(aa<=4)&roi).sum())
    outside=float(max(ab[~roi].mean(),ac[~roi].mean())) if (~roi).any() else 0
    outside_repeat=float(aa[~roi].mean()) if (~roi).any() else 0
    require(off>=max(2,repeat*3) and changed>=max(16,int(roi.sum()*.005)),'plume A/off/A delta not above actual repeated-pose noise')
    require(outside<=max(.5,outside_repeat*3), 'global scene changed beyond projected plume')
    return {'roi_mean_repeat':repeat,'roi_mean_off_delta':off,'repeat_confirmed_pixels':changed,'outside_mean_delta':outside,'human_review':'required; no standalone marketing acceptance'}

if __name__=='__main__':
    try:
        require(len(sys.argv)==3 and sys.argv[1] in ('moving','frozen'),'usage moving|frozen manifest.json')
        print(json.dumps((moving if sys.argv[1]=='moving' else frozen)(pathlib.Path(sys.argv[2])),indent=2))
    except (ValueError, KeyError, TypeError, OSError) as exc:
        print(f"REJECT: {exc}",file=sys.stderr)
        sys.exit(1)
