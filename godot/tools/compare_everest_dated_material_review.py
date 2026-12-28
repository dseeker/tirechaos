#!/usr/bin/env python3
"""Strict actual dated material review comparator; not visual/physics acceptance."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
DATE_MANIFEST='12c7b5055a429128794fa1d6202201852d4e0386f24b79259e8c217597b92d6b'
KEYS=('summit','southwest_summit','western_ridge','uncovered')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('engine_output_root',type=Path);p.add_argument('output',type=Path);a=p.parse_args();D=a.engine_output_root;arms=['quality','dated'];dirs=[D/f'dated-close-{k}' for k in arms];rs=[json.loads((d/'report.json').read_text()) for d in dirs]
 for r,arm in zip(rs,arms):
  log=(D/f'dated-close-{arm}.log').read_text();assert 'Vulkan' in log and 'Forward+' in log and 'PASS actual isolated Everest dated chromaticity review '+arm in log;assert 'SCRIPT ERROR' not in log and 'ERROR:' not in log
  assert r['renderer']=='forward_plus' and r['display']!='headless' and not r['headless_geometry_only'] and r['dated_reference_manifest_sha256']==DATE_MANIFEST and r['dated_source_date']=='2024-04-01' and r['dated_source_valid_posts']==509856 and r['dated_source_luma_not_used'] and r['dated_class_soft_slope_prior_only'] and r['physical_tiles']==0 and r['scenic_tiles']==64 and r['vertical_datum_unresolved']
  assert sorted(r['material_override_tiles'])==sorted(KEYS[:-1] if arm=='dated' else [])
 assert rs[0]['camera']==rs[1]['camera'] and rs[0]['tiles']==rs[1]['tiles'];report={'actual_renderer':'forward_plus','same_camera':True,'all_geometry_equal':True,'date':'2024-04-01','source_valid_posts':509856,'no_source_luma':True,'views':{}}
 for k in KEYS:
  fs=[r['frames'][k] for r in rs];paths=[d/(k+'.png') for d in dirs];assert all(f['width']==960 and f['height']==540 and f['sha256']==sha(path) for f,path in zip(fs,paths));assert sha(D/f'uncertainty-close-quality/{k}.png')==fs[0]['sha256'],'prior exact quality render differs'
  n=[np.asarray(Image.open(path).convert('RGB')).astype('int16') for path in paths];delta=abs(n[0]-n[1]);mae=float(delta.mean());assert (mae==0 and fs[0]['sha256']==fs[1]['sha256']) if k=='uncovered' else mae>0
  report['views'][k]={'prior_quality_exact':True,'mean_rgb_diff_8bit':mae,'changed_pixels_percent':float(np.mean(np.any(delta!=0,2))*100),'mean_channel_range_8bit':[float((x.max(2)-x.min(2)).mean()) for x in n],'frame_sha256':[f['sha256'] for f in fs],'draw_calls':[f['draw_calls'] for f in fs],'primitives':[f['rendered_primitives'] for f in fs]}
 report['pass']=True;a.output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
if __name__=='__main__':main()
