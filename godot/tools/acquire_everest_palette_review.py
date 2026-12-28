#!/usr/bin/env python3
"""Bounded review-only CC0 source acquisition; no runtime installation."""
import argparse, hashlib, io, json, pathlib, urllib.request
from PIL import Image
SOURCES={
'marble_cliff_04': {'scale_m':[12.656517028808594,12.65639877319336], 'files': {'diff.jpg':(1026521,'9ecd75e972387f05ff6d0b4583c5f38f'),'nor_gl.png':(5712605,'0901797d1023daffedfbfe8dd3dfeb55'),'rough.jpg':(651873,'2bec03aef35d102e8324621fcf423c06'),'disp.png':(1467209,'c7dcf988847800db053776aa254b2736')}},
'marble_cliff_05': {'scale_m':[20.0020694732666,20.001800537109375], 'files': {'diff.jpg':(987798,'84d207d6f6d8a52c41da48144b951eab'),'nor_gl.png':(6468391,'ea9cc46cdd1f5a483610ec7009363125'),'rough.jpg':(550656,'105bba43b8ddc9a889e41a94ff36f6c9'),'disp.png':(1527163,'37d2dc5682cc393c854021b50f065086')}},
'snow_02': {'scale_m':[2.0,2.0], 'files': {'disp.png':(1889438,'ac190f15723eb0850917e8812b7a6808')}},
}
CAP=21*1024*1024

def main():
 p=argparse.ArgumentParser();p.add_argument('out',type=pathlib.Path);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 planned=sum(n for x in SOURCES.values() for n,_ in x['files'].values());assert planned<=CAP
 manifest={'schema':'tire-chaos-everest-palette-source-v1','license':'CC0 1.0','license_url':'https://polyhaven.com/our-api','technical_standard':'https://docs.polyhaven.com/en/technical-standards/textures','role':'Geology-informed analogs only; NOT Everest photographic mapping','source_cap':CAP,'planned_bytes':planned,'source_files':[]}; read=0
 for asset,data in SOURCES.items():
  for file,(size,md5) in data['files'].items():
   channel,ext=file.split('.');name=f'{asset}_{channel}_1k.{ext}';url=f'https://dl.polyhaven.org/file/ph-assets/Textures/{ext}/1k/{asset}/{name}';p=a.out/name
   if p.exists(): b=p.read_bytes()
   else:
    req=urllib.request.Request(url,headers={'User-Agent':'Tire Chaos open asset investigation'});
    with urllib.request.urlopen(req,timeout=45) as r:
     assert r.status==200
     b=r.read(size+1);read+=len(b);assert read<=CAP
   assert len(b)==size and hashlib.md5(b).hexdigest()==md5,name
   with Image.open(io.BytesIO(b)) as im:
    assert im.size==(1024,1024),name;mode=im.mode
   if not p.exists(): p.write_bytes(b)
   manifest['source_files'].append({'asset':asset,'source_scale_m':data['scale_m'],'channel':channel,'name':name,'url':url,'bytes':size,'provider_md5':md5,'sha256':hashlib.sha256(b).hexdigest(),'image_mode':mode,'dimensions':[1024,1024]});print(name,size,mode,flush=True)
 manifest['read_network_bytes_this_run']=read
 mp=a.out/'source-manifest.json'
 if mp.exists():
  recorded=json.loads(mp.read_text());assert {k:v for k,v in recorded.items() if k!='read_network_bytes_this_run'}=={k:v for k,v in manifest.items() if k!='read_network_bytes_this_run'},'previous source manifest differs'
 else: mp.write_text(json.dumps(manifest,indent=2)+'\n')
 print('verified',planned,'source bytes; network read',read)
if __name__=='__main__':main()
