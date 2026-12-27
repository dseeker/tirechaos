"""Generate landscape-first candidate shelves from authentic measured terrain.
Not tire trajectories, no rehearsed aims or scored hits; all placements require actual runtime validation.
Preserves existing deck, proposes new diverse independent targets only.
"""
import pathlib,zipfile,tarfile,io,zlib,numpy as np,scipy.ndimage as nd,json,re,hashlib
from PIL import Image,ImageDraw,ImageFont
p=pathlib.Path(__file__).parent;base=p.parent
with tarfile.open(base/'verified-runtime-v2.tar.gz') as t:
 raw=zlib.decompress(t.extractfile('godot/assets/elevation/dolomite_montanaia/montanaia_1m_f32.bin').read())
assert hashlib.sha256(raw).hexdigest()=='cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8'
dtm=np.frombuffer(raw,'<f4').reshape(2601,2601)[20:2581:2,20:2581:2].copy()
x0,z0=-1350,-447;step=2;n=1281
X=x0+np.arange(n)*step;Z=z0+np.arange(n)*step
source=np.zeros(dtm.shape,bool)
with zipfile.ZipFile(base/'MONTANAIA-EXPANDED-SOURCE-QA.zip') as z:
 q=np.load(io.BytesIO(z.read('coverage.npz')));upper=q['upper'];valid=q['valid'];safe=q['safe_cells'];xmin,zmin,xmax,zmax=q['world_bounds']
 ii=np.flatnonzero((X>=xmin+2)&(X<=xmax-2));jj=np.flatnonzero((Z>=zmin+2)&(Z<=zmax-2));si=(X[ii]-xmin).astype(int);sj=(Z[jj]-zmin).astype(int)
 # Erode original source conservative cells by 2m. Original source upper
 # raster not exact runtime decimated mesh; validate all proposed seats later.
 es=nd.binary_erosion(safe,iterations=2)
 v=es[np.ix_(sj,si)] & valid[np.ix_(sj*4,si*4)];rr=dtm[np.ix_(jj,ii)];rr[v]=upper[np.ix_(sj*4,si*4)][v]+1100.;dtm[np.ix_(jj,ii)]=rr;source[np.ix_(jj,ii)]=v
# Terrain gradient, natural convergent D8 path network.
gy,gx=np.gradient(dtm,step);slope=np.sqrt(gx*gx+gy*gy);rough=np.abs(dtm-nd.gaussian_filter(dtm,.9))
dest=np.full(dtm.shape,-1,np.int32);best=np.zeros(dtm.shape,np.float32)
# Inspect all directions, select steepest real downhill neighbor; pits remain pits.
flat_index=np.arange(n*n,dtype=np.int32).reshape(n,n)
for dz,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
 ya=slice(max(0,-dz),min(n,n-dz));xa=slice(max(0,-dx),min(n,n-dx));yb=slice(max(0,dz),min(n,n+dz));xb=slice(max(0,dx),min(n,n+dx))
 drop=(dtm[ya,xa]-dtm[yb,xb])/(step*np.hypot(dx,dz));good=drop>best[ya,xa]
 best[ya,xa][good]=drop[good];dest[ya,xa][good]=flat_index[yb,xb][good]
order=np.argsort(dtm.ravel())[::-1];acc=np.ones(n*n,np.int32);destflat=dest.ravel()
for k in order:
 m=destflat[k]
 if m>=0:acc[m]+=acc[k]
flow=acc.reshape(n,n)*step*step
corr=flow>=256
dist=nd.distance_transform_edt(~corr)*step
near_flow=nd.maximum_filter(flow,size=9)
# Real flatter shelves immediately downstream from steeper terrain patches.
steeper_near=nd.maximum_filter(slope,size=9)
shelf=np.maximum(steeper_near-slope,0)
hab=np.array(Image.open(base/'habitat/habitat-classes-2m.tif'))
# World physical origin is 20m inside same 2.6km source grid. Map sample geometry
# pixels to habitat role cells at exact origin, sample nearest (2m derived spacing).
hab=hab[np.minimum(np.arange(n)+10,1299)[:,None],np.minimum(np.arange(n)+10,1299)[None,:]]
hmanifest=json.loads((base/'habitat/HABITAT-MANIFEST.json').read_text());role_by_id={v['id']:v['role'] for v in hmanifest['classes'].values()}
seat_line=next(l for l in (base/'native-proof/candidate-headless.log').read_text().splitlines() if l.startswith('MONTANAIA TARGET DECK '))
deck=json.loads(seat_line.split('DECK ',1)[1]);existing=[]
for k,v in dict(deck['inside'],**deck['outside']).items():
 q=list(map(float,re.findall(r'[-\d.]+',v['site'])));existing.append((q[0],q[1]))
existing=np.array(existing)
Zg,Xg=np.meshgrid(Z,X,indexing='ij')
dist_existing=np.full(dtm.shape,1e9,np.float32)
for x,z in existing:dist_existing=np.minimum(dist_existing,np.hypot(Xg-x,Zg-z))
rad=np.hypot(Xg+12,Zg);ang=np.mod(np.arctan2(Xg+12,-Zg),2*np.pi);sector=np.floor(ang/(2*np.pi/8)).astype(int)
safe=(slope<.58)&(rough<.28)&(dist<=10)&(near_flow>=256)&(shelf>.12)&(dist_existing>=13)&(rad>=35)&(rad<2350)
safe[:10]=False;safe[-10:]=False;safe[:,:10]=False;safe[:,-10:]=False
# Terrain-first score: catchment concentration, slope transition, source-supported
# flatter shelf and verified mapped habitat. No actual tire paths used.
score=np.log1p(near_flow)*(.6+np.clip(shelf,0,1.3)) + np.clip(1.-dist/14,0,1) + (hab>0)*.35 + source*.45
score[~safe]=-np.inf
rings=[35,120,240,420,650,950,1350,1850,2350]
chosen=[]
for lo,hi in zip(rings[:-1],rings[1:]):
 for s in range(8):
  valid=safe&(sector==s)&(rad>=lo)&(rad<hi)
  # 2 per sector/range, on naturally convergent terrain and spread apart.
  for rep in range(2 if lo>=120 else 1):
   vals=np.where(valid,score,-np.inf);iy,ix=np.unravel_index(vals.argmax(),vals.shape)
   if not np.isfinite(vals[iy,ix]):break
   x,z=float(X[ix]),float(Z[iy]);role=role_by_id.get(int(hab[iy,ix]),"unassigned")
   chosen.append({'x':x,'z':z,'source_y_absolute':float(dtm[iy,ix]),'source_upper_scan_sample':bool(source[iy,ix]),'sector':s,'radial_band_m':[lo,hi],'slope':float(slope[iy,ix]),'local_roughness_m':float(rough[iy,ix]),'flow_catchment_m2':int(near_flow[iy,ix]),'corridor_distance_m':float(dist[iy,ix]),'habitat_role':role,'score':float(vals[iy,ix])})
   close=(Xg-x)**2+(Zg-z)**2<32**2;score[close]=-np.inf;valid[close]=False
# Assign diverse fixed props by habitat context (not placement replay).
catalog={
 'limestone_cliff':['climbing_rope','climbing_crashpad','alpine_sawhorse','rock_hammer_case'],
 'scree':['stone_cairn','limestone_sample_rack','rock_sampling_sieve','wheel_chocks','climber_helmet'],
 'dwarf_pine_scrub':['mountain_packframe','climbing_rope','rescue_sled','cable_reel','alpine_sawhorse'],
 'conifer_forest':['log_bundle','woodcut_sawbuck','waymarker','trail_bin','park_bench'],
 'beech_mixed_forest':['woodland_stile','log_bundle','picnic_table','camping_chair','rucksack'],
 'alpine_grass':['climbing_crashpad','rescue_sled','mountain_packframe','mountain_bivouac'],
 'meadow':['picnic_table','park_bench','alpine_stove_case','rescue_sled'],
 'stream_gravel':['stone_cairn','rock_sampling_sieve','limestone_sample_rack'],
 'unassigned':['climbing_rope','climbing_crashpad','rescue_sled','stone_cairn']}
for i,r in enumerate(chosen):
 opts=catalog[r['habitat_role']];r['catalog_id']=opts[(i*7+r['sector'])%len(opts)];r['proposed_target_id']=f"B2-SITE-{70+i:02d}";r['runtime_validation_required']=True
m={'source_dtm_sha256':hashlib.sha256(raw).hexdigest(),'source_upper_scan_overlay':'actual original source sampled upper grid, exact runtime collision validation still required','world_origin_xz':[x0,z0],'grid_m':step,'existing_targets':len(existing),'new_proposals':len(chosen),'min_existing_separation_m':13,'min_new_spacing_m':32,'algorithm':'Authentic terrain D8 downhill convergence from all terrain cells, moderate stable slope shelves, broad radial sectors and distance ranges. No game trajectories used. Existing deck unchanged. Habitat source contextual prop choice.', 'proposals':chosen}
(p/'MONTANAIA-NATURAL-SHELF-PROPOSALS.json').write_text(json.dumps(m,indent=2,sort_keys=True)+'\n')
print('proposed',len(chosen),'source scan',sum(r['source_upper_scan_sample'] for r in chosen),'roles',dict((x,sum(r['habitat_role']==x for r in chosen)) for x in set(r['habitat_role'] for r in chosen)),'diverse models',len(set(r['catalog_id'] for r in chosen)))
# actual topographic source-only diagnostic, not game screenshot / exact route.
lo,hi=np.quantile(dtm,[.02,.98]);h=np.clip((dtm-lo)/(hi-lo),0,1);rgb=np.stack([.12+.40*h,.17+.37*h,.20+.34*h],-1);rgb[corr]=[.20,.42,.49];img=Image.fromarray(np.rint(rgb*255).astype(np.uint8)).resize((1000,1000),Image.Resampling.BILINEAR);o=Image.new('RGB',(1400,1120),'#101923');o.paste(img,(20,90));d=ImageDraw.Draw(o)
f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',26);s=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',20)
d.text((20,10),'MONTANAIA • NATURAL TERRAIN SHELF TARGET PROPOSALS',font=f,fill='white');d.text((20,48),'Source-only actual terrain morphology; generic downhill convergence, NOT actual tire routes or gameplay results',font=s,fill='#bec8d2')
def pt(x,z):return 20+(x-x0)/2560*1000,90+(z-z0)/2560*1000
for x,z in existing:
 a,b=pt(x,z);d.ellipse((a-5,b-5,a+5,b+5),outline='#ffcf80',width=2)
for r in chosen:
 a,b=pt(r['x'],r['z']);d.ellipse((a-4,b-4,a+4,b+4),fill='#6de7b7')
a,b=pt(-12,0);d.ellipse((a-7,b-7,a+7,b+7),fill='#fa5570')
d.text((1040,100),f'{len(existing)} existing authored targets',font=s,fill='#ffcf80');d.text((1040,144),f'{len(chosen)} new physical proposals',font=s,fill='#6de7b7');d.text((1040,188),'Actual launch',font=s,fill='#fa5570');d.text((1040,232),'Natural downhill convergence',font=s,fill='#75c0cc');d.text((1040,300),'Spread over eight sectors',font=s,fill='white');d.text((1040,342),'At least 32m between new sites',font=s,fill='white');d.text((1040,384),'At least 13m from old targets',font=s,fill='white')
o.save(p/'MONTANAIA-NATURAL-SHELF-PROPOSALS.jpg',quality=94)
