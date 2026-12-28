"""Verify actual legal source corridor selection, full raw solver scan and red gate."""
import argparse,gzip,hashlib,json,math,pathlib,zlib
import numpy as np
p=argparse.ArgumentParser();p.add_argument('logs',type=pathlib.Path);a=p.parse_args()
root=pathlib.Path(__file__).resolve().parents[1]
sha=lambda b:hashlib.sha256(b).hexdigest()
source=root/'assets/elevation/irish_mapped';m=json.loads((source/'manifest.json').read_text())
def blob(name):
 data=(source/name).read_bytes();assert sha(data)==m['files'][name]['sha256'];raw=zlib.decompress(data);assert sha(raw)==m['files'][name]['raw_sha256'];return raw
c=np.frombuffer(blob('classes.bin'),dtype=np.uint8).reshape((1500,1500));h=np.frombuffer(blob('height.bin'),dtype='<f4').reshape((100,100))
def height(x,z):
 qx=np.clip((x+2702-15)/30,0,99);qz=np.clip((z+330-15)/30,0,99);ix=np.asarray(qx).astype(int);iz=np.asarray(qz).astype(int);ax=np.minimum(ix+1,99);az=np.minimum(iz+1,99);fx=qx-ix;fz=qz-iz
 return ((1-fx)*h[iz,ix]+fx*h[iz,ax])*(1-fz)+((1-fx)*h[az,ix]+fx*h[az,ax])*fz
R,C=np.where(np.isin(c,[20,21]));X=-2702+2*C+1;Z=-330+2*R+1
valid=(X>-2600)&(X<190)&(Z>-230)&(Z<2560)
gx=(height(X+2,Z)-height(X-2,Z))/4;gz=(height(X,Z+2)-height(X,Z-2))/4
max_grade=float(np.hypot(gx,gz)[valid].max());assert .20<max_grade<.21
print('Actual eligible mapped source DSM max grade (approx.):',max_grade,'degrees',math.degrees(math.atan(max_grade)))
manifest=json.loads((a.logs/'manifest.json').read_text())
def read(name):
 meta=manifest[name];pieces=[]
 for item in meta['parts']:
  data=(a.logs/item['path']).read_bytes();assert len(data)==item['bytes'] and sha(data)==item['sha256'];pieces.append(data)
 blob=b''.join(pieces);assert sha(blob)==meta['gzip_sha256'];raw=gzip.decompress(blob);assert len(raw)==meta['raw_bytes'] and sha(raw)==meta['raw_sha256'];return raw.decode().splitlines()
all_rows=0;all_stamps=0;all_soil=0;max_slip=0.;best_joint=0.;max_stamp_j=0.
for i in range(6):
 lines=read(f'route{i}-positive.log');route=json.loads(next(x[len('LEGAL ROUTE '):] for x in lines if x.startswith('LEGAL ROUTE ')));summary=json.loads(next(x[len('ROUTE SUMMARY '):] for x in lines if x.startswith('ROUTE SUMMARY ')))
 x,z=route['site'];d=math.radians(route['heading_deg']);seq=[]
 for dist in [0,2,4,6,8,12,16,20,24]:
  qx=x+math.cos(d)*dist;qz=z+math.sin(d)*dist;seq.append(int(c[math.floor((qz+330)/2),math.floor((qx+2702)/2)]))
 assert seq==route['source_classes'] and all(k in [20,21] for k in seq)
 assert route['read_only'] and summary['read_only'] and summary['qualified'] is False and summary['wrong_stamps']==0
 assert 'LEGAL EARTH SCAN QA 11 checks, 0 failures' in lines
 rows=[x for x in lines if x.startswith('PHYSICAL ')];stamps=[json.loads(x[len('EARTH STAMP WITNESS '):]) for x in lines if x.startswith('EARTH STAMP WITNESS ')]
 assert len(rows)==360 and len(stamps)==summary['matched_stamps']==summary['stamps']
 assert all(x['matched'] and x['actual_source_manifolds'] and not (x['slip_mps']>=5 and x['impulse_ns']>=100) for x in stamps)
 all_rows+=len(rows);all_stamps+=len(stamps);all_soil+=summary['actual_soil_manifolds'];max_slip=max(max_slip,summary['actual_any_slip_mps']);best_joint=max(best_joint,summary['best_stamped_slip_at_impulse_100ns']);max_stamp_j=max(max_stamp_j,summary['max_stamped_impulse_ns'])
 grade=float(math.hypot((height(x+2,z)-height(x-2,z))/4,(height(x,z+2)-height(x,z-2))/4))
 print(i,route['id'],'source',seq,'DSM grade',round(grade,4),'stamps',len(stamps),'max stamp slip',summary['max_stamped_slip_mps'])
assert all_rows==2160 and all_stamps==615 and all_soil==3323 and max_slip<.59 and best_joint<.264
controls={v:[x for x in read('route5-'+v+'.log') if x.startswith('PHYSICAL ')] for v in ['positive','default','negative']}
assert controls['positive']==controls['default']==controls['negative'] and len(controls['positive'])==360
h=sha(('\n'.join(controls['positive'])+'\n').encode());assert h=='4d2f1464233a2c77b0b75d7cb61149e2bb273a2dd14348f782b6a4b276f9b0ac'
for v in ['default','negative']:
 lines=read('route5-'+v+'.log');summary=json.loads(next(x[len('ROUTE SUMMARY '):] for x in lines if x.startswith('ROUTE SUMMARY ')));assert 'LEGAL EARTH SCAN QA 10 checks, 0 failures' in lines and summary['stamps']==0 and summary['legacy_count']==63 and summary['actual_soil_manifolds']==717
print('2160 actual scan rows, 615 exact stamps, 3323 actual soil manifolds; maximum slip',max_slip,'best slip with >=100Ns',best_joint,'max stamped impulse',max_stamp_j)
print('Closest actual route 360 exact stock/positive/negative physical rows SHA256',h,'; HIGH-SLIP OPTICAL GATE RED, no qualifying real witness.')
