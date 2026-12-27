#!/usr/bin/env python3
"""Copy only verified real Godot native renders to garage thumbnail assets.
No generative image, editing, texture reconstruction or synthetic tire art.
"""
from pathlib import Path
import argparse,hashlib,json,shutil
from PIL import Image
IDS=('child_bike','adult_bike','wheelbarrow','motorcycle','mini_car','luxury_car','suv','forklift','skid_steer','heavy_truck','tractor','monster_truck','quarry_loader','mining_truck','ultra_mining_truck')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('capture_dirs',nargs='+');p.add_argument('--source-sha',required=True);p.add_argument('--out',required=True);p.add_argument('--design',type=int,choices=[0,1,2],action='append',default=None);p.add_argument('--require-all',action='store_true');a=p.parse_args()
 assert len(a.source_sha)==40;wanted=a.design or [1,2];assert 0 not in wanted or wanted==[0], 'bake stock separately into garage, liveries into garage/livery';out=Path(a.out);out.mkdir(parents=True,exist_ok=True);rows={}
 for directory in a.capture_dirs:
  root=Path(directory).resolve();m=json.loads((root/'native-capture-manifest.json').read_text());assert m['source_sha']==a.source_sha and m['frames']==m['expected'] and not m['errors'],f'{root}: native render manifest incomplete/wrong source'
  for item in m['captures']:
   i=item['id'];d=item['design']
   if d not in wanted:continue
   assert i in IDS and d in (0,1,2) and item['actual_status']==0 and item['size']==[294,294]
   file=root/item['capture'];assert file.resolve().parent==root and file.name==f'{i}-{d}.png' and sha(file)==item['sha256']
   with Image.open(file) as im:
    assert im.size==(294,294) and im.format=='PNG'
    # Detect a fully blank/unrendered image; don't artificially boost color.
    rgba=im.convert('RGBA');alpha=rgba.getchannel('A');assert alpha.getextrema()[1]>0 and any(lo!=hi for lo,hi in rgba.convert('RGB').getextrema())
   key=(i,d)
   if key in rows and rows[key]['sha256']!=item['sha256']:raise ValueError(f'conflicting native duplicate {key}')
   rows[key]=dict(item,renderer=m['actual_renderer'],physical_light_units=m['physical_light_units'],source_sha=a.source_sha,_src=file)
 expected={(i,d) for i in IDS for d in wanted};missing=sorted(expected-rows.keys())
 if a.require_all and missing:raise SystemExit(f'Missing actual native render(s): {missing}; nothing copied')
 for (i,d),r in rows.items():
  name=f'{i}.png' if d==0 else f'{i}-{d}.png'
  shutil.copyfile(r['_src'],out/name);assert sha(out/name)==r['sha256']
 provenance={'source_sha':a.source_sha,'kind':'actual native orthographic render of exact live CareerTireArt / CareerRuntime livery material; display-only radius normalization','designs':wanted,'captured':len(rows),'expected':len(expected),'missing':missing,'images':[{k:v for k,v in r.items() if k!='_src'} for r in rows.values()]}
 (out/('native-stock-provenance.json' if wanted==[0] else 'native-livery-provenance.json')).write_text(json.dumps(provenance,indent=2));print(json.dumps({k:provenance[k] for k in ('source_sha','captured','expected','missing')},indent=2))
if __name__=='__main__':main()
