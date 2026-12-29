"""Held independent verifier for real legal grounded rolling source; not visual acceptance."""
from __future__ import annotations
import argparse,hashlib,json,math,pathlib
from PIL import Image,ImageChops,ImageStat
ARMS=('stock','solid','hybrid','negative')
OFFSETS=(0,3,7,11)
def canonical(x):return hashlib.sha256(json.dumps(x,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()
def decode(root,row):
    rec=row['saved_png'];f=row['physical']['frame'];assert rec['name']==f'frame_{f:04d}.png'
    p=root/rec['name'];assert hashlib.sha256(p.read_bytes()).hexdigest()==rec['sha256']
    with Image.open(p) as im:assert im.format=='PNG';im.verify()
    with Image.open(p) as im:im.load();assert im.size==(1280,720)==tuple(rec['size']);rgb=im.convert('RGB')
    assert max(ImageStat.Stat(rgb).stddev)>.1 and rec['actual_draw_calls']>0 and rec['actual_primitives']>0
    return rgb
def load(root,arm,revision,physics_only,full_reference=None):
    q=json.loads((root/'take.json').read_text())
    assert q['revision']==revision and q['arm']==arm and q['physics_only']==physics_only and q['verdict']=='PASS' and not q['errors']
    captured=full_reference is not None
    assert q['native_capture_prefix_only']==captured and not (captured and physics_only)
    assert q['actual_flags']==([False]*3 if arm=='stock' else [True]*3) and q['actual_hybrid']==(arm=='hybrid')
    assert q['initial']['natural_launch'] and q['initial']['tire_id']=='child_bike'
    lane=q['initial']['source_ready_lane'];assert math.isclose(lane['legal_aim_degrees'],25.,abs_tol=1e-4) and lane['actual_target_shape_sweep_m']==15. and lane['cast_safe']>=.999 and lane['cast_unsafe']>=.999
    rows=q['physical_rows'];needed=q['actual_contact_trigger']+12 if captured else 48
    assert len(rows)==needed and [r['physical']['frame'] for r in rows]==list(range(needed))
    if captured:
        assert len(full_reference['physical_rows'])==48 and [r['physical'] for r in rows]==[r['physical'] for r in full_reference['physical_rows'][:needed]]
        assert q['initial']==full_reference['initial'] and q['actual_contact_trigger']==full_reference['actual_contact_trigger']
    assert [json.loads(l) for l in (root/'rows.jsonl').read_text().splitlines()]==rows
    assert all(r['physical']['state']=='RUNNING' and not r['physical']['hit_ids'] for r in rows)
    trigger=q['actual_contact_trigger'];assert 1<=trigger<37
    qualifying=lambda r:r['physical']['contact'] and r['physical']['contact']['kind'] in ('GRASS','DIRT','MUD') and r['physical']['contact']['speed']>=5 and r['physical']['contact']['impulse_ns']>0
    pairs=[i for i in range(1,len(rows)) if qualifying(rows[i-1]) and qualifying(rows[i]) and not rows[i]['physical']['hit_ids']]
    assert all(not r['physical']['hit_ids'] for r in rows[trigger:trigger+12]),'actual grounded window target confound'
    assert pairs and pairs[0]==trigger,'actual ground window must be selected by predeclared physical criterion, not effects'
    images={};evidence={}
    source=rows[-1]['source_rolling']['textured']
    roles={r['physical']['contact']['kind'] for r in rows if r['physical']['contact']}
    assert 'GRASS' in roles and roles<={'GRASS','DIRT'},'actual isolated dry grass/soil route required'
    if arm=='stock':assert not source
    else:
        assert source['positive_solver_ticks']>0 and source['emitted_grass_blades']+source['emitted_dry_grains']>0
        if arm=='hybrid':assert source['hybrid_dry_contacts']>0 and source['emitted_dust']==0 and any(r['source_rolling']['stock'].get('hybrid_fine_dust_active') for r in rows)
        else:assert source['emitted_dust']>0 and 'hybrid_dry_contacts' not in source
    if physics_only:
        assert q['last_actual_draw']==-1 and all(not row['rendered'] and not row['rolling'] and 'saved_png' not in row for row in rows)
    else:
        assert q['renderer']=='forward_plus' and q['driver']=='vulkan' and any(v in q['gpu'].lower() for v in ('llvmpipe','lavapipe'))
        drawn=[r for r in rows if r['rendered']];assert [r['physical']['frame'] for r in drawn]==list(range(trigger,trigger+12)) and q['last_actual_draw']==trigger+11
        assert all(not r['physical']['hit_ids'] for r in drawn) and sum(bool(qualifying(r)) for r in drawn)>=3,'actual grounded drawn window must have multiple real positive contacts, no target hit'
        assert all(not r['rolling'] and 'saved_png' not in r for r in rows if not r['rendered'])
        for r in drawn:
            if 'saved_png' in r:images[r['physical']['frame']]=decode(root,r)
        assert set(images)=={trigger+i for i in OFFSETS}
        stock=[r['rolling']['stock_dust'] for r in drawn];surface=[r['rolling']['textured'] for r in drawn];pools=[m for r in drawn for m in r['rolling']['pools']]
        if arm!='stock':
            assert all(surface) and max(x['positive_solver_ticks'] for x in surface)>0
            assert any(x['emitted_dust']+x['emitted_grass_blades']+x['emitted_dry_grains']+x['emitted_wet_mud']>0 for x in surface)
            assert all(x['physical_colliders']==0 and x['visual_only'] for x in surface)
            assert pools and all(p['actual_mesh']=='QuadMesh' and p['actual_source_atlas']=='res://assets/surface_fx/contact_atlas.png' for p in pools)
            captured=[p for r in drawn if r['physical']['frame'] in images for p in r['rolling']['pools']]
            if arm=='hybrid':
                assert any(v.get('hybrid_fine_dust_active') and v.get('emitting') and abs(v.get('actual_quad_m',0)-.44)<1e-5 and abs(v.get('actual_alpha',0)-.47)<1e-5 and v['actual_shader']=='res://shaders/impact_dust.gdshader' for v in stock),'real released fine billboard bound and emitting required'
                assert all(x['emitted_dust']==0 for x in surface)
                assert any(p['role_name'] in ('Fine grass blades','Fine dry grains') and p['visible']>0 and any(e['framed'] for e in p['examples']) for p in captured),'actual visible alpha material chips required'
            assert any(p['visible']>0 and any(e['framed'] for e in p['examples']) for p in captured),'actual visible textured rolling sprites not in captured images'
        else:
            assert all(not v for v in surface) and not pools
            assert any(v.get('contact_frames',0)>0 for v in stock),'actual stock rolling dust contact witness missing'
        evidence={'actual_drawn_ground_contacts':sum(bool(qualifying(r)) for r in drawn),'actual_rolling_textured_peak_visible':max([p['visible'] for p in pools]+[0]),'actual_positive_solver_ticks':max([v.get('positive_solver_ticks',0) for v in surface]+[0]),'actual_ground_roles':sorted({r['physical']['contact']['kind'] for r in drawn if qualifying(r)}),'actual_stock_dust_contact_frames':max([v.get('contact_frames',0) for v in stock]+[0])}
    return q,images,evidence
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for a in ARMS:p.add_argument('--'+a,required=True,type=pathlib.Path)
    p.add_argument('--expected-revision',required=True);p.add_argument('--expected-physical-sha256',required=True);p.add_argument('--full-headless-root',required=True,type=pathlib.Path);p.add_argument('--output',required=True,type=pathlib.Path);a=p.parse_args()
    assert len(a.expected_physical_sha256)==64,'independent actual headless reference required before native'
    full={arm:load(a.full_headless_root/arm,arm,a.expected_revision,True)[0] for arm in ARMS}
    all_data={arm:load(getattr(a,arm),arm,a.expected_revision,False,full[arm]) for arm in ARMS};base,base_images,_=all_data['stock']
    physical=lambda q:[r['physical'] for r in q['physical_rows']]
    full_base=full['stock'];digest=canonical(physical(full_base));assert digest=='77fff067829f7323cebcd053ad4bc100dab2a24d77eae9d101a1947d91a5eab0' and digest==a.expected_physical_sha256
    for arm,q in full.items():assert q['initial']==full_base['initial'] and q['actual_contact_trigger']==full_base['actual_contact_trigger'] and physical(q)==physical(full_base)
    assert full['solid']['physical_rows'][-1]['source_rolling']==full['negative']['physical_rows'][-1]['source_rolling'],'full exact negative source equality'
    for arm,(q,im,ev) in all_data.items():
        assert q['initial']==base['initial'] and q['actual_contact_trigger']==base['actual_contact_trigger'] and physical(q)==physical(base),'actual source/physical rolling route mismatch'
        if im:
            assert [(r['camera_transform'],r['camera_fov']) for r in q['physical_rows'] if r['rendered']]==[(r['camera_transform'],r['camera_fov']) for r in base['physical_rows'] if r['rendered']],'actual inspection camera mismatch'
    source_last={arm:q['physical_rows'][-1]['source_rolling'] for arm,(q,im,ev) in all_data.items()}
    if source_last:
        stable=('positive_solver_ticks','no_positive_ticks','emitted_dust','emitted_grass_blades','emitted_dry_grains','emitted_wet_mud','actual_high_contact_pulses','actual_pulse_grass_blades','actual_pulse_wet_mud','actual_medium_shards','actual_medium_shard_pulses')
        assert all(source_last['solid']['textured'][k]==source_last['negative']['textured'][k] for k in stable),'explicit negative real emission ledger mismatch'
    report={'source_last':source_last,'revision':a.expected_revision,'physics_only':False,'native_capture_rows_each':len(base['physical_rows']),'actual_full_headless_replay_rows_each':48,'no_full_native_48_claim':True,'actual_all_native_capture_prefix_matches_same_arm_full_replay':True,'actual_physical_sha256':digest,'actual_contact_trigger':base['actual_contact_trigger'],'actual_visual_evidence':{arm:ev for arm,(q,im,ev) in all_data.items()},'visual_acceptance':False,'production_promotion':False}
    if all_data:
        report['fully_decoded_images']=sum(len(im) for q,im,ev in all_data.values())
        report['actual_raw_pixel_changed']={arm:{str(i):sum(max(px)>8 for px in ImageChops.difference(base_images[i],im[i]).getdata()) for i in base_images} for arm,(q,im,ev) in all_data.items() if arm!='stock'}
        assert any(report['actual_raw_pixel_changed']['solid'].values()),'no actual raw rolling source pixel delta'
        solid=all_data['solid'][1];hybrid=all_data['hybrid'][1];negative=all_data['negative'][1]
        roi=(370,270,910,610)
        pix=lambda a,b:sum(max(px)>8 for px in ImageChops.difference(a.crop(roi),b.crop(roi)).getdata())
        report['close_actual_rolling_crop']=roi
        report['close_actual_hybrid_vs_solid']={str(i):pix(hybrid[i],solid[i]) for i in solid}
        report['close_actual_negative_control_drift']={str(i):pix(negative[i],solid[i]) for i in solid}
        assert any(report['close_actual_hybrid_vs_solid'][i]>report['close_actual_negative_control_drift'][i] for i in report['close_actual_hybrid_vs_solid']),'actual hybrid material change must exceed same-source control drift'
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
if __name__=='__main__':main()
