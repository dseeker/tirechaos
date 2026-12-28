#!/usr/bin/env python3
"""Strict actual isolated Godot native geometry review comparator. Not gameplay/GPU benchmark."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image

KEYS=('summit','southwest_summit','western_ridge','uncovered')
PACK_SHA='4ff10943951372044e6a702f017ceca40374bbce9975e2e1dd18ac4442717a62'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('old_dir',type=Path);p.add_argument('relative_dir',type=Path);p.add_argument('old_log',type=Path);p.add_argument('relative_log',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
 dirs=[a.old_dir,a.relative_dir];old,new=[json.loads((d/'report.json').read_text()) for d in dirs]
 for r,log,arm in [(old,a.old_log,'old'),(new,a.relative_log,'relative')]:
  text=log.read_text();assert 'Vulkan' in text and 'Forward+' in text and 'PASS actual isolated Everest relative visual review '+arm in text;assert 'SCRIPT ERROR' not in text and 'ERROR:' not in text
  assert r['arm']==arm and r['renderer']=='forward_plus' and r['display']!='headless' and not r['headless_geometry_only']
  assert r['pack_sha256']==PACK_SHA and r['source_relative_only'] and r['vertical_datum_unresolved'] and r['physical_tiles']==0 and r['scenic_tiles']==64 and r['shader']=='res://shaders/everest_geospatial.gdshader'
 assert old['view']==new['view'] and old['camera']==new['camera']
 report={'view':old['view'],'renderer':old['renderer'],'same_camera_all_views':True,'non_playable':True,'physical_tiles':[old['physical_tiles'],new['physical_tiles']],'source_relative_only':True,'datum_unresolved':True,'views':{}}
 for label in KEYS:
  x,y=old['tiles'][label],new['tiles'][label];assert x['vertex_count']==y['vertex_count']==37249 and x['triangles']==y['triangles']==73728 and x['source_qualified_posts']==y['source_qualified_posts'];assert x['changed_vertices']==0
  if label=='uncovered':assert x==y and y['changed_vertices']==0 and y['source_qualified_posts']==0
  else:assert y['changed_vertices']>0 and x['mesh_sha256']!=y['mesh_sha256']
  frames=[r['frames'][label] for r in [old,new]];paths=[d/(label+'.png') for d in dirs]
  for f,path in zip(frames,paths):assert f['width']==960 and f['height']==540 and f['sha256']==digest(path)
  u,v=[np.asarray(Image.open(path).convert('RGB')).astype('int16') for path in paths];assert u.shape==v.shape==(540,960,3);delta=abs(u-v);mae=float(delta.mean());changed=float(np.mean(np.any(delta!=0,axis=2))*100)
  if label=='uncovered':assert mae==0 and frames[0]['sha256']==frames[1]['sha256']
  else:assert mae>0
  report['views'][label]={'rgb_mae_8bit':mae,'changed_pixels_percent':changed,'frame_sha256':[f['sha256'] for f in frames],'drawn_primitives':[f['rendered_primitives'] for f in frames],'draw_calls':[f['draw_calls'] for f in frames],'mesh_sha256':[x['mesh_sha256'],y['mesh_sha256']],'modified_vertices':y['changed_vertices'],'pose':old['camera'][label]}
 report['pass']=True;report['note']='Paired geometry-only experimental review; same 5m tessellation in both arms. Not performance benchmark, not real game/free explore, not physical terrain, not visual/AAA acceptance.';a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
