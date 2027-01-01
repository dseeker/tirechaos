#!/usr/bin/env python3
"""Independent actual optical native raster checks; no game/editorial claim."""
import hashlib,itertools,json,math,sys
from pathlib import Path
from PIL import Image
raw=Path(sys.argv[1]);errors=[]
def check(ok,label):
    if not ok: errors.append(label)
report=json.loads((raw/'report.json').read_text())
check(report.get('errors')==[], 'actual driver strict source and raster checks')
check(str(report.get('actual_native_display','')).lower()=='x11','actual X11 display, not headless dummy')
check(report.get('physical_light_units') is True and report.get('actual_light_lux')==76000 and report.get('actual_light_energy')==1 and abs(report.get('actual_ambient_energy',-99)-.18)<.00001 and report.get('actual_camera_exposure')==1,'actual unchanged calibrated QA light/exposure unit controls')
labels=['individual_original','metric_hybrid_card','individual_in_hybrid_material']; sides=[-1,1];relations=[-1,1];angles=[30,60,80]
expect=set(itertools.product(labels,sides,relations,angles)); rows={}
for row in report.get('rows',[]):
    k=(row['label'],int(row['side']),int(row['camera_relative_light_side']),int(row['incidence_deg']))
    check(k in expect and k not in rows,'unique exact source incidence row '+str(k));rows[k]=row
check(set(rows)==expect,'all 36 real native optical incidence cases')
check(report.get('isolated_optical_taa') is False and report.get('isolated_optical_msaa')==0,'isolated diagnostic no temporal/multisample history; no game settings changed')
bindings=report.get('actual_bindings',{});old=bindings.get('original',{});new=bindings.get('hybrid',{})
check(old.get('shader')=='res://shaders/irish_dingle_c_photo_sward.gdshader' and new.get('shader')=='res://shaders/irish_dingle_c_photo_canopy.gdshader','exact actual original/hybrid source shader identities')
for key in ('leaf_color','leaf_normal','has_normal','source_tint','source_roughness','height_m','wind_clock','bend_response','lod_near','lod_far','begin_near','begin_far','supported'):
    check(old.get(key)==new.get(key) and key in old,'same original source material binding '+key)
for key in ('canopy_color','canopy_normal'):
    check(key in new and new[key].get('mips')==10 and len(new[key].get('decoded_sha',''))==64,'actual verified source imported mip/normal atlas '+key)
metrics={};groups={}
for k,row in rows.items():
    label,side,relation,angle=k;stem=f'{label}-side{side}-light{relation}-inc{angle}'
    color_path=raw/(stem+'.png');depth_path=raw/(stem+'.depth.png')
    try:
        color=Image.open(color_path).convert('RGBA');depth=Image.open(depth_path).convert('RGBA');color.load();depth.load()
    except Exception as e:
        errors.append(stem+' original color/depth PNG unavailable: '+str(e));continue
    check(color.size==depth.size==(640,480),'actual original 640x480 color/depth '+stem)
    rgb=list(color.getdata()); d=list(depth.getdata()); mask=bytes(1 if p[3]>=230 else 0 for p in rgb)
    indices=[i for i,v in enumerate(mask) if v]; count=len(indices)
    check(50<count<640*480*.45 and count==row['stats'].get('opaque')==row['actual_depth_attachment_proxy'].get('masked_pixels'),'actual decoded source alpha-mask count '+stem)
    if not indices:continue
    values=sorted(d[i][0] for i in indices); median=values[(len(values)-1)//2]
    check(5<median<250,'actual sampled native source depth not clipped clear/background '+stem)
    check(abs(row['source_light_cos_incidence']-relation*math.cos(math.radians(angle)))<.00002,'exact actual measured light incidence '+stem)
    dm=hashlib.sha256(bytes(d[i][0] for i in indices)).hexdigest();am=hashlib.sha256(mask).hexdigest()
    check(dm==row['actual_depth_attachment_proxy'].get('masked_depth_proxy_sha'),'independent actual masked native depth proxy hash '+stem)
    groups.setdefault((label,side),set()).add((am,dm,count))
    metrics[stem]={'actual_color_png_sha':hashlib.sha256(color_path.read_bytes()).hexdigest(),'actual_depth_png_sha':hashlib.sha256(depth_path.read_bytes()).hexdigest(),'actual_alpha_mask_sha':am,'actual_masked_depth_proxy_sha':dm,'actual_opaque_pixels':count,'actual_depth_proxy_p10_50_90':[values[int((len(values)-1)*v)] for v in (.1,.5,.9)],'actual_luma_p10_50_90':row['stats'].get('luma_p10_50_90')}
for label in labels:
    finite=[v['actual_luma_p10_50_90'][1] for stem,v in metrics.items() if stem.startswith(label+'-') and v.get('actual_luma_p10_50_90')]
    check(len(finite)==12 and any(.015<x<.98 for x in finite),'actual optical source response has measurable unsaturated range '+label)
for key,value in groups.items(): check(len(value)==1,'native actual alpha/depth geometry invariant under illumination '+str(key))
for side in sides:
    check(groups.get(('individual_original',side))==groups.get(('individual_in_hybrid_material',side)),'actual retained individual source optical alpha/depth exact under hybrid shader side '+str(side))
out={'errors':errors,'actual_36_optical_cases':len(metrics),'actual_case_metrics':metrics,'source_scope':'Native optical diagnostic only; actual source alpha/color and depth attachment intensity, no metric depth, radiometric calibration, underlying game light modification, actual supported tire, GPU performance, editorial acceptance or public release.'}
(raw/'independent.json').write_text(json.dumps(out,indent=2)+'\n');print(json.dumps({'errors':errors,'actual_36_optical_cases':len(metrics)}));sys.exit(bool(errors))
