"""Actual source contact review: strict physics/ledger parity before optional real native image/debris comparison."""
import argparse, hashlib, json, math
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

def decode(path,record):
    b=path.read_bytes();assert hashlib.sha256(b).hexdigest()==record['sha256']
    with Image.open(path) as raw:
        assert raw.format=='PNG';raw.verify()
    with Image.open(path) as raw:
        raw.load();assert raw.size==(1280,720)==tuple(record['size'])
        im=raw.convert('RGB')
    assert max(ImageStat.Stat(im).stddev)>.1,'flat actual framebuffer'
    assert record['actual_draw_calls']>0 and record['actual_primitives']>0
    return im

REFERENCE_PHYSICAL_SHA256='26c2e8b0681833f0fc868270e67e16f6a2cca3d55e1145a4faa03c2548228ce8'
REFERENCE_EVENTS_SHA256='4ced4c19dd5ee86ecfbaba5a5fb2189da3c2576100d6166e531405a57552a533'
def canonical_digest(x):
    return hashlib.sha256(json.dumps(x,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()).hexdigest()

def delta(a,b):
    d=ImageChops.difference(a,b)
    return {'pixels':a.width*a.height,'gt8':sum(max(x)>8 for x in d.getdata()),'gt32':sum(max(x)>32 for x in d.getdata()),'mean_abs_rgb':sum(ImageStat.Stat(d).mean)/3}
def load(root,arm,revision,physics_only,full_reference=None):
    q=json.loads((root/'take.json').read_text())
    assert q['revision']==revision and q['arm']==arm and q['physics_only']==physics_only and q['verdict']=='PASS' and not q['errors']
    captured=full_reference is not None
    assert q['native_capture_prefix_only']==captured and not (captured and physics_only)
    assert q['actual_surface_atlas']==(arm=='solid') and q['actual_shared_chip_atlas']==(arm=='solid') and q['actual_shared_material_shards']==(arm=='solid')
    assert q['actual_scoped_only']==(arm=='scope') and q['actual_chip_atlas']==(arm in ('solid','scope')) and q['actual_material_shards']==(arm in ('solid','scope'))
    assert q['staged_once_not_natural'] and q['initial']['named_first_swept_contact'] and q['initial']['mass_kg']>=200 and math.isclose(math.dist(q['initial']['velocity'],[0,0,0]),100/3.6,abs_tol=.001)
    assert q['camera']['inspection_fixed_not_game_camera'] and q['camera']['source_no_terrain_occlusion'] and q['fps']==30 and q['physics_hz']==120
    rows=q['rows'];needed=q['first_hit_frame']+10 if captured else 36
    assert len(rows)==needed and [x['physical']['frame'] for x in rows]==list(range(needed))
    if captured:
        assert len(full_reference['rows'])==36 and [r['physical'] for r in rows]==[r['physical'] for r in full_reference['rows'][:needed]]
        assert q['initial']==full_reference['initial'] and q['camera']==full_reference['camera'] and q['actual_events']==full_reference['actual_events']
        assert q['first_hit_frame']==full_reference['first_hit_frame']
    streamed=[json.loads(line) for line in (root/'rows.jsonl').read_text().splitlines()]
    assert streamed==rows,'actual incremental row evidence differs from final manifest'
    assert all(x['physical']['state']=='RUNNING' and x['physical']['time_scale']==1 and x['camera_transform']==q['camera']['transform'] for x in rows)
    ticks=[x['physical']['game_tick'] for x in rows];assert all(y>x for x,y in zip(ticks,ticks[1:]))
    first=q['first_hit_frame'];id=q['initial']['id'];assert 1<=first<27 and id not in rows[first-1]['physical']['hit_ids'] and id in rows[first]['physical']['hit_ids']
    assert rows[-1]['physical']['target_broken'] and len(rows[-1]['physical']['fragments'])>=3
    assert any(r['physical']['positive_terrain_manifolds'] for r in (full_reference['rows'] if captured else rows)), 'actual complete physical source must contain true terrain manifold'
    events=q['actual_events'];hits=[x['data'] for x in events if x['event']=='career_hit'];assert len(hits)==1 and hits[0]['target']==id and hits[0]['evidence_type']=='solver_manifold' and hits[0]['evidence_ns']>0 and hits[0]['speed_mps']>70/3.6
    contacts=[x['data'] for x in events if x['event']=='career_moving_prop_impact'];assert contacts and contacts[0]['direct'] and contacts[0]['first_scored_hit'] and contacts[0]['impulse_ns']>0 and contacts[0]['evidence_type']=='solver_manifold'
    release=[x['data'] for x in events if x['event']=='career_moving_crate_release'];assert len(release)==1 and release[0]['pieces']>=3
    score=[x['data'] for x in events if x['event']=='score'];assert len(score)==1 and score[0]['target']==id
    images={};evidence={}
    if physics_only:
        assert q['last_actual_draw_frame']==-1 and all(not x['native_rendered_frame'] and not x['effects'] and 'saved_png' not in x for x in rows)
    else:
        assert q['renderer']=='forward_plus' and q['driver']=='vulkan' and any(k in q['gpu'].lower() for k in ('llvmpipe','lavapipe')),'actual CPU software Vulkan native render required'
        expected={0,first,first+2,first+5,first+9}
        rendered=[x for x in rows if x['native_rendered_frame']]
        assert q['last_actual_draw_frame']==first+9 and [x['physical']['frame'] for x in rendered]==list(range(first+10))
        assert all(not x['effects'] and 'saved_png' not in x and 'actual_tire_projected_box' not in x for x in rows[first+10:])
        for row in rendered:
            if 'saved_png' in row:
                f=row['physical']['frame'];rec=row['saved_png'];assert rec['name']==f'frame_{f:04d}.png'
                images[f]=decode(root/rec['name'],rec)
        assert set(images)==expected
        assert any(r['actual_tire_center_framed'] and r['actual_target_center_framed'] for r in rows[first:first+10] if r['physical']['frame'] in images),'actual contact lacks context'
        bursts=[b for row in rendered for b in row['effects']['impact'] if b['reported']]
        assert all(b['valid'] and b['actual_candidate_count']==1 for b in bursts)
        assert len({b['actual_age'] for b in bursts})>1 and any(b['actual_emitting'] for b in bursts),'actual burst emission/animation must be observed before draw disable'
        assert bursts,'actual source collision did not spawn observed impact chips'
        mesh_types=set(b['actual_mesh'] for b in bursts)
        if arm in ('stock','negative'):
            assert mesh_types=={'BoxMesh'} and all(not b['reported']['texture_only'] and not b['actual_source_atlas'] for b in bursts),'stock must expose actual legacy block chips, not silently use newer source'
        else:
            assert mesh_types=={'QuadMesh'} and all(b['reported']['texture_only'] and b['actual_source_atlas']=='res://assets/impact_fx/contact_chips.png' and b['actual_shadow']==0 and b['actual_amount']>0 for b in bursts),'actual bound source alpha chip texture/mesh/shadow required'
        medium=[x for row in rendered for x in row['effects']['medium']]
        wood=[x for x in medium if x['kind']==0 and not x['rolling_contact']]
        if arm in ('solid','scope'):
            assert wood and max(x['actual_visible'] for x in wood)>=3 and max(x['actual_tumbled'] for x in wood)>=3
            assert all(x['source_impulse_ns']>0 and x['physical_colliders']==0 and x['visual_only'] for x in medium)
            assert all(m['mesh_type']=='ArrayMesh' and m['vertices']>=60 and m['vertices']==m['normals']==m['uv'] and m['actual_texture']=='res://assets/terrain/farm_wood_albedo.jpg' and not m['emission'] and m['shadow']==0 for x in wood for m in x['actual_mesh_bindings'])
            projected=[e['projected']['height_raw_px'] for row in rendered if row['physical']['frame'] in images for x in row['effects']['medium'] if x['kind']==0 and not x['rolling_contact'] for m in x['actual_mesh_bindings'] for e in m['examples'] if e['projected'] and not e['projected']['outside']]
            assert projected and max(projected)>=3,'actual recorded visible projected solid splinter insufficient for native review'
            variants={m['actual_geometry_sha256'] for x in wood for m in x['actual_mesh_bindings']}
            assert len(variants)>=2,'actual solid geometry lacks distinct shapes'
            assert all(x['min_extent_m']>0 and x['max_extent_m']>x['min_extent_m'] for x in wood)
            fractions=[]
            for row in rendered:
                tire=row['actual_tire_projected_box']
                if row['physical']['frame'] not in images or not tire or tire['outside'] or tire['height_raw_px']<=0:continue
                fractions.extend(e['projected']['height_raw_px']/tire['height_raw_px'] for x in row['effects']['medium'] if x['kind']==0 and not x['rolling_contact'] for m in x['actual_mesh_bindings'] for e in m['examples'] if e['projected'] and not e['projected']['outside'])
            assert fractions,'actual captured splinters lack relative visible tire scale'
        else:
            assert not medium,'material shard tier must be absent in stock/negative/texture-only arm'
            projected=[];fractions=[];variants=set()
        rolling=[r['effects']['rolling_snapshot'] for r in rendered if r['effects']['rolling_snapshot']]
        pools=[m for r in rendered for m in r['effects']['rolling_pools']]
        qualified_rolling=False
        if arm=='solid':
            assert rolling and pools and all(x['mesh']=='QuadMesh' and x['atlas']=='res://assets/surface_fx/contact_atlas.png' for x in pools)
            positive=max(x['positive_solver_ticks'] for x in rolling)
            if positive>0:
                assert any(x['emitted_dust']+x['emitted_grass_blades']+x['emitted_dry_grains']+x['emitted_wet_mud']>0 for x in rolling)
                assert max(x['visible'] for x in pools)>0,'actual grounded source textured rolling sprite render missing'
                qualified_rolling=True
            else:
                # The actual staged impact window is airborne. This is not
                # a rolling-proof pass; the independent actual legal
                # grounded rolling diagnostic remains mandatory.
                assert all(x['visible']==0 for x in pools)
        else:
            assert not rolling and not pools
        evidence={'actual_legacy_or_source_chip_mesh_types':sorted(mesh_types),'actual_chip_peak_extent_m':max(x['reported']['actual_max_extent_m'] for x in bursts),'actual_chip_peak_count':max(x['actual_amount'] for x in bursts),'actual_wood_visible_peak':max([x['actual_visible'] for x in wood]+[0]),'actual_wood_tumbled_peak':max([x['actual_tumbled'] for x in wood]+[0]),'actual_wood_projected_peak_px_in_captured_frames':max(projected+[0]),'actual_wood_projected_min_px_in_captured_frames':min(projected) if projected else 0,'actual_wood_projected_relative_tire_height_minmax':[min(fractions),max(fractions)] if fractions else [],'actual_wood_distinct_geometry_variants':sorted(variants),'actual_native_rendered_frames':len(rendered),'actual_burst_emission_age_values':sorted({b['actual_age'] for b in bursts}),'actual_rolling_pool_visible_peak':max([x['visible'] for x in pools]+[0]),'actual_grounded_rolling_qualified_in_this_impact_window':qualified_rolling,'separate_grounded_rolling_gate_mandatory':True}
    return q,images,evidence
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--stock',required=True,type=Path);p.add_argument('--solid',required=True,type=Path);p.add_argument('--negative',required=True,type=Path);p.add_argument('--scope',required=True,type=Path);p.add_argument('--expected-revision',required=True);p.add_argument('--full-headless-root',required=True,type=Path);p.add_argument('--output',required=True,type=Path);a=p.parse_args()
    roots={'stock':a.stock,'solid':a.solid,'scope':a.scope,'negative':a.negative}
    full={name:load(a.full_headless_root/name,name,a.expected_revision,True)[0] for name in roots}
    results={name:load(r,name,a.expected_revision,False,full[name]) for name,r in roots.items()}
    base,base_images,_=results['stock']
    physical=lambda q:[r['physical'] for r in q['rows']]
    events=lambda q:[{'event':r['event'],'data':r['data']} for r in q['actual_events']]
    full_base=full['stock']
    assert canonical_digest(physical(full_base))==REFERENCE_PHYSICAL_SHA256 and canonical_digest(events(full_base))==REFERENCE_EVENTS_SHA256,'actual full headless reference source solver or selected event digest differs'
    for name,q in full.items():assert physical(q)==physical(full_base) and events(q)==events(full_base) and q['initial']==full_base['initial'] and q['camera']==full_base['camera']
    for name,(q,im,evidence) in results.items():
        assert q['initial']==base['initial'] and q['camera']==base['camera'] and q['first_hit_frame']==base['first_hit_frame'],(name,'source/camera/contact frame mismatch')
        assert physical(q)==physical(base),(name,'actual game/solver/body/score/contact rows differ')
        assert events(q)==events(base),(name,'actual real target event data differs')
        assert (q['renderer'],q['driver'],q['gpu'],q['api'])==(base['renderer'],base['driver'],base['gpu'],base['api'])
    report={'revision':a.expected_revision,'physics_only':False,'native_capture_rows_each':len(base['rows']),'actual_full_headless_replay_rows_each':36,'no_full_native_36_claim':True,'arms':sorted(results),'actual_target':base['initial']['id'],'actual_first_hit_frame':base['first_hit_frame'],'all_36_actual_headless_replay_physical_rows_and_selected_event_data_exact':True,'all_actual_native_capture_prefix_matches_same_arm_full_replay':True,'exact_reference_headless_physical_sha256':REFERENCE_PHYSICAL_SHA256,'exact_reference_headless_events_sha256':REFERENCE_EVENTS_SHA256,'actual_selected_events':events(base),'actual_visual_evidence':{name:e for name,(q,im,e) in results.items()},'visual_acceptance':False,'production_promotion':False}
    # Native capture is required in this distinct split comparator.
    if results:
        broad=results['solid'][0];scoped=results['scope'][0]
        broad_bursts=[b for row in broad['rows'] if row['native_rendered_frame'] for b in row['effects']['impact']]
        scoped_bursts=[b for row in scoped['rows'] if row['native_rendered_frame'] for b in row['effects']['impact']]
        assert broad_bursts==scoped_bursts,'scoped actual emitted source chips/age/material differ from accepted broad source'
        def bound_medium(q):
            return [(row['physical']['frame'], x['kind'], x['source_impulse_ns'], x['min_extent_m'], x['max_extent_m'], [(m['actual_geometry_sha256'],m['actual_texture'],m['actual_mesh_aabb_m'],m['actual_allocated']) for m in x['actual_mesh_bindings']]) for row in q['rows'] if row['native_rendered_frame'] for x in row['effects']['medium']]
        assert bound_medium(broad)==bound_medium(scoped),'actual scoped solid material/geometry/source impulse differs'
        report['actual_scoped_hard_material_source_exact_to_broad']=True
        report['actual_scoped_shared_rolling_off']=not scoped['actual_surface_atlas'] and not scoped['actual_shared_material_shards'] and not scoped['actual_shared_chip_atlas']
        u,v=base['camera']['projected_source_target_uv'];assert all(math.isfinite(x) and 0<=x<1 for x in (u,v))
        x,y=round(1280*u),round(720*v);box=(max(0,x-128),max(0,y-128),min(1280,x+129),min(720,y+129))
        report['actual_target_roi_xyxy']=box
        report['actual_png_pair_deltas']={name:{str(i):{'full':delta(base_images[i],im[i]),'target_roi':delta(base_images[i].crop(box),im[i].crop(box))} for i in sorted(base_images)} for name,(q,im,e) in results.items() if name!='stock'}
        assert all(any(r['target_roi']['gt8']>0 for r in report['actual_png_pair_deltas'][name].values()) for name in ('solid','scope')),'no actual raw source effect comparison pixel difference'
        # Actual visual difference is measured; no attribution of every changed
        # pixel to a single particle, no beauty judgement or browser FPS claim.
        report['fully_decoded_images']=sum(len(im) for q,im,e in results.values())
    a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
if __name__=='__main__':main()
