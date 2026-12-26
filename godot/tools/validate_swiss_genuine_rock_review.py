#!/usr/bin/env python3
"""Read exact actual native Forward+ A/B evidence; not artistic quality score."""
import argparse,hashlib,json,math,re,struct
from pathlib import Path
from statistics import median
from PIL import Image,ImageChops
from validate_swiss_scenic_review import finite,require,luminance,ERROR
SITES=('01-southwest-close-rock','02-summit-close-rock','03-north-close-rock','04-west-close-rock','05-southwest-medium-rock')
POSE=('source_xz_m','terrain_altitude_m','ground_world','eye_world','target_world','physical_surface_kind','physical_normal_y','camera_distance_to_target_m','physical_vertical_fov_deg','physical_focal_mm','manual_ev100')
def validate(directory,variant,commit):
 p=Path(directory);candidate=variant=='candidate';m=json.loads((p/'swiss-rock-views.json').read_text())
 require(m['source_sha']==commit and m['renderer']=='forward_plus' and m['driver']=='vulkan' and re.search('llvmpipe|lavapipe',m['device'],re.I),'actual renderer/source mismatch')
 require(all(m[k] is True for k in ('physical_units','software_review','photo_macro','taa','surface_detail','candidate','scenic_actual','full_survey')),'same physical source profile mismatch')
 require(m['rock_requested'] is candidate and m['rock_actual'] is candidate,'actual rock material opt-in mismatch')
 source='rock045' if candidate else 'rock038'
 require(m['rock_color_path']==f'res://assets/elevation/dolomite_survey_wall/{source}_color_height.png' and m['rock_surface_path']==f'res://assets/elevation/dolomite_survey_wall/{source}_surface.png','actual material source binding mismatch')
 require(m['lighting']['camera_shutter']==320 and m['warmup_frames']==4 and m['first_warmup_frames']==14 and m['msaa']==1,'physical exposure or AA mismatch')
 require(m['shader']=='res://shaders/swiss_geospatial_detail.gdshader','actual shader mismatch')
 log=(p/'render.log').read_text();require(not ERROR.search(log) and not ERROR.search((p/'import.log').read_text()),'compile error')
 vk=(p/'vulkaninfo.txt').read_text();require('PHYSICAL_DEVICE_TYPE_CPU' in vk and re.search('llvmpipe|lavapipe',vk,re.I),'actual CPU Vulkan evidence missing')
 rows=m['shots'];require(tuple(r['name'] for r in rows)==SITES,'wrong actual separated rock sites')
 for i,r in enumerate(rows):
  path=p/(r['name']+'.png');data=path.read_bytes();require(data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',data[16:24])==(720,405) and (r['width'],r['height'])==(720,405),'frame size')
  require(hashlib.sha256(data).hexdigest()==r['sha256'] and r['primitives']>0 and r['draws']>0,'frame integrity/draw evidence')
  require(r['physical_surface_kind']=='ROCK' and r['physical_normal_y']<.76 and all(finite(r[k]) for k in POSE if k!='physical_surface_kind'),'not actual exposed national source rock')
  require(r['camera_distance_to_target_m']<25 if i<4 else r['camera_distance_to_target_m']>35,'not expected close/medium source pose')
  frames=14 if i==0 else 4;require(r['frames']==frames and len(re.findall(r'SWISS FORWARD REVIEW FRAME '+r['name']+r' \d+ draws=[1-9]\d* primitives=[1-9]\d*',log))==frames,'actual warmup evidence missing')
 return m

def compare(base,candidate,commit,output):
 a=validate(base,'baseline',commit);b=validate(candidate,'candidate',commit)
 def common(args):return sorted(x for x in args if not x.startswith('--capture-dir=') and x!='--swiss-genuine-rock')
 require(common(a['args'])==common(b['args']) and a['lighting']==b['lighting'],'unmatched source lighting/flags')
 require(a['scenic_snapshot']['packed_sha256']==b['scenic_snapshot']['packed_sha256'],'exterior source changed')
 rows=[]
 for x,y in zip(a['shots'],b['shots']):
  require(all(x[k]==y[k] for k in POSE),'physical pose changed '+x['name'])
  require(x['primitives']==y['primitives'] and x['draws']==y['draws'],'actual rendered geometry/draw-count mismatch')
  name=x['name'];pa=Path(base)/(name+'.png');pb=Path(candidate)/(name+'.png');diff=ImageChops.difference(Image.open(pa).convert('RGB'),Image.open(pb).convert('RGB'));pixels=list(diff.getdata());changed=100*sum(max(px)>4 for px in pixels)/len(pixels)
  rows.append({'site':name,'rock_normal_y':x['physical_normal_y'],'camera_distance_m':x['camera_distance_to_target_m'],'baseline':luminance(pa),'candidate':luminance(pb),'pixels_changed_over4_pct':changed,'primitives':x['primitives'],'draws':x['draws']})
 require(sum(row['pixels_changed_over4_pct']>.1 for row in rows)>=3,'no meaningful visible material difference across separate rock sites')
 report={'source_sha':commit,'renderer':'actual CPU Vulkan Forward+','baseline_source':'Rock038 (provider method metadata conflict; not claimed scan)','candidate_source':'Rock045 confirmed surface photogrammetry CC0; documented span 2.4m','geometry_changed':False,'lighting':a['lighting'],'rows':rows}
 Path(output).write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));print('Five matched actual rock-face A/B views, exact physically unchanged render geometry; not GPU performance or subjective AAA quality proof.')
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--dir');p.add_argument('--variant',choices=('baseline','candidate'));p.add_argument('--baseline');p.add_argument('--candidate');p.add_argument('--commit',required=True);p.add_argument('--output');a=p.parse_args()
 if a.baseline and a.candidate:compare(a.baseline,a.candidate,a.commit,a.output)
 elif a.dir and a.variant:validate(a.dir,a.variant,a.commit);print('Validated five actual Forward+ exposed rock views',a.variant)
 else:p.error('variant directory or two directories required')
