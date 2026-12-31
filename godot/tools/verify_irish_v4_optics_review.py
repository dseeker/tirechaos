import json,pathlib,hashlib,sys,math,statistics
import numpy as np
from PIL import Image,ImageDraw,ImageFont
root=pathlib.Path(sys.argv[1]);source=sys.argv[2];errors=[];r={}
arms=['fog-stock','fog-positive','fog-negative','lens-on','lens-off']
def req(v,label):
 if not v:errors.append(label)
def close(a,b,tol=1e-7):
 if type(a) is not type(b) and not (isinstance(a,(int,float)) and isinstance(b,(int,float))):return False
 if isinstance(a,dict):return a.keys()==b.keys() and all(close(a[k],b[k],tol) for k in a)
 if isinstance(a,list):return len(a)==len(b) and all(close(x,y,tol) for x,y in zip(a,b))
 if isinstance(a,(int,float)) and not isinstance(a,bool):return math.isfinite(a) and math.isfinite(b) and abs(a-b)<=tol
 return a==b
def pix(arm,row):
 p=root/arm/row['file'];raw=p.read_bytes()
 req(hashlib.sha256(raw).hexdigest()==row['sha256'],arm+' actual raster SHA')
 img=Image.open(p).convert('RGB');req(img.size==(1280,720),arm+' actual raster size')
 return np.asarray(img,dtype=np.float32)/255
def strip(d,k):return {a:b for a,b in d.items() if a!=k}
for arm in arms:
 p=root/arm/'optics.json';x=json.loads(p.read_text());r[arm]=x
 req(x['source']==source and x['arm']==arm and x['renderer']=='forward_plus' and x['display']!='headless' and x['failures']==0,arm+' actual driver/source')
 req('--no-impact-physics-clock-review' in x['flags'] and '--no-irish-meadow-afternoon-review' in x['flags'],arm+' exact explicit negative flags')
 req('--lens-effects' in x['flags'] if arm=='lens-on' else '--no-lens-effects' in x['flags'],arm+' actual existing lens CLI')
 req(len(x['rows'])==(4 if arm.startswith('fog') else 1),arm+' exact expected rows')
def row(arm,name):return next(q for q in r[arm]['rows'] if q['name']==name)
def pose_match(a,b):
 return close(a['camera'],b['camera'],1e-5) and close(a['basis'],b['basis'],1e-6) and close(a['fov'],b['fov'],1e-6)
def packet(a,b,allow_density=False):
 x=a['environment'];y=b['environment']
 return close(strip(x,'fog_density') if allow_density else x,strip(y,'fog_density') if allow_density else y,1e-7)
fog=[]
for a in r['fog-stock']['rows']:
 name=a['name'];b=row('fog-negative',name);c=row('fog-positive',name)
 req(all(q['inspection_only'] for q in [a,b,c]),name+' inspection labeled')
 req(pose_match(a,b) and pose_match(a,c),name+' exact actual inspection camera pose')
 req(a['geometry']==b['geometry']==c['geometry'],name+' actual matched physical terrain/body/save witness')
 req(a['distance_grid']==b['distance_grid']==c['distance_grid'],name+' actual matched ray distances')
 req(packet(a,b) and packet(a,c,True),name+' all environment/light/lens/exposure properties exact (except permitted positive density)')
 req(abs(a['environment']['fog_density']-.00027)<1e-8 and abs(b['environment']['fog_density']-.00027)<1e-8 and abs(c['environment']['fog_density']-.00020)<1e-8,name+' exact actual density')
 pa,pb,pc=[pix(arm,q) for arm,q in [('fog-stock',a),('fog-negative',b),('fog-positive',c)]]
 negative_equal=np.array_equal(pa,pb)
 req(negative_equal,name+' stock vs explicit-negative exact full original raster')
 near=[];far=[];near_y=[];far_detail_a=[];far_detail_c=[];far_changes=[]
 for d in a['distance_grid']:
  u,v=d['uv'];x=int(u*1280);y=int(v*720);s=(slice(max(0,y-4),min(720,y+5)),slice(max(0,x-4),min(1280,x+5)))
  delta=np.abs(pa[s]-pc[s]);ya=pa[s]@np.array([.2126,.7152,.0722]);yc=pc[s]@np.array([.2126,.7152,.0722])
  if 0<d['near_actual_collider_distance_m']<=20 and abs(d['near_actual_collider_distance_m']-d['estimated_terrain_source_distance_m'])<=.5:
   near.extend(delta.flatten().tolist());near_y.extend(np.abs(ya-yc).flatten().tolist())
  elif d['estimated_terrain_source_distance_m']>=250:
   far.extend(delta.flatten().tolist());far_changes.append(float(delta.mean()));far_detail_a.append(float(np.percentile(ya,95)-np.percentile(ya,5)));far_detail_c.append(float(np.percentile(yc,95)-np.percentile(yc,5)))
 near_mean=float(np.mean(near)) if near else None;near_p95=float(np.percentile(near,95)) if near else None
 if near:req(near_mean<=2/255 and near_p95<=5/255,name+' near actual ground pixel tolerance <2/255 mean and <5/255 p95')
 fog.append({'name':name,'negative_raster_exact':negative_equal,'negative_mean_abs_rgb':float(np.abs(pa-pb).mean()),'near_actual_ground_samples':len(near)//(81*3),'near_mean_abs_rgb':near_mean,'near_p95_abs_rgb':near_p95,'near_mean_abs_luma':float(np.mean(near_y)) if near_y else None,'far_estimated_source_samples':len(far_changes),'far_mean_abs_rgb':float(np.mean(far)) if far else None,'far_median_local_luma_range_stock':float(np.median(far_detail_a)) if far_detail_a else None,'far_median_local_luma_range_positive':float(np.median(far_detail_c)) if far_detail_c else None})
req(sum(q['near_actual_ground_samples'] for q in fog)>=25,'at least25 matched true near terrain-ray pixels')
req(sum(q['far_estimated_source_samples'] for q in fog)>=25,'at least25 matched far authoritative terrain-source intersections')
a=r['lens-on']['rows'][0];b=r['lens-off']['rows'][0]
req(not a['inspection_only'] and not b['inspection_only'] and a['tick']==b['tick']==48,'actual unchanged ordinary preimpact render tick')
req(pose_match(a,b), 'existing lens control actual same camera pose')
req(a['geometry']==b['geometry'] and close(a['tire_velocity'],b['tire_velocity'],1e-6) and close(a['tire_basis'],b['tire_basis'],1e-6),'existing lens control actual same physical pose/velocity')
req(packet(a,b),'existing lens control no environment/physical EV change')
req(a['lens']['profile']==b['lens']['profile']=='SKATE_CAM' and close(strip(a['lens'],'real_clock'),strip(b['lens'],'real_clock'),1e-6),'existing lens control actual same physical optics')
req(a['lens_fx']['visible'] and not b['lens_fx']['visible'] and abs(a['lens_fx']['distortion'])>0 and abs(a['lens_fx']['fringe'])>0,'actual native existing lens pass ON/OFF')
pa,pb=pix('lens-on',a),pix('lens-off',b)
def g(im):
 y=im@np.array([.2126,.7152,.0722]);return float(np.percentile(np.abs(np.diff(y,axis=1)),95))
center=(slice(280,480),slice(480,800));edge=(slice(170,600),slice(50,250))
lens={'same_pose':pose_match(a,b),'on_fx':a['lens_fx'],'off_fx':b['lens_fx'],'central_mean_abs_rgb':float(np.abs(pa[center]-pb[center]).mean()),'edge_mean_abs_rgb':float(np.abs(pa[edge]-pb[edge]).mean()),'center_p95_luma_gradient_on':g(pa[center]),'center_p95_luma_gradient_off':g(pb[center]),'actual_pose_ticks':[a['tick'],b['tick']]}
# Labeled actual raw screenshots, never generated or simulated alternative.
w,h=480,270;head=62;lab=26;board=Image.new('RGB',(3*w,head+4*(h+lab)),(18,21,24));d=ImageDraw.Draw(board)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',20);small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',14)
d.text((10,8),'Irish distance haze • actual matched held native inspection',font=font,fill='white')
d.text((10,35),f'Source {source[:8]} | Software Vulkan | stock / explicit-negative .00027 / positive .00020 | no editorial acceptance',font=small,fill='#d5dadf')
for i,q in enumerate(fog):
 for j,arm in enumerate(arms[:1]+['fog-negative','fog-positive']):
  p=root/arm/row(arm,q['name'])['file'];xx=j*w;yy=head+i*(h+lab);board.paste(Image.open(p).convert('RGB').resize((w,h),Image.Resampling.LANCZOS),(xx,yy));d.text((xx+6,yy+h+5),arm+' • '+q['name'],font=small,fill='white')
board.save(root/'actual-fog-matched-board.jpg',quality=92)
board=Image.new('RGB',(2*w,head+h+lab),(18,21,24));d=ImageDraw.Draw(board)
d.text((10,8),'Existing lens-effects control • actual ordinary tick48',font=font,fill='white')
d.text((10,35),f'Source {source[:8]} | same actual pose required | software Vulkan, no editorial acceptance',font=small,fill='#d5dadf')
for j,arm in enumerate(['lens-on','lens-off']):
 xx=j*w;board.paste(Image.open(root/arm/r[arm]['rows'][0]['file']).convert('RGB').resize((w,h),Image.Resampling.LANCZOS),(xx,head));d.text((xx+6,head+h+5),arm+' • native actual launch',font=small,fill='white')
board.save(root/'actual-existing-lens-control-board.jpg',quality=92)
out={'source':source,'strict_technical_pass':not errors,'errors':errors,'fog':fog,'lens_control':lens,'editorial_accepted':False,'physical_user_gpu_qualified':False,'far_distance_is_source_intersection_not_depth_raster':True}
(root/'optics-verification.json').write_text(json.dumps(out,indent=2));print(json.dumps(out,indent=2));sys.exit(0 if not errors else 1)
