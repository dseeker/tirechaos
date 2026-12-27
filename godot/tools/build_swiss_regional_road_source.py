#!/usr/bin/env python3
"""Deterministic source road coverage raster from official swissTLM3D.
Exact official centerlines, nominal midpoint widths (not measured edges).
No aerial color/shadow input. Preserve two protected authored tarn tiles."""
import json, hashlib, math, sys
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
root=Path(__file__).resolve().parent/"source_data"/"swiss_regional_road"
raw=root/'swisstopo-road-identify-source.json'
union_file=root/'swisstopo-road-feature-union.json'
rawdata=json.loads(raw.read_text())['results'];union=json.loads(union_file.read_text())
features=sorted(union['features'],key=lambda x:int(x['featureId']))
assert len(features)==len(rawdata)==union['whole_count']==union['tiled_union_count']==64
by_id={int(f['featureId']):f for f in rawdata}
for f in features:
 assert f['geometry']==by_id[int(f['featureId'])]['geometry'] and f['properties']==by_id[int(f['featureId'])]['properties']
bounds=(2784320,1189280,2785440,1190400);world=(3360,320,4480,1440)
# Class width midpoint from official swissTLM3D 2.4 catalog; 1m path class
# defines upper bound 1.8m, use explicit approximate 1.2m.
widths={9:7.205,10:5.205,11:3.505,15:2.305,16:1.2,20:9.205}
S=8;N=1120*S;TARGET=2240
hard=Image.new('L',(N,N));natural=Image.new('L',(N,N))
draws={100:ImageDraw.Draw(hard),200:ImageDraw.Draw(natural)}
lengths={100:0.,200:0.};counts={100:0,200:0};records=[]
def clip_seg(a,b,box):
 x0,y0=map(float,a);x1,y1=map(float,b);dx=x1-x0;dy=y1-y0;p=(-dx,dx,-dy,dy);q=(x0-box[0],box[2]-x0,y0-box[1],box[3]-y0);lo,hi=0.,1.
 for pp,qq in zip(p,q):
  if abs(pp)<1e-12:
   if qq<0:return None
  else:
   r=qq/pp
   if pp<0:lo=max(lo,r)
   else:hi=min(hi,r)
   if lo>hi:return None
 return ((x0+lo*dx,y0+lo*dy),(x0+hi*dx,y0+hi*dy))
for f in features:
 props=f['properties'];klass=props['objektart'];role=props['belagsart'];assert klass in widths and role in draws
 width=widths[klass];line_len=0.;rows=[]
 for line in f['geometry']['coordinates']:
  dst=[]
  for a,b in zip(line,line[1:]):
   clipped=clip_seg(a,b,bounds)
   if clipped is None:continue
   (x0,y0),(x1,y1)=clipped
   line_len+=math.hypot(x1-x0,y1-y0)
   px=[((x0-bounds[0])*S,(bounds[3]-y0)*S),((x1-bounds[0])*S,(bounds[3]-y1)*S)]
   stroke=max(1,round(width*S));radius=stroke*.5;dr=draws[role]
   dr.line(px,fill=255,width=stroke)
   for x,y in px:dr.ellipse((x-radius,y-radius,x+radius,y+radius),fill=255)
   dst.append([[x0-bounds[0]+world[0],bounds[3]-y0+world[1]],[x1-bounds[0]+world[0],bounds[3]-y1+world[1]]])
  if dst:rows.append(dst)
 if line_len>0:
  records.append({'feature_id':int(f['featureId']),'official_class':klass,'official_surface':role,'nominal_width_m':width,'clipped_length_m':round(line_len,6),'road_name':props['strassenname'],'world_line_segments':rows})
  lengths[role]+=line_len;counts[role]+=1
# Protect exactly the same two authored tarn microtiles. All other source
# line axes are untouched. Do not remove any measured canopy seats.
for dr in draws.values():
 dr.rectangle(((4320-world[0])*S,0,N-1,(640-world[1])*S-1),fill=0)
a=np.asarray(hard.resize((TARGET,TARGET),Image.Resampling.BOX),dtype=np.uint8)
b=np.asarray(natural.resize((TARGET,TARGET),Image.Resampling.BOX),dtype=np.uint8)
b=np.minimum(b,255-a)
img=np.stack([a,b,np.zeros_like(a)],axis=2)
out=root/'swiss_regional_road_roles_50cm.png';Image.fromarray(img).save(out,optimize=True)
manifest={'official_dataset':'swissTLM3D roads and tracks','source':'Federal Office of Topography swisstopo geo.admin.ch REST identify','source_license':'Open Government Data; attribution swisstopo','source_catalog':'https://www.swisstopo.admin.ch/dam/de/sd-web/A3kQ2dAgenqG/2026-02%20swissTLM3D%202.4%20OK-DE.pdf#page=19','source_acquired_utc':union['source_date_utc'],'whole_response_sha256':hashlib.sha256(raw.read_bytes()).hexdigest(),'tiled_union_sha256':hashlib.sha256(union_file.read_bytes()).hexdigest(),'exact_whole_and_tiled_feature_count':64,'source_bbox_lv95':list(bounds),'world_bbox':list(world),'pixel_resolution_m':.5,'pixel_dimensions':[TARGET,TARGET],'channels':{'R':'hard road source centerline coverage','G':'natural road/track source centerline coverage','B':'zero'},'nominal_widths_m':widths,'nominal_width_note':'Official width category midpoint; 1m path representative 1.2m, no measured exact road edges. Road surface actual class 100 hard (asphalt/concrete), 200 natural (gravel/grass).','mask_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'decoded_rg_sha256':hashlib.sha256(img[:,:,:2].copy().tobytes()).hexdigest(),'hard_coverage_m2':float(a.sum()/255*.25),'natural_coverage_m2':float(b.sum()/255*.25),'clipped_road_feature_counts':counts,'clipped_road_source_axis_m':lengths,'protected_author_tarn_world_extent':[4320,320,4480,640],'road_records':records}
(root/'swiss_regional_road_manifest.json').write_text(json.dumps(manifest,sort_keys=True,indent=2)+'\n')
print({k:v for k,v in manifest.items() if k!='road_records'})
