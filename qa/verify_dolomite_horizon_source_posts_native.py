#!/usr/bin/env python3
"""Independent actual native-source geometry and real parked view/route comparator.
No image editing or visual acceptance. Exact engine pose and same-host physical evidence.
"""
import argparse,hashlib,io,json,pathlib
import numpy as np
from PIL import Image
P=argparse.ArgumentParser()
P.add_argument('raw',type=pathlib.Path);a=P.parse_args();d=a.raw
arms=('stock','positive','negative')
names=('01-actual-ready','02-summit-southeast-135','03-source-maximum-post-inspection')
changed_names={prefix+str(i) for prefix in ('GeographicHorizonSurveySeam_','GeographicHorizonLOD_0_','GeographicHorizonLODSeam_0_') for i in range(4)}
def read(path):return json.loads(path.read_text())
def sha(b):return hashlib.sha256(b).hexdigest()
def decode(path,want):
    b=path.read_bytes();assert sha(b)==want,path
    with Image.open(io.BytesIO(b)) as im:
        assert im.size==(960,540) and im.mode in ('RGB','RGBA'),path
        im.load();return b,np.array(im.convert('RGB'),np.int16)
def source_stable(q):
    # Source decode instrumentation wall time only, not a physical field.
    return {k:v for k,v in q.items() if k!='decode_verify_ms'}
def common(r):
    return {'physical_shapes':r['actual_initial_playable_shapes'],'targets':r['actual_initial_targets'],'profile_source':source_stable(r['actual_profile_source']),'terrain_profile':source_stable(r['actual_initial_terrain_profile']),'tire':r['actual_initial_tire'],'saved_before':r['saved_before']}
def verify_mesh(r,stock,arm):
    q,b=r['actual_horizon_meshes'],stock['actual_horizon_meshes'];rows=q['rows'];old=b['rows']
    assert len(rows)==len(old)==32 and rows.keys()==old.keys()
    assert q['actual_render_meshes_only'] and q['actual_source_post_xz']==[4100,5500] and abs(q['actual_registered_source_world_y']-1670)<.002
    assert q['triangles']==(854200 if arm=='positive' else 502280)
    assert r['actual_horizon_metrics']['mesh_count']==32 and r['actual_horizon_metrics']['triangles']==q['triangles']
    assert ('actual_render_only_near_source_post_spacing_m' in r['actual_horizon_metrics'])==(arm=='positive')
    if arm=='positive':
        assert r['actual_horizon_metrics']['actual_render_only_near_source_post_spacing_m']==20
        assert abs(q['actual_source_post_vertex'][0]-1670)<.002
    else:assert q['actual_source_post_vertex'] is None
    diff={k for k in rows if rows[k]!=old[k]}
    assert diff==(changed_names if arm=='positive' else set()),(arm,diff)
    for k,row in rows.items():
        assert row['area_xz']==old[k]['area_xz'] and row['min_triangle_area_xz']>0
        assert all(row[f]==old[k][f] for f in ('transform','material_shader','cast_shadow'))
        if arm=='positive' and k in changed_names:
            assert row['arrays_sha256']!=old[k]['arrays_sha256'] and row['triangle_count']>old[k]['triangle_count']
    return sorted(diff)
reports={};initial={};frames={};proof={}
for mode in ('inspection','route'):
    group=d/mode;reports[mode]={};initial[mode]={}
    for arm in arms:
        p=group/arm;r=read(p/'report.json');i=read(p/'initial.json')
        assert r['arm']==i['arm']==arm and r['actual_native_context'] is True and r['route_only']==i['route_only']==(mode=='route')
        assert i['actual_renderer']=='forward_plus' and i['actual_render_driver']=='vulkan'
        device=read(p/'actual-selected-device-proof.json')
        assert device['actual_name']==device['actual_report_name']==device['selected_cpu_name']==i['actual_adapter']
        assert device['actual_index']==device['requested_index']==i['requested_cpu_index']
        assert r['saved_after']==i['saved_before']
        reports[mode][arm]=r;initial[mode][arm]=i
        base=initial[mode]['stock'];assert common(i)==common(base),(mode,arm,'actual playable source/shape/target/initial position drift')
        proof[(mode,arm)]=verify_mesh(i,base,arm)
        if mode=='route':
            assert r['natural_terminal_claim'] is False
            assert len(r['actual_body_rows'])==120 and r['actual_body_rows'][-1]['state']=='RUNNING' and r['actual_body_rows'][-1]['distance']>0
            prior=reports[mode]['stock'];assert r['launch_input']==prior['launch_input'] and r['actual_body_rows']==prior['actual_body_rows'] and r['actual_body_rows_sha256']==prior['actual_body_rows_sha256'] and r['actual_final_shapes']==prior['actual_final_shapes']
        else:
            assert r['no_launch_or_score'] and not r['art_acceptance']
            assert r['actual_final_shapes']==i['actual_initial_playable_shapes'] and r['actual_parked_tire']==i['actual_initial_tire']
            assert tuple(q['name'] for q in r['actual_frames'])==names
            b=reports[mode]['stock']
            for row,old in zip(r['actual_frames'],b['actual_frames']):
                name=row['name'];assert read(p/(name+'.json'))==row
                assert {k:v for k,v in row.items() if k!='sha256'}=={k:v for k,v in old.items() if k!='sha256'},(arm,name,'pose/source/ROI drift')
                assert row['logical']==[1600,900] and row['framebuffer']==[960,540] and row['draw_frames']==32
                image=decode(p/(name+'.png'),row['sha256']);frames[(arm,name)]=image
                if arm=='negative':assert image[0]==frames[('stock',name)][0],name
# Same source geometry and mesh identity in both independent real native context modes.
for arm in arms:
    assert initial['inspection'][arm]['actual_horizon_meshes']==initial['route'][arm]['actual_horizon_meshes']
metrics=[]
for row in reports['inspection']['positive']['actual_frames']:
    n=row['name'];diff=np.abs(frames['positive',n][1]-frames['stock',n][1])
    roi=row['projected_source_pixel'];rr=None
    if roi is not None:
        x,y=roi
        q=diff[max(y-20,0):min(y+21,540),max(x-20,0):min(x+21,960)]
        rr={'bounds':[max(x-20,0),max(y-20,0),min(x+21,960),min(y+21,540)],'mean_abs_rgb8':float(q.mean()),'pixels_max_channel_ge8':int((q.max(2)>=8).sum()),'not_segmentation':True}
    metrics.append({'name':n,'pixel_count_changed':int((diff.max(2)>0).sum()),'pixel_count_max_channel_ge8':int((diff.max(2)>=8).sum()),'mean_abs_rgb8':float(diff.mean()),'source_projection_roi':rr,'actual_source_analytic_los':row['source_line_of_sight']})
out={'actual_native_frames':len(frames),'actual_legal_native_context_route_rows_each':120,'actual_source_mesh_changed_names':proof[('inspection','positive')],'actual_stock_negative_png_bytes_identical':True,'actual_source_mesh_stock_triangles':502280,'actual_source_mesh_positive_triangles':854200,'actual_route_rows_sha256':reports['route']['stock']['actual_body_rows_sha256'],'actual_view_numeric_deltas':metrics,'source_los_not_raster_visibility':True,'visual_acceptance':False,'hardware_claim':False,'natural_terminal_claim':False}
(d/'independent-native-source-posts-comparison.json').write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
print(json.dumps(out,indent=2))
assert any(r['pixel_count_changed']>0 for r in metrics),"actual source mesh changed but all predeclared views showed no raster effect"
