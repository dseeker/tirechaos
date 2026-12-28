"""Validate pairing, real frame digests and physical identity, never visual quality."""
import argparse,hashlib,json,pathlib,struct
p=argparse.ArgumentParser(description=__doc__)
for name in ('on','off','restore','default','negative'):p.add_argument('--'+name,required=True,type=pathlib.Path,help='JSON sidecar from one native capture')
a=p.parse_args();rows={};files={}
for role in ('on','off','restore','default','negative'):
 sidecar=getattr(a,role);row=json.loads(sidecar.read_text());png=sidecar.with_suffix('.png');data=png.read_bytes();files[role]=data;rows[role]=row
 assert data[:8]==b'\x89PNG\r\n\x1a\n' and data[12:16]==b'IHDR'
 width,height=struct.unpack('>II',data[16:24]);assert [width,height]==row['image_size'] and width>=1280 and height>=720
 assert hashlib.sha256(data).hexdigest()==row['png_sha256']
 assert row['actual_native'] is True and row['renderer']=='forward_plus'
 assert isinstance(row['revision'],str) and len(row['revision'])==40
 assert row['trigger_actual_manifold']['actual_owner_manifolds'] and row['trigger_actual_manifold']['impulse_ns']>0
 assert row['capture_physical_state']['solver_tick']>=row['trigger_actual_manifold']['solver_tick']
 assert row['camera_fov']>0 and row['source_asset_hashes'] and row['backend']
 assert row['pose']['kind'] in ('fixed_contact_skate','fixed_contact_overview')
for field in ('revision','renderer','image_size','trigger_actual_manifold','capture_physical_state','pose','camera_transform','camera_fov','source_asset_hashes'):
 assert all(rows[k][field]==rows['on'][field] for k in ('off','restore','default','negative')),f'unmatched {field}'
assert rows['on']['visual_state']=='candidate_on'
assert rows['off']['visual_state']=='same_state_visual_isolation_off'
assert rows['restore']['visual_state']=='candidate_restored'
assert rows['default']['visual_state']==rows['negative']['visual_state']=='separate_runtime_baseline'
assert rows['on']['candidate_active'] is True and rows['off']['candidate_active'] is True and rows['restore']['candidate_active'] is True
assert rows['default']['candidate_active'] is False and rows['negative']['candidate_active'] is False
assert files['on']!=files['off'] and files['restore']!=files['off'],'no framebuffer change detected; inspect candidate visibility/occlusion rather than claim visual pass'
print('Native matched source, solver trigger, capture state, camera, PNG integrity. ON-restored frame bytes identical:',files['on']==files['restore'],'. Shader TIME/visual drift can continue while paused; human review required, no visual quality or GPU speed conclusion.')
