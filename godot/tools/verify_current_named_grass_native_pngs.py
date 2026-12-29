"""Independent complete PNG decoding and raw matched-contact comparison, not visual acceptance."""
import argparse, hashlib, json, math, pathlib
from PIL import Image, ImageChops, ImageStat

def decode_exact(path,expected_size,expected_sha):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==expected_sha,f'{path}: PNG bytes differ'
    with Image.open(path) as im:
        assert im.format=='PNG',f'{path}: not PNG'
        im.verify()
    with Image.open(path) as im:
        im.load()  # actual full decoded pixels, not header/hash only
        assert im.size==tuple(expected_size),f'{path}: decoded dimensions differ'
        rgb=im.convert('RGB')
    assert max(ImageStat.Stat(rgb).stddev)>.1,f'{path}: flat/empty framebuffer'
    return rgb

def difference(a,b):
    d=ImageChops.difference(a,b)
    maxima=[max(rgb) for rgb in d.getdata()]
    return {'changed_pixels':sum(v>0 for v in maxima),'gt8_pixels':sum(v>8 for v in maxima),'gt32_pixels':sum(v>32 for v in maxima),'max_rgb_delta':max(maxima,default=0),'mean_abs_rgb':sum(ImageStat.Stat(d).mean)/3,'bbox':d.getbbox(),'pixels':a.width*a.height}

def compare_raw(images,box):
    comparisons={}
    for first,second in [('on','off'),('on','restored'),('off','restored')]:
        comparisons[first+'_'+second]={'full':difference(images[first],images[second]),'contact_roi':difference(images[first].crop(box),images[second].crop(box))}
    return comparisons

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--root',type=pathlib.Path,required=True);p.add_argument('--expected-revision',required=True);a=p.parse_args();out=a.root
    metas={};images={};expected_states={'on':'pressure_on','off':'same_state_uploaded_pages_masked_off','restored':'pressure_restored'}
    for label,state in expected_states.items():
        meta_path=out/f'grass-current-{label}.json';m=json.loads(meta_path.read_text());metas[label]=m
        assert m['revision']==a.expected_revision and m['visual_state']==state and m['image_size']==[1280,720],f'{label}: exact capture metadata'
        images[label]=decode_exact(out/f'grass-current-{label}.png',[1280,720],m['png_sha256'])
    invariants=('physics','camera_transform','camera_eye','camera_target','camera_fov','contact_screen_uv','logical_viewport','source_contact','atlas_sha','index_sha','uploaded_gpu_atlas_sha','uploaded_gpu_index_sha','atlas','occupancy','native_gpu_backed_multimesh_samples','viewport_scale','viewport_msaa','viewport_taa','window_size','gpu','renderer','api')
    assert all(m[key]==metas['on'][key] for m in metas.values() for key in invariants),'actual decoded frame camera/physical/source/renderer metadata mismatch'
    assert metas['on']['shader_pages_sha']==metas['restored']['shader_pages_sha']!=metas['off']['shader_pages_sha'],'actual shader mask/restore mismatch'
    u,v=metas['on']['contact_screen_uv'];assert all(math.isfinite(x) and 0<=x<1 for x in (u,v)),'real projected contact outside framebuffer'
    x,y=round(u*1280),round(v*720);box=(max(0,x-64),max(0,y-64),min(1280,x+65),min(720,y+65));assert box[2]>box[0] and box[3]>box[1],'empty projected contact ROI'
    comparisons=compare_raw(images,box);on_off=comparisons['on_off']['contact_roi'];on_restore=comparisons['on_restored']['contact_roi']
    # Report actual differences and the actual restored-state drift control.
    # No claim of pressure visibility/quality simply because pixels differ.
    useful_pixels=on_off['changed_pixels']>0 and comparisons['on_off']['full']['changed_pixels']>0
    report={'revision':a.expected_revision,'fully_decoded_images':3,'dimensions':[1280,720],'projected_contact_uv':[u,v],'contact_roi_xyxy':box,'comparisons':comparisons,'actual_raw_contact_roi_different':useful_pixels,'contact_delta_gt8_exceeds_restored_drift':on_off['gt8_pixels']>on_restore['gt8_pixels'],'contact_mean_abs_exceeds_restored_drift':on_off['mean_abs_rgb']>on_restore['mean_abs_rgb'],'human_visual_review_pending':True,'visual_acceptance':False,'production_promotion':False}
    (out/'independent-decoded-comparison.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
    if not useful_pixels:raise SystemExit('RED: fully decoded same-state ON/OFF contact ROI has no actual pixel differences')
if __name__=='__main__':main()
