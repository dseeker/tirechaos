#!/usr/bin/env python3
"""Actual unretouched physical camera shutter bracket, prior moving path match."""
import argparse,hashlib,json,math,statistics
from pathlib import Path
from PIL import Image,ImageStat
def check(ok,label):
    if not ok: raise AssertionError(label)
def norm(a,b):return math.sqrt(sum((x-y)**2 for x,y in zip(a,b)))
def q(hist,p):
    total=sum(hist); target=total*p; n=0
    for i,c in enumerate(hist):
        n+=c
        if n>=target:return i
    return 255
def luma(im):
    h=im.convert('L').histogram(); n=sum(h)
    return dict(p01=q(h,.01),p05=q(h,.05),median=q(h,.5),p90=q(h,.90),p95=q(h,.95),p99=q(h,.99),black_fraction=sum(h[:10])/n,luma_mean=ImageStat.Stat(im.convert('L')).mean[0])
def roi(im,x0,y0,x1,y1):
    w,h=im.size
    return im.crop((round(x0*w),round(y0*h),round(x1*w),round(y1*h)))
def actual_metrics(im,view):
    l,t,r,b=view['envelope']['bounds_uv']; w=r-l; h=b-t
    arr=im.convert('RGB')
    pix=arr.histogram(); count=im.width*im.height*3
    return {"full":luma(arr),"sidewall_patch":luma(roi(arr,l+.07*w,t+.35*h,l+.18*w,t+.65*h)), "tread_patch":luma(roi(arr,l+.62*w,t+.31*h,l+.84*w,t+.67*h)), "road_patch":luma(roi(arr,.22,.73,.80,.95)), "forest_patch":luma(roi(arr,.60,.25,.95,.65)),"rgb_channel_clip_fraction":sum(pix[250:256])+sum(pix[506:512])+sum(pix[762:768])}
def main():
    p=argparse.ArgumentParser();p.add_argument('capture');p.add_argument('prior');p.add_argument('--out',default='physical-exposure-metrics.json');a=p.parse_args()
    base=Path(a.capture); old=json.loads((Path(a.prior)/'last-light-moving-review.json').read_text()); d=json.loads((base/'last-light-road-exposure-bracket.json').read_text())
    check(d['software'] and d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['physical_units'],'actual native software Forward+')
    check(d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['final_state']=='RUNNING' and d['candidate'],'actual legal candidate play')
    for key in ['survey_sha256','asset_manifest_sha256','actual_road_layout_sha','meadow_manifest_sha','dense_hero_sha','grazing_hdr_sha','start_xz_m','heading_deg','requested_legal_power_mps','tire_id','mass_kg','radius_m','width_m','shared_source_forest_sites','material_shader','lighting']:
        check(d[key]==old[key],'same genuine source/lighting/physical tire '+key)
    check(abs(d['base_ev100']-13.64385619)<.001 and abs(d['camera_focal_mm']-40)<.001 and abs(d['camera_aperture']-8)<.001,'unchanged original optics/physical source')
    check(len(d['frames'])==2 and [r['index'] for r in d['frames']]==[16,20],'two actual moving route anchors')
    check(d['frames'][1]['actual_surface_contact'] and abs(d['frames'][1]['estimated_physical_surface_gap_m'])<.025,'real contact witness')
    rows=[]
    for r in d['frames']:
        v=old['frames'][r['index']]
        check(r['same_pose_unchanged'] and abs(r['simulation_s']-v['simulation_s'])<.0001,'actual pose time matched')
        for k in ['tire','velocity','angular_velocity']:
            check(norm(r[k],v[k])<.001,'actual path matched '+k)
        check(abs(r['path_m']-v['path_m'])<.001,'actual physical distance match')
        check(norm(r['camera']['position'],v['camera']['position'])<.001 and norm(r['camera']['focus'],v['camera']['focus'])<.001,'exact measured camera track')
        check(r['camera']['terrain_clear'] and r['camera']['envelope']['full'] and r['art']['in_camera_frustum_count']>0,'actual source coverage camera')
        check([int(b['shutter_denominator']) for b in r['bracket']]==[200,50,25],'exact physical shutter brackets')
        row={'pose':r['index'],'actual_surface_contact':r['actual_surface_contact'],'sim_s':r['simulation_s'],'path_m':r['path_m'],'measurements':[]}
        for b in r['bracket']:
            check(b['draws']>0 and b['primitives']>0 and b['aperture']==8 and b['iso']==100,'real renderer, fixed optics and sensitivity')
            check(abs(b['ev100']-math.log2(64*b['shutter_denominator']))<.001,'physical EV100')
            image=base/b['name']
            check(hashlib.sha256(image.read_bytes()).hexdigest()==b['sha256'],'exact raw framebuffer hash')
            with Image.open(image) as im:
                check(im.size==(1280,720),'actual 720p')
                m=actual_metrics(im,r['camera'])
                m['rgb_channel_clip_fraction']/=im.width*im.height*3
            row['measurements'].append({'shutter_denominator':b['shutter_denominator'],'ev100':b['ev100'],'name':b['name'],**m})
        check(row['measurements'][1]['full']['median']>row['measurements'][0]['full']['median'] and row['measurements'][2]['full']['median']>=row['measurements'][1]['full']['median'],'real physical brightness response')
        alt=r.get('alternate_camera_side',{})
        if r['index']==20:
            check(alt.get('same_actual_body',False),'alternate side uses same genuine contact body')
            av=alt['view']
            check(av['camera_side']==1 and r['camera']['camera_side']==-1,'actual opposite camera side, not identical optical pose')
            row['alternate_camera_side']={'captured':alt['captured'],'view':av,'measurements':[]}
            if alt['captured']:
                check(av['terrain_clear'] and av['envelope']['full'] and norm(av['position'],r['camera']['position'])>.5,'actual separate clear alternate viewpoint')
                check([int(b['shutter_denominator']) for b in alt['bracket']]==[50,25],'alternate same two physical exposure settings')
                for b in alt['bracket']:
                    path=base/b['name']
                    check(b['draws']>0 and b['primitives']>0 and hashlib.sha256(path.read_bytes()).hexdigest()==b['sha256'],'actual raw alternate framebuffer')
                    with Image.open(path) as im:
                        check(im.size==(1280,720),'actual alternate 720p')
                        m=actual_metrics(im,av);m['rgb_channel_clip_fraction']/=im.width*im.height*3
                    row['alternate_camera_side']['measurements'].append({'shutter_denominator':b['shutter_denominator'],'ev100':b['ev100'],'name':b['name'],**m})
        rows.append(row)
    eligible=[]
    for i in [1,2]:
        ms=[r['measurements'][i] for r in rows]
        if max(m['rgb_channel_clip_fraction'] for m in ms)<.01 and min(m['full']['median'] for m in ms)>24:
            eligible.append(i)
    recommendation=(rows[0]['measurements'][eligible[-1]]['shutter_denominator'] if eligible else None)
    Path(a.out).write_text(json.dumps({'actual_same_source_motion_and_camera_pass':True,'actual_source_unchanged':True,'software_renderer_only':True,'poses':rows,'metering_candidate_shutter_denominator':recommendation,'human_review_required':True},indent=2))
    print('Actual physical camera bracket matched both prior motion poses with no geometry/light/retouch changes. Metering proposal',recommendation)
if __name__=='__main__':main()
