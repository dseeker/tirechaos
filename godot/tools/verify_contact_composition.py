"""Verify actual scoped composed solver proofs and preserved formal snow functions."""
import argparse,gzip,hashlib,json,pathlib
p=argparse.ArgumentParser();p.add_argument('logs',type=pathlib.Path);a=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[1]
sha=lambda s:hashlib.sha256(s.encode()).hexdigest()
expected={'grass':('PHYSICAL ',108,'5c0c43bbe3927bfae1f8282f0ac74f240e4e30f5630ee1e26547c300f20deccb','SOLVER GRASS FLATTEN QA ',[6,12,6]),'earth':('PHYSICAL ',100,'eb3064a9941690e27a16cba652180c057fb0bfdfe54697199d004607074f3d1f','MAPPED EARTH ROI QA ',[6,8,6]),'snow':('MATCHED CONTACT ',5,'03886ec6b53624cce43998d373c1074d721e10baaa3c07db68532dfc2a8e88a8','SNOW CONTACT QA ',[31,31,31]),'mixed':('PHYSICAL ',240,'13fc7a2fa0102e52e486341096d4df070e4d8c8ccda6a06738c2fff6933a29ea','MIXED CONTACT QA ',[6,8,6])}
logs={};arms=('default','positive','negative')
for surf,(prefix,count,digest,qa,checks) in expected.items():
 rows={}
 for i,v in enumerate(arms):
  lines=gzip.decompress((a.logs/f'{surf}-{v}.log.gz').read_bytes()).decode().splitlines();logs[surf,v]=lines
  assert any(x==f'{qa}{checks[i]} checks, 0 failures' for x in lines)
  rows[v]=[x for x in lines if x.startswith(prefix)]
 assert len(rows['default'])==count and rows['default']==rows['positive']==rows['negative']
 assert sha('\n'.join(rows['default'])+'\n')==digest
 print(surf,count,'exact actual physical rows',digest)
roots=[[x.split()[2] for x in logs['grass',v] if x.startswith('ROOT SOURCE ')] for v in arms]
assert roots[0]==roots[1]==roots[2]==['7d0e2b7efa9b58fa694cb9723a8c6e3f4d8fef8e4c455234fd84ae17e2ce0cf7']
recovery=json.loads(next(x[len('RECOVERY '):] for x in logs['grass','positive'] if x.startswith('RECOVERY ')))
assert recovery['end']==0 and recovery['mid']<recovery['initial'] and recovery['stamps']==45
agg={v:[x for x in logs['snow',v] if x.startswith('SNOW AGGREGATE {')] for v in arms}
assert len(agg['positive'])==78 and agg['default']==agg['positive']==agg['negative']
assert sha('\n'.join(agg['positive'])+'\n')=='f4763f4c6820787f213e57a9742cecbb9f50ecd38556e6fb5e08b3383ac7ad1f'
parsed=[json.loads(x[len('SNOW AGGREGATE '):]) for x in agg['positive']]
assert all(x['matched'] and x['resolve_matched'] and x['actual_owner_manifolds'] for x in parsed)
stamped=[x for x in parsed if x['rut_after']>x['rut_before']];assert len(stamped)==13
landing=stamped[-1];assert landing['kind']=='POWDER' and landing['slip_mps']>23 and landing['impulse_ns']>960
mixed={v:json.loads(next(x[len('MIXED SOURCE SUMMARY '):] for x in logs['mixed',v] if x.startswith('MIXED SOURCE SUMMARY '))) for v in arms}
for x in mixed.values():assert x['actual_soil_manifolds']==187 and x['actual_grass_manifolds']==303 and x['legacy_count']==32 and x['wrong']==0 and x['legacy_render_batches']==0 and not x['rendered_geometry_proof']
assert mixed['positive']['earth_stamps']==mixed['positive']['matched_earth']==27 and mixed['positive']['grass_stamps']==mixed['positive']['matched_grass']==129
assert all(mixed[v]['earth_stamps']==mixed[v]['grass_stamps']==0 for v in ('default','negative'))
# Exact formal particle/solver function sections remain byte-identical.
snow=(root/'scripts/snow_contact_fx.gd').read_text()
fn_hash={'_pool':'3e1c18277d16c8f931f5e006db7fd462969b390c01f006ede098b02b62b402ab','_spawn':'0302afedba7fe739d9792eb223d2d7588746248effe89bb51d64f1727f5aab03','_process':'cb383c5aa837ca3a01ad9d9b5998b5a25e65e1a5c62d34c603414d36a23dc768','_update_pool':'56069483763b12df27d922c3ea38dda2e5ec1a4f0064f1312ead2225005acc22','observe':'6686af61e68b3939c0cd03f2502850de1a660fd4ba1070f5b0bd0e050ef68999','_physics_process':'9bd417cd71c3d3f3a63d0265cea1943ac723b337d93951475f318d372a61edc6','_resolve':'2ee5520462a2ecfaa86b48b7c5a9d87207dd93837ca9a49caba32cd810941e5a','textured_snapshot':'ca4f9c96afaab5791f470613e0de86713107b255149d39418866076155441d9e'}
for fn,h in fn_hash.items():
 token='func '+fn+'(';fragment=snow[snow.index(token):].split('\nfunc ',1)[0].split('\nstatic func ',1)[0].rstrip();assert sha(fragment)==h,fn
trail=(root/'scripts/tire_trail.gd').read_text();assert 'eco.open_grass_enabled' not in trail and 'if "--open-grass-tread" in OS.get_cmdline_user_args():return false' in trail
assert 'textured=ATLAS.enabled()' in snow and 'photographic_powder=not web' in snow
print('78 actual snow aggregates/13 stamps, mixed 27 soil+129 grass stamps, exact formal snow solver/particle functions; native visual and actual legacy geometry remain pending.')
