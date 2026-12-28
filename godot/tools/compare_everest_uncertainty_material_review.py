#!/usr/bin/env python3
"""Actual three-arm native review comparator. Not physical or visual acceptance."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
KEYS=('summit','southwest_summit','western_ridge','uncovered')
PACK_SHA='30f1adc11c99be922cd7f840fecd3d07b1ee06a24e7178aa3552b6843d66c766'
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('engine_output_root',type=Path);p.add_argument('view',choices=['close','medium']);p.add_argument('output',type=Path);p.add_argument('--board',type=Path);a=p.parse_args();D=a.engine_output_root;arms=['measured','quality','material'];dirs=[D/f'uncertainty-{a.view}-{k}' for k in arms];rs=[json.loads((d/'report.json').read_text()) for d in dirs]
 for r,arm in zip(rs,arms):
  log=(D/f'uncertainty-{a.view}-{arm}.log').read_text();assert 'Vulkan' in log and 'Forward+' in log and 'PASS actual isolated Everest uncertainty/material review '+arm in log;assert 'SCRIPT ERROR' not in log and 'ERROR:' not in log
  assert r['arm']==arm and r['view']==a.view and r['renderer']=='forward_plus' and r['display']!='headless' and not r['headless_geometry_only'] and r['pack_sha256']==PACK_SHA and r['source_relative_only'] and r['vertical_datum_unresolved'] and r['physical_tiles']==0 and r['scenic_tiles']==64 and r['shader']=='res://shaders/everest_geospatial.gdshader' and r['material_review_artistic_only']
  assert sorted(r['material_override_tiles'])==sorted(KEYS[:-1] if arm=='material' else [])
 assert rs[0]['camera']==rs[1]['camera']==rs[2]['camera'];report={'view':a.view,'renderer':'forward_plus','same_camera':True,'nonplayable':True,'material_geometry_identical':True,'no_observed_chroma_or_absolute_datum':True,'views':{}}
 board=Image.new('RGB',(1440,1210),(12,16,19));d=ImageDraw.Draw(board);d.text((8,5),'ACTUAL GODOT NATIVE REVIEW / measured → uncertainty fallback → artistic source-qualified material',fill='white')
 for row,k in enumerate(KEYS):
  ts=[r['tiles'][k] for r in rs];assert all(t['vertex_count']==37249 and t['triangles']==73728 for t in ts);assert ts[1]==ts[2]
  if k=='uncovered':assert ts[0]==ts[1]==ts[2]
  else:assert ts[0]['mesh_sha256']!=ts[1]['mesh_sha256'] and ts[0]['source_qualified_posts']>ts[1]['source_qualified_posts']
  fs=[r['frames'][k] for r in rs];paths=[d/(k+'.png') for d in dirs];ims=[Image.open(path).convert('RGB') for path in paths];ns=[np.asarray(z,dtype='int16') for z in ims]
  for f,path in zip(fs,paths):assert f['width']==960 and f['height']==540 and f['sha256']==digest(path)
  prev=D/f'final-{a.view}-relative'/f'{k}.png';assert prev.is_file() and digest(prev)==fs[0]['sha256'],'unchanged prior measured view must match exact previous native frame'
  quality_delta=abs(ns[0]-ns[1]);material_delta=abs(ns[1]-ns[2]);qmae=float(quality_delta.mean());mmae=float(material_delta.mean())
  if k=='uncovered':assert qmae==mmae==0 and fs[0]['sha256']==fs[1]['sha256']==fs[2]['sha256']
  else:assert mmae>0
  report['views'][k]={'pose':rs[0]['camera'][k],'source_qualified_posts':[t['source_qualified_posts'] for t in ts],'changed_vertices':[t['changed_vertices'] for t in ts],'mesh_sha256':[t['mesh_sha256'] for t in ts],'frame_sha256':[f['sha256'] for f in fs],'prior_measured_pixel_identical':True,'quality_rgb_mae_8bit':qmae,'material_rgb_mae_8bit':mmae,'quality_changed_pixels_percent':float(np.mean(np.any(quality_delta!=0,2))*100),'material_changed_pixels_percent':float(np.mean(np.any(material_delta!=0,2))*100),'mean_srgb_channel_range_8bit':[float((n.max(2)-n.min(2)).mean()) for n in ns],'drawn_primitives':[f['rendered_primitives'] for f in fs],'draw_calls':[f['draw_calls'] for f in fs]}
  for i,im in enumerate(ims):
   top=27+row*294;im.thumbnail((480,270));d.text((i*480+8,top),k+' / '+arms[i].upper(),fill='white');board.paste(im,(i*480,top+18))
 report['pass']=True;report['note']='Technical qualification only. Source diagnostic uncertainty is not proven error; quality fallback not physical; material is artistic existing PBR, not verified dated chroma. Same tessellation and no hardware benchmark.';a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));
 if a.board:board.save(a.board,quality=94)
if __name__=='__main__':main()
