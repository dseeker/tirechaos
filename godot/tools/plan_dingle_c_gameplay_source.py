#!/usr/bin/env python3
"""Static source-coordinate design for Dingle C only. Reads verified source
terrain/NLC, no game telemetry, solver routes or scores. Runtime must still
validate actual physical terrain, registered bodies, ring and gait clearance.
"""
import numpy as np, math,json,pathlib,hashlib,argparse
from scipy.ndimage import distance_transform_edt
from PIL import Image,ImageDraw,ImageFont
ap=argparse.ArgumentParser();ap.add_argument('--source',type=pathlib.Path,required=True);ap.add_argument('--output',type=pathlib.Path,required=True);ap.add_argument('--polygon-ids',type=pathlib.Path,required=True);args=ap.parse_args();p=args.source;a=np.load(p);poly_raw=args.polygon_ids.read_bytes();assert hashlib.sha256(poly_raw).hexdigest()=='daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a';poly=np.frombuffer(poly_raw,dtype='<u4').reshape((721,481));h=a['height'];c=a['classes'];over=a['overlap'];water=a['water'];gx,gz=np.gradient(h,2,2);normal=1/np.sqrt(1+gx*gx+gz*gz)
dry=np.isin(c,[8,12])&(over==1)&~water
wet=np.isin(c,[16,22])|water
wetdist=distance_transform_edt(~wet)*2
classdist=distance_transform_edt(dry)*2
start=(-12.,0.); output=args.output;output.mkdir(parents=True,exist_ok=True)
# Authored broad field pockets are not per-heading guides. Separate natural
# field-side loose supplies, each <7 actual props, with open ground between.
# Coordinates are sources in NEW Dingle world, not old map or observed path.
POCKETS=[
 ('first_open_field',(-0.5,-0.5),0.,['carton','pail','watering_can','carton','enamel_cup','carton']),
 ('upper_south_edge',(1.,-12.5),35.,['pail','carton','watering_can','carton']),
 ('upper_north_edge',(2.,13.5),-45.,['carton','pail','watering_can','enamel_cup']),
 ('west_sunlit_field',(19.,-23.),65.,['carton','watering_can','pail','carton']),
 ('north_open_field',(15.,22.5),-30.,['pail','carton','enamel_cup','watering_can']),
 ('central_supply_spill',(23.5,0.5),-15.,['carton','pail','watering_can','carton','enamel_cup']),
 ('lower_south_hollow',(38.,-12.5),37.,['watering_can','carton','pail','carton']),
 ('lower_north_hollow',(44.,13.),-55.,['carton','pail','watering_can','enamel_cup']),
 ('lower_meadow_transition',(63.,-2.),18.,['pail','carton','watering_can','carton']),
 # Further field-spaced production, not contiguous rows or huge groups.
 ('field_02_south',(132.,-42.),29.,['carton','pail','watering_can']),
 ('field_03_north',(180.,70.),-18.,['watering_can','enamel_cup','carton']),
 ('field_04_south',(287.,-100.),46.,['pail','carton','watering_can']),
 ('field_05_north',(374.,94.),-37.,['carton','pail','enamel_cup']),
 ('field_06_south',(486.,-95.),14.,['watering_can','carton','pail']),
 ('field_07_north',(630.,122.),60.,['pail','carton','watering_can']),
 ('field_08_south',(748.,-123.),-21.,['carton','watering_can','enamel_cup']),
 ('field_09_north',(899.,85.),33.,['pail','carton','watering_can']),
 ('field_10_south',(1040.,-80.),-58.,['carton','watering_can','pail']),
 ('field_11_north',(1150.,126.),22.,['pail','carton','enamel_cup'])]
OFFSETS=[(-1.5,0.3),(2.6,-2.8),(3.8,2.4),(-4.2,-2.2),(-2.7,4.0),(7.2,.7)]
# First cluster's one visible central low pack sits on an authored beginner
# approach, independent of any physics replay; all other offsets irregular.
PROPS={'carton':(.43,.88),'pail':(.20,.88),'watering_can':(.44,.88),'enamel_cup':(.12,.88)}
# Source-compatible actual licensed fauna species + conservative prior gait radius.
# Near heavy animals are flank-only, not in the protected initial playfield.
HERDS=[('upper_west_cattle',(47,-43),3,3),('upper_north_sheep',(55,43),6,4),('upper_hedge_hare',(90,-53),4,2),('lower_north_pigs',(128,65),5,3),('lower_south_sheep',(175,-74),6,4),('east_field_deer',(254,101),7,3),('west_field_fox',(291,-102),8,2),('mid_cattle',(360,95),3,3),('mid_sheep',(442,-114),6,4),('mid_hare',(530,130),4,2),('mid_pigs',(610,-126),5,3),('lower_deer',(716,150),7,3),('lower_sheep',(820,-133),6,4),('lower_cattle',(924,96),3,3),('far_hare',(1030,-120),4,2),('far_fox',(1130,136),8,2)]
# Prior exact source sizes and existing 6s gait radii, conservative support disk.
SIZES=[(.75,2.52),(.20,.45),(.54,1.79),(.50,1.21),(.29,1.16),(.19,1.09)]
GAIT=[.78,.25,.57,.52,.62,.85]
def gait_radius(kind):return 2*GAIT[kind-3]+math.hypot(*SIZES[kind-3])*.5+(.21 if kind==3 else 0)+.65

def ixz(p):return int(math.floor((p[0]+160)/2+.5)),int(math.floor((p[1]+480)/2+.5))
def sample(p):
 i,j=ixz(p)
 if not(0<=i<h.shape[0] and 0<=j<h.shape[1]):return None
 return i,j

def distance(a,b):return math.hypot(a[0]-b[0],a[1]-b[1])
def add(a,b):return a[0]+b[0],a[1]+b[1]
def angles(n,phase=0):return [phase+i*math.tau/n for i in range(n)]
def support(p,r,minnormal,wetmargin):
 pts=[p]+[(p[0]+r*f*math.cos(t),p[1]+r*f*math.sin(t)) for f in (.35,.7,1.) for t in angles(16,.21*f)]
 idx=[sample(q) for q in pts]
 if any(q is None for q in idx):return None
 # Runtime actual C open_site requires all four cell corners. Native source
 # eligibility mirrors that conservative geographical boundary condition.
 corners=[]
 for q in pts:
  i=int(math.floor((q[0]+160)/2));j=int(math.floor((q[1]+480)/2))
  if not(0<=i<h.shape[0]-1 and 0<=j<h.shape[1]-1):return None
  corners.extend(((i,j),(i+1,j),(i,j+1),(i+1,j+1)))
 ii,jj=tuple(zip(*corners))
 if not np.all(dry[ii,jj]) or float(np.min(normal[ii,jj]))<minnormal or float(np.min(wetdist[ii,jj]))<wetmargin:return None
 parts=set(int(v) for v in poly[ii,jj]);
 if len(parts)!=1 or 0 in parts:return None
 return {'actual_source_polygon_id':next(iter(parts)),'source_class':int(c[ixz(p)]),'source_height_m':float(h[ixz(p)]),'source_normal_y_min':float(np.min(normal[ii,jj])),'source_water_margin_m':float(np.min(wetdist[ii,jj])),'source_support_samples':len(idx),'source_native_nearest_posts':len(set(idx)),'source_four_corner_posts':len(set(corners)),'source_grade_xy':[float(gx[ixz(p)]),float(gz[ixz(p)])]}

def site_candidates(seed,maxradius):
 yield seed
 for radius in (2.,4.,6.,9.,12.,16.,22.,30.,40.):
  if radius>maxradius:break
  for t in angles(12,radius*.173):yield seed[0]+radius*math.cos(t),seed[1]+radius*math.sin(t)

# Three genuine ground-skill ring positions on an authored dry field flank.
# No artificial jump. Protect complete disk before choosing target pockets.
rings=[]
for origin in [(78.,30.),(85.,24.),(92.,31.),(80.,-32.)]:
 d=(.97,-.243 if origin[1]>0 else .243)
 trial=[add(origin,(i*7*d[0],i*7*d[1])) for i in range(3)]
 if all(support(q,2.8,.90,4.) for q in trial):rings=trial;break
assert len(rings)==3
placed=[];props=[];rejected=[]
for group,(name,center,rot,recipes) in enumerate(POCKETS):
 for member,recipe in enumerate(recipes):
  theta=math.radians(rot);ox,oz=OFFSETS[member];seed=add(center,(ox*math.cos(theta)-oz*math.sin(theta),ox*math.sin(theta)+oz*math.cos(theta)))
  r,mn=PROPS[recipe]; success=None
  for candidate in site_candidates(seed,6. if group<9 else 22.):
   q=tuple(round(x,3) for x in candidate)
   if distance(q,start)<4.2 or any(distance(q,t)<3.1+r for t in rings):continue
   if any(distance(q,t['site'])<max(2.1,r+t['radius_m']+1.15) for t in placed):continue
   proof=support(q,r+.38,mn,3.)
   if not proof:continue
   success={'group':name,'group_index':group,'member':member,'recipe':recipe,'seed':seed,'site':q,'source_id':f'B0-DINGLE-PROP-{group:02d}-{member:02d}','radius_m':r,'yaw_deg':float((rot+member*37)%360),**proof};break
  if success:props.append(success);placed.append(success)
  else:rejected.append({'group':name,'member':member,'recipe':recipe,'seed':seed})

animals=[]
for group,(name,center,kind,count) in enumerate(HERDS):
 r=gait_radius(kind)
 for member in range(count):
  # Loose herd ellipse with broad distinct clearings, no repeated triplets.
  t=member*math.tau/count+group*.91
  seed=add(center,((5.5+count*.55)*math.cos(t),(4.5+count*.60)*math.sin(t)))
  success=None
  for candidate in site_candidates(seed,40.):
   q=tuple(round(x,3) for x in candidate)
   if q[0]<38. or distance(q,start)<38.+r or abs(q[1])<24.+r and q[0]<105.:continue
   if any(distance(q,t)<r+3.1 for t in rings):continue
   if any(distance(q,t['site'])<r+t['radius_m']+.65 for t in placed):continue
   proof=support(q,r,.91 if kind in (3,5,6,7) else .88,4.)
   if not proof:continue
   success={'group':name,'group_index':group,'member':member,'kind':kind,'seed':seed,'site':q,'source_id':f'B0-DINGLE-FAUNA-{group:02d}-{member:02d}','radius_m':r,**proof};break
  if success:animals.append(success);placed.append(success)
  else:rejected.append({'group':name,'member':member,'kind':kind,'seed':seed})
report={'source_npz_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'source_polygon_id_raster_raw_sha256':hashlib.sha256(poly_raw).hexdigest(),'coordinate_system':'World x[-160,1280],z[-480,480] ; ITM E443600-x,N602500-z ; native 2m x-major','actual_source_only_not_runtime':True,'no_observed_trajectory_or_score':True,'start':{'site':start,**support(start,.5,.9,4.)},'ground_ring_sites':rings,'props':props,'animals':animals,'rejected':rejected,'near_props':sum(t['group_index']<9 for t in props),'far_props':sum(t['group_index']>=9 for t in props),'minimum_source_normal':min(t['source_normal_y_min'] for t in placed),'minimum_source_water_margin':min(t['source_water_margin_m'] for t in placed)}
(output/'dingle-c-static-source-plan.json').write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items() if k not in ('props','animals','rejected')},indent=2));print('props',len(props),'animals',len(animals),'rejected',len(rejected))
from collections import Counter
print('prop recipes',Counter(t['recipe'] for t in props),'animal species',Counter(t['kind'] for t in animals),'source classes',Counter(t['source_class'] for t in placed));print('near props',[(t['source_id'],t['site'],t['recipe']) for t in props if t['group_index']<9]);print('rejected',rejected)
