#!/usr/bin/env python3
"""Verify only actual native raw images and matched material/geometry states."""
import argparse, hashlib, json, re
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

def decode(path):
    with Image.open(path) as im:
        assert im.format == 'PNG', path
        im.verify()
    with Image.open(path) as im:
        im.load()
        assert im.size == (960, 540), path
        return im.convert('RGB')

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def canonical(rows):
    rows=json.loads(json.dumps(rows))
    for row in rows:
        row.pop('shader')
        row['material_state'].pop('source_sha256')
    return rows

def main():
    p=argparse.ArgumentParser();p.add_argument('--root',type=Path,required=True);p.add_argument('--source-sha',required=True);p.add_argument('--gpu-report',type=Path,required=True);p.add_argument('--baseline-shader-sha',required=True);p.add_argument('--surface-shader-sha',required=True);a=p.parse_args()
    assert re.fullmatch(r'[a-f0-9]{40}',a.source_sha)
    report=a.gpu_report.read_text();assert re.search(r'llvmpipe|lavapipe',report,re.I) and 'PHYSICAL_DEVICE_TYPE_CPU' in report
    subjects=('child_bike','luxury_car','ultra_mining_truck')
    names={f'{s}-{v}-{mode}{suffix}.png' for s in subjects for v in ('stock','custom-fitting-01') for mode in ('true-scale','detail') for suffix in ('','-background-diagnostic')}
    baseline=None
    for folder,arm,path,shader_sha in (('A','baseline','career_tire_preview.gdshader',a.baseline_shader_sha),('B','surface','career_tire_studio_surface_review.gdshader',a.surface_shader_sha)):
        leaf=a.root/folder;m=json.loads((leaf/'studio-surface-native-manifest.json').read_text());raw=(leaf/'raw.log').read_text(errors='replace')
        assert not re.search(r'(?im)^\s*(SCRIPT ERROR|SHADER ERROR|ERROR:|FATAL|FAIL\s)',raw)
        assert re.search(r'STUDIO SURFACE NATIVE QA \d+ assertions, 0 failures; capture count 24',raw)
        assert m['source_sha']==a.source_sha and m['arm']==arm and m['actual_display']!='headless' and m['actual_renderer']=='forward_plus' and m['native_readback_only'] and m['physical_light_units']
        assert len(m['geometry'])==12
        assert {(r['id'],r['design'],r['fitting_level'],r['detail']) for r in m['geometry']}=={(s,v,v,d) for s in subjects for v in (0,1) for d in (False,True)}
        for row in m['geometry']:
            assert row['shader']=='res://shaders/'+path and row['material_state']['source_sha256']==shader_sha
            assert row['fov']==46 and row['mesh_scale']==[1,1,1] and row['viewport']==[960,540]
            assert abs(row['support_floor_contact_y'])<1e-5
            assert all(abs(x-y)<1e-5 for x,y in zip(row['camera_eye'],[0,1.65,7.25])) != row['detail']
            if row['fitting_level']:assert row['fitting_instance_count']>0 and row['preview_pose_signatures']
        if baseline:
            assert canonical(m['geometry'])==canonical(baseline['geometry']), 'unmatched material values, pose, geometry or camera'
            assert m['settings']==baseline['settings'] and m['hdr_source_sha256']==baseline['hdr_source_sha256']
        else:baseline=m
        assert len(m['captures'])==24 and {c['file'] for c in m['captures']}==names
        decoded={}
        for c in m['captures']:
            file=leaf/c['file'];assert c['status']==0 and c['size']==[960,540] and sha(file)==c['sha256'];decoded[c['file']]=decode(file)
        for name,im in decoded.items():
            if '-background-diagnostic' in name:continue
            bg=decoded[name.replace('.png','-background-diagnostic.png')]
            assert ImageChops.difference(im,bg).getbbox() and max(ImageStat.Stat(im).stddev)>.1
    (a.root/'exact-native-surface-validation.json').write_text(json.dumps({'source_sha':a.source_sha,'actual_software_native_vulkan':True,'actual_user_gpu':False,'raw_images':48,'geometry_and_camera_matched':True,'visual_acceptance_requires_review':True},indent=2)+'\n')
    print('48 actual native Studio frames fully decoded; only shader source differs across arms')
if __name__=='__main__':main()
