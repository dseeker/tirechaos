#!/usr/bin/env python3
"""Pack original CC0 ambientCG gray layered/jagged wall photogrammetry.
Source Color RGB + actual Displacement in A; NormalGL x/y + Roughness + AO.
No shape generation, no inferred actual measured geology or height.
"""
import argparse,hashlib,json,zipfile
from pathlib import Path
from PIL import Image
import numpy as np
IDS=['Rock038','Rock045']
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('out',type=Path);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True);data=[]
 for id in IDS:
  meta=json.loads((a.source/(id+'.json')).read_text())['foundAssets'][0];src=a.source/(id+'.zip');rec=next(x for x in meta['downloadFolders']['default']['downloadFiletypeCategories']['zip']['downloads'] if x['attribute']=='1K-JPG');assert src.stat().st_size==rec['size'];z=zipfile.ZipFile(src);assert z.testzip() is None
  maps={}
  for role in ['Color','Displacement','NormalGL','Roughness','AmbientOcclusion']:
   name=id+'_1K-JPG_'+role+'.jpg';raw=z.read(name);from io import BytesIO
   im=Image.open(BytesIO(raw));im.load();assert im.size==(1024,1024);maps[role]=(np.asarray(im.convert('RGB' if role in ['Color','NormalGL'] else 'L')),hashlib.sha256(raw).hexdigest(),len(raw))
  color=np.dstack([maps['Color'][0],maps['Displacement'][0]]);norm=np.dstack([maps['NormalGL'][0][:,:,:2],maps['Roughness'][0],maps['AmbientOcclusion'][0]])
  paths=[a.out/(id.lower()+'_color_height.png'),a.out/(id.lower()+'_surface.png')];Image.fromarray(color,'RGBA').save(paths[0]);Image.fromarray(norm,'RGBA').save(paths[1]);assert np.array_equal(np.asarray(Image.open(paths[0])),color) and np.array_equal(np.asarray(Image.open(paths[1])),norm)
  data.append({'id':id,'source_url':'https://ambientcg.com/view?id='+id,'source_api':'https://ambientcg.com/api/v2/full_json?id='+id+'&include=downloadData','source_download':rec['downloadLink'],'archive_bytes':src.stat().st_size,'archive_sha256':sha(src),'source_method':meta['creationMethodName'],'source_dimensions_cm':[meta['dimensionX'],meta['dimensionY']],'source_maps':{k:{'sha256':v[1],'bytes':v[2]} for k,v in maps.items()},'derived_files':{p.name:sha(p) for p in paths},'notes':'Gray layered (Rock038), dark jagged (Rock045); physically accurate source photogrammetric material analogues, not geographic Schlern rock faces. Rock038 source dimensions unspecified; macro material scale is artistic, all source heights unchanged.'})
 (a.out/'wall_scans.json').write_text(json.dumps({'license':'CC0 1.0','license_url':'https://creativecommons.org/publicdomain/zero/1.0/','source_provider':'ambientCG by Lennart Demes, verified official asset metadata and exact archive byte sizes','packing':'RGBA color source sRGB preserved plus actual displacement grayscale alpha; RG actual GL normal x,y, B roughness, A ambient occlusion, all second map channels linear. Original JPEG decoded bytes packed losslessly. No actual terrain displacement or physical reconstruction.','layer_order':IDS,'materials':data},indent=2)+'\n')
if __name__=='__main__':main()
