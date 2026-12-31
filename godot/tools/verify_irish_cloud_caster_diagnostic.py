#!/usr/bin/env python3
"""Independent real CPU-Vulkan shader-only high-altitude caster proof."""
import json,sys,pathlib,math
from PIL import Image,ImageChops,ImageStat
p=pathlib.Path(sys.argv[1]);r=json.loads((p/'cloud-caster.json').read_text());errors=[];results={}
def check(ok,label):
 if not ok:errors.append(label)
 print(('PASS ' if ok else 'FAIL ')+label)
check(r['diagnostic_only'] and r['renderer']=='forward_plus' and 'llvmpipe' in r['device'].lower(),'actual CPU Vulkan isolated diagnostic')
check(r['cloud_base_m']==1400 and r['source_cover']==.35 and r['source_dark_trans']<.43 and r['source_light_trans']>.57 and r['pair_separation_m']<100,'actual projected source field crosses optical threshold')
def load(name):
 im=Image.open(p/(name+'.png')).convert('RGB');check(im.size==(1280,720),name+' original native frame');return im
def lum(im,xy):
 x,y=(round(q) for q in xy);assert 5<x<1275 and 5<y<715,xy
 return ImageStat.Stat(im.crop((x-2,y-2,x+3,y+3)).convert('L')).mean[0]
for mode,prefix in [('near',''),('shift','shift_')]:
 a,b=(load(mode+'-off'),load(mode+'-on'));m={}
 for material in ('box','ground'):
  kd=prefix+'dark_'+('ground_screen' if material=='ground' else 'screen')
  kl=prefix+'light_'+('ground_screen' if material=='ground' else 'screen')
  dark=lum(a,r[kd])-lum(b,r[kd]);light=abs(lum(a,r[kl])-lum(b,r[kl]))
  m[material]={'shadow_luma_drop':dark,'clear_luma_diff':light}
  check(dark>=10 and light<=5,mode+' actual source dark/clear '+material+' shading')
 results[mode]=m
for mode in ('far-stock','far-long'):
 a,b=(load(mode+'-off'),load(mode+'-on'));mad=sum(ImageStat.Stat(ImageChops.difference(a,b)).mean)/3.
 results[mode]={'mean_abs_rgb':mad}
check(results['far-stock']['mean_abs_rgb']<=.5,'actual stock145m receiver distance, far ground cloud shade absent as expected')
check(results['far-long']['mean_abs_rgb']>=2.,'actual diagnostic extended receiver distance can show distant shadow (not production recommendation)')
report={'diagnostic_only':True,'strict_pass':not errors,'errors':errors,'renderer':r['renderer'],'device':r['device'],'cloud_source':r,'actual_raster':results,'game_integration_or_quality_qualified':False}
(p/'independent-review.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2));sys.exit(1 if errors else 0)
