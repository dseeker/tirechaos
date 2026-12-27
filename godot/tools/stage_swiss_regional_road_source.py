#!/usr/bin/env python3
"""Stage exact official role mask and provider-pinned CC0 PBR assets. No runtime network."""
import argparse,hashlib,json,pathlib,shutil,urllib.request
ROOT=pathlib.Path(__file__).resolve().parent/'source_data'/'swiss_regional_road'
def main():
 p=argparse.ArgumentParser();p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 for name,sha in [('swiss_regional_road_manifest.json','5c4877ea24928fdcbc72a2ecaba826a2dd4aa4d43a98659724803060b24e0ab9'),('swiss_regional_road_roles_50cm.png','601c69c5380ed65678813d3d18d2588dc699226ef27fea053232f5fa9445ae49'),('swisstopo-road-identify-source.json','23836b92422c31fac6691d11b667f095f7eeb795fc49f012352fe4b771532767'),('swisstopo-road-feature-union.json','543fffdf304dbb8aec04a3bed2274bc1a8316163b2e1bd1f6a7c56b596f82b19')]:
  data=(ROOT/name).read_bytes();assert hashlib.sha256(data).hexdigest()==sha,name
  if name.startswith('swiss_regional_'):shutil.copy2(ROOT/name,a.out/name)
 for asset in ('asphalt_02','gravel_floor_02'):
  d=json.loads((ROOT/(asset+'-exact.json')).read_text());raw=(ROOT/(asset+'-provider-api.json')).read_bytes()
  assert hashlib.sha256(raw).hexdigest()==d['provider_api_sha256']
  provider=json.loads(raw)
  for row in d['files']:
   assert any(row['provider']==v.get('2k',{}).get('jpg') for v in provider.values() if isinstance(v,dict))
   q=urllib.request.Request(row['provider']['url'],headers={'User-Agent':'Tire Chaos source review/1.0 (public CC0 asset integration)'})
   with urllib.request.urlopen(q,timeout=60) as r:b=r.read()
   assert len(b)==row['provider']['size'] and hashlib.md5(b).hexdigest()==row['provider']['md5'] and hashlib.sha256(b).hexdigest()==row['sha256'],row['file']
   (a.out/row['file']).write_bytes(b);print('VERIFIED',row['file'],row['sha256'],flush=True)
 (a.out/'.gdignore').touch()
if __name__=='__main__':main()
