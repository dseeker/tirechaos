#!/usr/bin/env python3
"""Compact real default-tire witness vs actual scan motion frames 8 &20."""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from validate_swiss_last_light_authentic_suv_motion import read as read_scan, source_witness, check, norm
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('capture');p.add_argument('prior');p.add_argument('--out',default='same-pose-tire-metrics.json');a=p.parse_args()
    base=Path(a.capture);prior=Path(a.prior)
    s=read_scan(prior,24);d=json.loads((base/'last-light-default-tire-pose-review.json').read_text())
    check(not d['candidate'] and not d['actual_scan_enabled'] and not d['actual_scan_requested'] and s['candidate'] and s['actual_scan_enabled'],'default tire vs authentic source scan enabled only prior candidate')
    check(d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['physical_units'] and d['software'] and d['renderer']=='forward_plus' and d['driver']=='vulkan','actual legal native software Forward+')
    check(d['camera_ev100']==s['camera_ev100'] and d['camera_shutter_denominator']==50 and not d['camera_auto_exposure'] and d['active_camera']=='LastLightCaptureOnlyCamera','same fixed physical camera exposure')
    for k in ['survey_sha256','asset_manifest_sha256','actual_road_layout_sha','meadow_manifest_sha','dense_hero_sha','grazing_hdr_sha','start_xz_m','heading_deg','requested_legal_power_mps','tire_id','physical_tire','lighting','shared_source_forest_sites','material_shader']:
        check(d[k]==s[k],'same physical/visual source except tire skin '+k)
    w1,w2=source_witness(base),source_witness(prior)
    check(w1['tree_site_signature']==w2['tree_site_signature'] and w1['existing_physical_cylinders']==w2['existing_physical_cylinders'],'same actual source collider set')
    check([f['index'] for f in d['frames']]==[8,20] and d['frames'][1]['actual_surface_contact'],'two actual same route poses, contact20')
    rows=[]
    for r in d['frames']:
        o=s['frames'][r['index']]
        check(abs(r['simulation_s']-o['simulation_s'])<.0001 and abs(r['path_m']-o['path_m'])<.001,'same actual simulation/path')
        check(norm(r['tire'],o['tire'])<.001 and norm(r['velocity'],o['velocity'])<.001 and norm(r['angular_velocity'],o['angular_velocity'])<.001,'same genuine moving tire/body')
        check(norm(r['camera']['position'],o['camera']['position'])<.001 and norm(r['camera']['focus'],o['camera']['focus'])<.001,'exact same review camera path')
        check(r['actual_surface_contact']==o['actual_surface_contact'] and r['hits']==o['hits'] and r['score']==o['score'] and r['camera']['terrain_clear'] and r['camera']['envelope']['full'] and r['draws']>0 and r['primitives']>0,'same actual contacts/score and real draw')
        p1=base/r['name'];p2=prior/o['name']
        check(hashlib.sha256(p1.read_bytes()).hexdigest()==r['sha256'] and hashlib.sha256(p2.read_bytes()).hexdigest()==o['sha256'],'raw actual frame hashes')
        with Image.open(p1) as a1,Image.open(p2) as a2:
            check(a1.size==(1280,720) and a2.size==(1280,720),'actual raw 720p')
            bounds=r['camera']['envelope']['bounds_uv'];box=(round(bounds[0]*1280),round(bounds[1]*720),round(bounds[2]*1280),round(bounds[3]*720))
            diff=ImageChops.difference(a1.convert('RGB'),a2.convert('RGB'))
            rows.append({'frame':r['index'],'actual_path_delta_m':norm(r['tire'],o['tire']),'camera_delta_m':norm(r['camera']['position'],o['camera']['position']),'actual_contact':r['actual_surface_contact'],'tire_roi_mean_rgb_difference':ImageStat.Stat(diff.crop(box)).mean,'default_tire_roi_luma':ImageStat.Stat(a1.crop(box).convert('L')).mean[0],'authentic_scan_roi_luma':ImageStat.Stat(a2.crop(box).convert('L')).mean[0]})
    check(any(sum(r['tire_roi_mean_rgb_difference'])>3 for r in rows),'visually distinct actual tire area')
    Path(a.out).write_text(json.dumps({'actual_same_source_legal_motion_and_camera_pass':True,'actual_default_tire_pose_only_not_full_motion_clip':True,'candidate_prior_real_full_motion':True,'software_renderer_only':True,'rows':rows,'human_review_required':True},indent=2))
    print('Compact actual same-legal-motion default tire witness passed against native scan candidate.')
