#!/usr/bin/env python3
"""Fail-closed matched real Forward+ evidence; difference is not a quality score."""
import argparse,json
from pathlib import Path
from PIL import Image,ImageChops
from validate_swiss_scenic_review import validate,luminance,require,POSE

def arm(directory,variant,commit):
    p=Path(directory);m=validate(p,'refined',commit);candidate=variant=='candidate'
    require(m['national_visual_requested'] is candidate and m['national_visual_actual'] is candidate,'national visual opt-in mismatch')
    live=0
    for row in m['shots']:
        s=row['national_visual_lod']
        if candidate:
            require(s['enabled'] is True and s['triangles']<=s['budget']==200000 and s['peak_cache']<=s['max_cache']==6 and s['render_meshes']<=32 and s['physics_cache_mutation'] is False,'national visual budget violation '+row['name'])
            if s['triangles']>0:live+=1
        else:require(not s,'baseline unexpectedly has national visual LOD')
    if candidate:require(live>=4,'fewer than four actual live independent visual-source views')
    return m

def compare(base,candidate,commit,output):
    a=arm(base,'baseline',commit);b=arm(candidate,'candidate',commit)
    def common(args):return sorted(x for x in args if not x.startswith('--capture-dir=') and x!='--swiss-national-visual-lod')
    require(common(a['args'])==common(b['args']),'nonmatched flags')
    require(a['lighting']==b['lighting'],'lighting changed')
    for key in ('packed_sha256','visual_triangles','source_spacing_m','exact_source_posts'):
        require(a['scenic_snapshot'][key]==b['scenic_snapshot'][key],'exterior ring changed '+key)
    out={'source_sha':commit,'renderer':'actual CPU Vulkan Forward+','baseline_lighting':a['lighting'],'candidate_lighting':b['lighting'],'rows':[]}
    for x,y in zip(a['shots'],b['shots']):
        require(all(x[k]==y[k] for k in POSE),'camera or physical pose changed '+x['name'])
        name=x['name'];pa=Path(base)/(name+'.png');pb=Path(candidate)/(name+'.png')
        diff=ImageChops.difference(Image.open(pa).convert('RGB'),Image.open(pb).convert('RGB'))
        pixels=list(diff.getdata());changed=100*sum(max(p)>4 for p in pixels)/len(pixels)
        out['rows'].append({'site':name,'baseline_luma':luminance(pa),'candidate_luma':luminance(pb),'changed_pixels_over4_pct':changed,'baseline_draws':x['draws'],'candidate_draws':y['draws'],'baseline_primitives':x['primitives'],'candidate_primitives':y['primitives'],'candidate_lod':y['national_visual_lod']})
    require(any(r['changed_pixels_over4_pct']>.1 for r in out['rows']),'no actual visible difference in any separated view')
    Path(output).write_text(json.dumps(out,indent=2)+'\n');print(json.dumps(out,indent=2));print('Verified seven matched actual source-LOD camera pairs; no GPU frame-rate or subjective AAA quality claim.')
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--dir');p.add_argument('--variant',choices=('baseline','candidate'));p.add_argument('--baseline');p.add_argument('--candidate');p.add_argument('--commit',required=True);p.add_argument('--output');a=p.parse_args()
    if a.baseline and a.candidate:compare(a.baseline,a.candidate,a.commit,a.output)
    elif a.dir and a.variant:arm(a.dir,a.variant,a.commit);print('Validated exact seven actual Forward+ source LOD views',a.variant)
    else:p.error('variant directory or two directories required')
