#!/usr/bin/env python3
"""Authored broad launch-sector coverage on verified C native fields. This
is source geometry and conservative circular contact footprints only, not
simulated/observed tire paths, inferred hits or score. Input provenance is
immutable source plus the earlier *static* source target/animal plan.
"""
import argparse,hashlib,json,math,pathlib,collections
import numpy as np
from scipy.ndimage import distance_transform_edt
ap=argparse.ArgumentParser();ap.add_argument('--source',type=pathlib.Path,required=True);ap.add_argument('--polygon-ids',type=pathlib.Path,required=True);ap.add_argument('--prior-plan',type=pathlib.Path,required=True);ap.add_argument('--output',type=pathlib.Path,required=True);args=ap.parse_args();args.output.mkdir(parents=True,exist_ok=True)
a=np.load(args.source);h=a['height'];c=a['classes'];over=a['overlap'];water=a['water'];polybytes=args.polygon_ids.read_bytes();assert hashlib.sha256(polybytes).hexdigest()=='daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a';poly=np.frombuffer(polybytes,dtype='<u4').reshape((721,481));prior=json.loads(args.prior_plan.read_text());assert prior['no_observed_trajectory_or_score'] and prior['source_npz_sha256']==hashlib.sha256(args.source.read_bytes()).hexdigest()
gx,gz=np.gradient(h,2,2);normal=1/np.sqrt(1+gx*gx+gz*gz);dry=np.isin(c,[8,12])&(over==1)&~water;wet=np.isin(c,[16,22])|water;wetdist=distance_transform_edt(~wet)*2
START=(-10.,-210.);BASE_YAW=-15.;ANGLES=np.arange(-70.,70.01,1.);TIRE_R=.2075 # actual starter child nominal radius; coverage geometry only
# Conservative minimum halfwidth, full projected clearance radius. All four
# recipes qualified previously for direct real solver contacts child/adult.
RECIPES={'carton':(.22,.43),'empty_pail':(.075,.20),'watering_can':(.196,.44),'enamel_cup':(.035,.12)}
# Deliberate scatter cells, not literal rows: independent angular sectors
# (wide, full user aim range), staggered radial bands, varied farm supplies.
# 12+12 close sectors then 12 each follow-through band, plus an outer broad
# support cell. Different radial phase per sector prevents continuous walls.
BANDS=[(7.5,15.5,2),(16.0,28.0,2),(29.0,44.0,1),(45.0,62.0,1),(63.0,82.0,1),(83.0,100.0,1)]
SECTORS=[(-72.+i*12.,-60.+i*12.) for i in range(12)]
def dist(a,b):return math.hypot(a[0]-b[0],a[1]-b[1])
def support(p,r):
 samples=[p]+[(p[0]+r*f*math.cos(i*math.tau/16+.21*f),p[1]+r*f*math.sin(i*math.tau/16+.21*f)) for f in (.35,.70,1.) for i in range(16)]
 cells=[]
 for x,z in samples:
  i=int(math.floor((x+160)/2));j=int(math.floor((z+480)/2))
  if not(0<=i<720 and 0<=j<480):return None
  cells.extend(((i,j),(i+1,j),(i,j+1),(i+1,j+1)))
 ii,jj=tuple(zip(*cells));polys=set(int(x) for x in poly[ii,jj]);
 if len(polys)!=1 or 0 in polys or not np.all(dry[ii,jj]) or float(np.min(normal[ii,jj]))<.88 or float(np.min(wetdist[ii,jj]))<3.:return None
 i=int(math.floor((p[0]+160)/2+.5));j=int(math.floor((p[1]+480)/2+.5))
 return {'actual_source_polygon_id':next(iter(polys)),'source_class':int(c[i,j]),'source_height_m':float(h[i,j]),'minimum_source_normal_y':float(np.min(normal[ii,jj])),'minimum_native_water_margin_m':float(np.min(wetdist[ii,jj])),'source_samples':len(samples),'source_four_corner_posts':len(set(cells))}

def coverage(p,recipe):
 # Static ray/footprint intersection approximate conservative minimum halfwidth
 # (not physical simulation). No output is hit credit or a guarantee.
 r=dist(p,START);theta=math.degrees(math.atan2(p[1]-START[1],p[0]-START[0]))-BASE_YAW;half=math.degrees(math.asin(min(.999,(RECIPES[recipe][0]+TIRE_R)/r)))
 return np.abs(ANGLES-theta)<=half

existing=[]
for t in prior['props']:
 if t['group_index']<9:continue
 recipe='empty_pail' if t['recipe']=='pail' else t['recipe'];existing.append({'site':t['site'],'radius_m':t['radius_m'],'recipe':recipe})
for t in prior['animals']:existing.append({'site':t['site'],'radius_m':t['radius_m'],'animal':True})
ring_sites=[]
for ang in [-42.,42.,-30.,30.,-18.,18.]:
 t=math.radians(BASE_YAW+ang)
 for r in [74.,82.,90.,64.]:
  trial=[(round(START[0]+(r+i*7)*math.cos(t),3),round(START[1]+(r+i*7)*math.sin(t),3)) for i in range(3)]
  if all(support(q,2.8) and support(q,2.8)['minimum_source_normal_y']>=.90 and support(q,2.8)['minimum_native_water_margin_m']>=4. and all(dist(q,e['site'])>e['radius_m']+3.1 for e in existing) for q in trial):ring_sites=trial;break
 if ring_sites:break
assert len(ring_sites)==3
# Separate field-side real licensed animal herds, broad protected aperture.
fauna=[]; rejected_fauna=[]
for group,(bearing,r,kind,n_members,rad) in enumerate([(-65.,48.,3,3,3.8),(65.,48.,6,4,2.5),(-55.,75.,4,2,1.5),(55.,78.,5,3,2.85),(-48.,95.,7,2,2.7),(48.,98.,8,2,2.95)]):
 t=math.radians(BASE_YAW+bearing); center=(START[0]+r*math.cos(t),START[1]+r*math.sin(t))
 for member in range(n_members):
  a=member*math.tau/n_members+group*.91;seed=(center[0]+7*math.cos(a),center[1]+6*math.sin(a)); found=None
  for rr in (0.,2.,4.,6.,9.,12.,16.):
   for k in range(12):
    p=(round(seed[0]+rr*math.cos(k*math.tau/12+rr*.17),3),round(seed[1]+rr*math.sin(k*math.tau/12+rr*.17),3)); delta=(p[0]-START[0],p[1]-START[1]); forward=delta[0]*math.cos(math.radians(BASE_YAW))+delta[1]*math.sin(math.radians(BASE_YAW));side=-delta[0]*math.sin(math.radians(BASE_YAW))+delta[1]*math.cos(math.radians(BASE_YAW));
    if dist(p,START)<38+rad or (forward<105 and abs(side)<24+rad) or any(dist(p,q)<rad+3.1 for q in ring_sites) or any(dist(p,e['site'])<rad+e['radius_m']+1.15 for e in existing+fauna):continue
    proof=support(p,rad)
    if not proof or proof['minimum_source_normal_y']<.91 or proof['minimum_native_water_margin_m']<4.:continue
    found={'id':f'B0-DINGLE-FAUNA-CREST-{group:02d}-{member:02d}','group':20+group,'member':member,'site':p,'radius_m':rad,'animal':True,'kind':kind,**proof};break
   if found:break
  if found:fauna.append(found)
  else:rejected_fauna.append({'group':group,'member':member,'kind':kind})
existing+=fauna
accepted=[];rejected=[]
# Static coverage only by radius band, not by actual test heading or trace.
coverage_before=np.zeros(len(ANGLES), dtype=int)
for t in existing:
 if 'recipe' in t and dist(t['site'],START)<=100.:coverage_before+=coverage(t['site'],t['recipe'])
coverage_now=coverage_before.copy()
# Deterministic varied recipe assignment; enamel intentionally uncommon
# small accessory. No assignment depends on the later trial or tire path.
recipe_cycle=['carton','watering_can','empty_pail','carton','empty_pail','watering_can','carton','empty_pail','watering_can','enamel_cup','carton','watering_can']
for band,(rmin,rmax,count) in enumerate(BANDS):
 # Prioritize no angular sector by measured trajectory. Interleaved order
 # balances opposite flanks; each sector eventually receives its own cell.
 order=[0,11,1,10,2,9,3,8,4,7,5,6] if band%2==0 else [5,6,4,7,3,8,2,9,1,10,0,11]
 for sect in order:
  amin,amax=SECTORS[sect]
  for member in range(count):
   recipe=recipe_cycle[(band*7+sect*3+member*5)%len(recipe_cycle)];rad=RECIPES[recipe][1];candidate_rows=[]
   # Geometric deliberate offset from sector edge/center. Stagger depth
   # independently by sector/band/membership; no constant-depth ring wall.
   base_r=rmin+(rmax-rmin)*(.15+.65*((sect*.381966+band*.223606+member*.47)%1.))
   base_a=amin+(amax-amin)*(.18+.64*((sect*.618034+band*.321+member*.47)%1.))
   for ri in range(8):
    r=rmin+(rmax-rmin)*(ri+.5)/8.
    for ai in range(7):
     angle=amin+(amax-amin)*(ai+.5)/7.;t=math.radians(angle+BASE_YAW);p=(round(START[0]+r*math.cos(t),3),round(START[1]+r*math.sin(t),3))
     if any(dist(p,q)<rad+3.1 for q in ring_sites):continue
     # Existing actual source layout's runtime lower bound is2.1m between
     # small centers. Add a conservative shape/genetic gap for full gait.
     if any(dist(p,t['site'])<max(2.15,rad+t['radius_m']+(1.15 if not t.get('animal',False) else .85)) for t in existing+accepted):continue
     proof=support(p,rad+.38)
     if not proof:continue
     hits=coverage(p,recipe)
     # Prefer broad geometric coverage of least-represented angular cells,
     # then proximity to authored staggered seed. No actual physics traces.
     gain=float(np.sum(hits/(1+coverage_now)))
     bias=abs(r-base_r)/(rmax-rmin)+abs(angle-base_a)/(amax-amin)
     candidate_rows.append((-gain+.22*bias,bias,ri,ai,p,hits,proof))
   if not candidate_rows:rejected.append({'band':band,'sector':sect,'member':member,'recipe':recipe,'reason':'no dry same-field source cell with static physical clearance'});continue
   best=min(candidate_rows,key=lambda q:q[:4]);_,_,_,_,p,hits,proof=best;coverage_now+=hits
   accepted.append({'id':f'B0-DINGLE-PROP-CREST-{band:02d}-{sect:02d}-{member:02d}','band':band,'sector':sect,'member':member,'site':p,'recipe':recipe,'radius_m':rad,'yaw_deg':float((band*61+sect*37+member*113)%360),**proof})
# Static no-wall check of actual prop centers/circumradii and reserved gait.
min_gap=min(dist(t['site'],o['site'])-t['radius_m']-o['radius_m'] for i,t in enumerate(accepted) for o in (existing+accepted[:i]))
counts=collections.Counter(t['band'] for t in accepted);sectors=collections.Counter(t['sector'] for t in accepted)
near=[t for t in accepted if dist(t['site'],START)<=28.];near_cov=np.zeros(len(ANGLES),int)
for t in existing+near:
 if 'recipe' in t and dist(t['site'],START)<=28.:near_cov+=coverage(t['site'],t['recipe'])
report={'source_sha256':prior['source_npz_sha256'],'source_polygon_raw_sha256':prior['source_polygon_id_raster_raw_sha256'],'prior_static_plan_sha256':hashlib.sha256(args.prior_plan.read_bytes()).hexdigest(),'level_design_not_gameplay_simulation':True,'no_observed_trajectory_or_score_input':True,'authoring_method':'staggered broad polar sectors around surveyed starter aperture; true dry same-source-field support, geometric actual recipe footprint coverage only; no wall or scripted collision','crest_origin':START,'crest_base_yaw_deg':BASE_YAW,'ground_ring_sites':ring_sites,'crest_fauna':fauna,'rejected_fauna':rejected_fauna,'accepted':accepted,'rejected':rejected,'near_props_within28m_added':len(near),'all_props_within100m_added':len(accepted),'band_counts':dict(counts),'sector_counts':dict(sectors),'recipe_counts':dict(collections.Counter(t['recipe'] for t in accepted)),'minimum_source_shape_gap_m':min_gap,'abstract_ray_coverage_before_pct':float(np.mean(coverage_before>0)*100),'abstract_ray_coverage_after_pct':float(np.mean(coverage_now>0)*100),'abstract_ray_coverage_two_after_pct':float(np.mean(coverage_now>=2)*100),'abstract_early28m_ray_coverage_pct':float(np.mean(near_cov>0)*100),'abstract_angular_cells_with_zero_footprint':[float(x) for x in ANGLES[coverage_now==0]],'abstract_ray_coverage_never_guarantees_hit':True}
(args.output/'dingle-c-crest-playfield-source.json').write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items() if k not in ('accepted','rejected','crest_fauna')},indent=2));print('accepted',len(accepted),'rejected',len(rejected))
