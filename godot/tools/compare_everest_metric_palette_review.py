#!/usr/bin/env python3
"""Compare real native renderer witnesses; no visual acceptance auto-claim."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
KEYS=('summit','southwest_summit','western_ridge','uncovered')
P='d3edb7354c09e7e579509cb12709ba623071aeca888360af487dcb9e9823b028'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 q=argparse.ArgumentParser(description=__doc__);q.add_argument('engine',type=Path);q.add_argument('out',type=Path);a=q.parse_args();a.out.mkdir(parents=True,exist_ok=True);summary={'same_geometry':True,'same_camera':True,'native_software':True,'visual_acceptance':'human review required','views':{}}
 for view in ('close','medium'):
  arms=['quality','palette'];dirs=[a.engine/f'palette-{view}-{arm}' for arm in arms];rs=[json.loads((d/'report.json').read_text()) for d in dirs]
  for arm,r in zip(arms,rs):
   log=(a.engine/f'palette-{view}-{arm}.log').read_text();assert 'Vulkan' in log and 'Forward+' in log and 'PASS actual isolated Everest metric palette review '+arm in log;assert 'ERROR:' not in log and 'SCRIPT ERROR' not in log
   assert r['renderer']=='forward_plus' and r['display']!='headless' and not r['headless_geometry_only'] and r['palette_pack_sha256']==P and r['dated_source_valid_posts']==509856 and r['palette_is_geology_informed_analog_not_mapped'] and r['physical_tiles']==0 and r['scenic_tiles']==64 and r['vertical_datum_unresolved'] and r['dated_source_luma_not_used']
   assert sorted(r['material_override_tiles'])==sorted(KEYS[:-1] if arm=='palette' else [])
  assert rs[0]['camera']==rs[1]['camera'] and rs[0]['tiles']==rs[1]['tiles'];summary['views'][view]={};board=Image.new('RGB',(1400,4*412+82),(16,19,23));d=ImageDraw.Draw(board);d.text((20,14),'ACTUAL GODOT FORWARD+ / EVEREST - nonplayable source-analog material comparison',fill='white');d.text((20,36),'Same measured relative geometry, same lighting/lens; no absolute datum, physics or mapped rock facies.',fill='white');d.text((20,58),'LEFT: original material / RIGHT: metric scan palette + qualified snow shelves / daylight unchanged',fill='white')
  for i,key in enumerate(KEYS):
   files=[di/(key+'.png') for di in dirs];fs=[r['frames'][key] for r in rs];assert all(f['width']==960 and f['height']==540 and f['sha256']==sha(path) for f,path in zip(fs,files));assert sha(a.engine/f'uncertainty-{view}-quality/{key}.png')==fs[0]['sha256'],'prior exact quality baseline differs'
   im=[Image.open(path).convert('RGB') for path in files];n=[np.asarray(x).astype('int16') for x in im];delta=abs(n[0]-n[1]);mae=float(delta.mean());assert (mae==0 and fs[0]['sha256']==fs[1]['sha256']) if key=='uncovered' else mae>0
   luma=[np.dot(x,[.2126,.7152,.0722]) for x in n];summary['views'][view][key]={'prior_quality_exact':True,'mean_rgb_diff_8bit':mae,'changed_pixels_percent':float(np.mean(np.any(delta!=0,2))*100),'luma_std':[float(x.std()) for x in luma],'frame_sha256':[f['sha256'] for f in fs],'draw_calls':[f['draw_calls'] for f in fs],'primitives':[f['rendered_primitives'] for f in fs]}
   y=82+i*412;d.text((16,y),key.upper().replace('_',' ')+(' / NO SOURCE - EXACT FALLBACK' if key=='uncovered' else ''),fill='white');board.paste(im[0].resize((688,387),Image.Resampling.LANCZOS),(8,y+18));board.paste(im[1].resize((688,387),Image.Resampling.LANCZOS),(704,y+18))
  board.save(a.out/f'metric-palette-{view}-board.jpg',quality=94)
 (a.out/'metric-palette-comparison.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary,indent=2))
if __name__=='__main__':main()
