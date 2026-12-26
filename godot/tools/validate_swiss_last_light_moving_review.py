
import argparse, hashlib, json, math
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

def check(ok, label):
    if not ok: raise AssertionError(label)
def norm(a,b=None):
    if b is None: b=[0]*len(a)
    return math.sqrt(sum((x-y)**2 for x,y in zip(a,b)))
def read(p):
    p=Path(p)
    d=json.loads((p/'last-light-moving-review.json').read_text())
    check(d['renderer']=='forward_plus' and d['driver']=='vulkan' and d['software'] and d['physical_units'], 'actual software Forward+ Vulkan')
    check(d['actual_legal_launch'] and d['actual_free_explore_no_record'] and d['final_state']=='RUNNING','legal actual read-only exploration')
    check(d['survey_sha256']=='3d054024a6e3a86cd013fb4266f9ae43efd667db4e1226388790f8f7401d7d46','exact DTM')
    check(d['asset_manifest_sha256']=='028b989246e5b29f28d41adc2b407fef5304d0b20ec64f0e754adb326399c619','exact licensed assets')
    check(d['actual_source_detail']['last_light_source_slice_resident'],'source resident')
    check(abs(d['camera_focal_mm']-40)<.001 and abs(d['camera_aperture']-8)<.001 and abs(d['camera_ev100']-d['base_ev100'])<.001,'same optics, authored exposure retained')
    check(not d['artificial_motion_blur'] and not d['frame_interpolation'],'raw actual frames')
    f=d['frames']; check(len(f)==72 and d['capture_fps']==24 and d['actual_contact_frames']>0,'72 actual frames and surface contacts')
    check(norm(f[-1]['tire'],f[0]['tire'])>=10 and max(norm(i['angular_velocity']) for i in f)>5,'actual moving spinning tire')
    check(max(i['speed_mps'] for i in f)>=10,'kinetic speed')
    for n,r in enumerate(f):
        path=p/r['name']
        check(r['name']==f'frame{n:04d}.png' and hashlib.sha256(path.read_bytes()).hexdigest()==r['sha256'],'unaltered actual frame bytes')
        with Image.open(path) as im: check(im.size==(1280,720),'720p')
        check(r['camera']['terrain_clear'] and r['camera']['envelope']['full'] and r['draws']>0 and r['primitives']>0,'full actual tire envelope and real draw')
        if n: check(abs(r['simulation_s']-f[n-1]['simulation_s']-1/24)<.018,'actual fixed simulation cadence')
    v=json.loads((p/'video.json').read_text())['streams'][0]
    check(v['width']==1280 and v['height']==720 and v['r_frame_rate']=='24/1' and int(v['nb_frames'])==72 and abs(float(v['duration'])-3)<.03,'genuine three second 720p encode')
    check(d['source_art_active_max']>0 if d['candidate'] else d['source_art_active_max']==0,'correct art arm')
    if d['candidate']:
        check(d['lighting']['sky'].endswith('hilly_terrain_01_puresky_1k.hdr'),'actual new photographed sky')
        check(not any(r['art'].get('rejected_reduced_tree_lods_used',False) for r in f),'no rejected reduced trees')
    return d

def compare(a,b,out):
    x,y=read(a),read(b)
    check(not x['candidate'] and y['candidate'],'baseline/candidate separation')
    for key in ['source_sha','survey_sha256','asset_manifest_sha256','start_xz_m','staged_start_site_index','heading_deg','requested_legal_power_mps','tire_id']:
        check(x[key]==y[key],'matched '+key)
    differences=[]
    for i,j in zip(x['frames'],y['frames']):
        check(i['physics_tick']==j['physics_tick'] and abs(i['simulation_s']-j['simulation_s'])<.001,'same real physical ticks')
        check(norm(i['tire'],j['tire'])<.08 and norm(i['velocity'],j['velocity'])<.15,'same physical trajectory')
        check(norm(i['camera']['position'],j['camera']['position'])<.1 and norm(i['camera']['focus'],j['camera']['focus'])<.1,'same camera pose')
        check(i['actual_surface_contact']==j['actual_surface_contact'] and i['score']==j['score'] and i['hits']==j['hits'],'same gameplay events')
        differences.append(norm(i['tire'],j['tire']))
    frames=[]
    for index in [0,24,48,71]:
        name=f'frame{index:04d}.png'
        with Image.open(Path(a)/name) as im1, Image.open(Path(b)/name) as im2:
            l,r=im1.convert('RGB'),im2.convert('RGB')
            frames.append({'frame':index,'mean_rgb_difference':ImageStat.Stat(ImageChops.difference(l,r)).mean,'baseline_luminance':ImageStat.Stat(l.convert('L')).mean[0],'candidate_luminance':ImageStat.Stat(r.convert('L')).mean[0]})
    check(any(sum(k['mean_rgb_difference'])>1 for k in frames),'visually distinct actual framebuffer')
    Path(out).write_text(json.dumps({'matched_actual_physical_path_max_delta_m':max(differences),'frames':frames,'candidate_source_art_in_frustum_max':y['source_art_in_frustum_max'],'candidate_path_m':y['frames'][-1]['path_m'],'baseline_path_m':x['frames'][-1]['path_m'],'software_renderer_only':True,'visual_acceptance':'human review required'},indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('baseline');p.add_argument('candidate',nargs='?');p.add_argument('--out',default='moving-metrics.json');a=p.parse_args()
    if a.candidate: compare(a.baseline,a.candidate,a.out)
    else: read(a.baseline)
    print('Actual moving capture evidence contract passed.')
