#!/usr/bin/env python3
"""Install exactly five actual source-changed class card sets; preserve other bytes.
Requires verified prior native card manifests and a real Forward+ capture manifest.
Never modifies image content and never renders an absent native capture itself.
"""
import argparse,hashlib,json,shutil
from pathlib import Path
from PIL import Image
IDS=('child_bike','adult_bike','wheelbarrow','motorcycle','mini_car','luxury_car','suv','forklift','skid_steer','heavy_truck','tractor','monster_truck','quarry_loader','mining_truck','ultra_mining_truck')
CHANGED=IDS[10:]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def target(root,i,d):return root/f'{i}.png' if d==0 else root/'livery'/f'{i}-{d}.png'
def load(p):return json.loads(p.read_text())
def write(p,value):p.write_text(json.dumps(value,indent=2)+'\n')
def main():
 p=argparse.ArgumentParser();p.add_argument('capture_dir');p.add_argument('--source-sha',required=True);p.add_argument('--prior-source-sha',required=True);p.add_argument('--prior-card-sha',required=True);p.add_argument('--garage',required=True);a=p.parse_args()
 assert all(len(x)==40 for x in (a.source_sha,a.prior_source_sha,a.prior_card_sha));root=Path(a.garage);cap=Path(a.capture_dir).resolve()
 prior_paths=[root/'native-stock-provenance.json',root/'livery/native-livery-provenance.json'];prior={};prior_manifests=[]
 for path in prior_paths:
  m=load(path);prior_manifests.append(m);assert m['source_sha']==a.prior_source_sha and m['captured']==m['expected'] and not m['missing']
  for item in m['images']:
   i=item['id'];d=item['design'];key=(i,d);assert i in IDS and d in range(3) and key not in prior and item['source_sha']==a.prior_source_sha
   assert sha(target(root,i,d))==item['sha256'];prior[key]=item
 assert set(prior)=={(i,d) for i in IDS for d in range(3)}
 native=load(cap/'native-capture-manifest.json');assert native['source_sha']==a.source_sha and native['actual_renderer']=='forward_plus' and native['physical_light_units'] and native['frames']==native['expected']==15 and native['errors']==0
 replacements={}
 for item in native['captures']:
  i=item['id'];d=item['design'];key=(i,d);assert i in CHANGED and d in range(3) and key not in replacements and item['actual_status']==0 and item['size']==[294,294]
  source=cap/item['capture'];assert source.resolve().parent==cap and source.name==f'{i}-{d}.png' and sha(source)==item['sha256']
  assert item['radius_m']==prior[key]['radius_m'] and item['width_m']==prior[key]['width_m']
  with Image.open(source) as im:
   assert im.size==(294,294) and im.format=='PNG' and im.convert('RGBA').getchannel('A').getextrema()[1]>0
  replacements[key]=(source,dict(item,renderer=native['actual_renderer'],physical_light_units=native['physical_light_units'],source_sha=a.source_sha))
 assert set(replacements)=={(i,d) for i in CHANGED for d in range(3)}
 retained={key:row['sha256'] for key,row in prior.items() if key[0] not in CHANGED}
 # Every prior and new capture passed before any PNG can be overwritten.
 for (i,d),(src,row) in replacements.items():shutil.copyfile(src,target(root,i,d));assert sha(target(root,i,d))==row['sha256']
 for (i,d),digest in retained.items():assert sha(target(root,i,d))==digest
 for path,m in zip(prior_paths,prior_manifests):
  designs=m['designs'];m['source_mode']='mixed_verified_actual_native';m['source_sha']=a.source_sha;m['prior_source_sha']=a.prior_source_sha;m['prior_card_commit']=a.prior_card_sha;m['changed_classes']=list(CHANGED);m['retained_count']=sum(1 for (i,d) in retained if d in designs)
  m['images']=[replacements[(r['id'],r['design'])][1] if r['id'] in CHANGED else r for r in m['images']];write(path,m)
 proof={'prior_card_commit':a.prior_card_sha,'prior_source_sha':a.prior_source_sha,'changed_source_sha':a.source_sha,'changed_classes':list(CHANGED),'retained_classes':list(IDS[:10]),'retained':[{'id':i,'design':d,'sha256':digest} for (i,d),digest in retained.items()],'rebaked':[{'id':i,'design':d,'prior_sha256':prior[(i,d)]['sha256'],'sha256':row['sha256'],'identical_bytes':row['sha256']==prior[(i,d)]['sha256']} for (i,d),(src,row) in replacements.items()]}
 write(root/'combined-card-provenance.json',proof);print(json.dumps({'retained':len(retained),'rebaked':len(replacements),'rebaked_identical':sum(r['identical_bytes'] for r in proof['rebaked'])},indent=2))
if __name__=='__main__':main()
