"""Measure runtime 1m survey posts against current triangle diagonal; choose bounded exact-source visual tessellation."""
import tarfile,zlib,numpy as np,hashlib,json,pathlib
p=pathlib.Path(__file__).parent
with tarfile.open(p.parent/'verified-runtime-v2.tar.gz') as t:
 b=t.extractfile('godot/assets/elevation/dolomite_montanaia/montanaia_1m_f32.bin').read()
d=zlib.decompress(b);sha=hashlib.sha256(d).hexdigest();assert sha=='cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8'
a=np.frombuffer(d,'<f4').reshape(2601,2601)[20:2581,20:2581]
def residual(step):
 x=np.arange(2561);k=np.minimum(x//step,2560//step-1)*step;f=(x-k)/step
 A=a[np.ix_(k,k)];B=a[np.ix_(k,k+step)];C=a[np.ix_(k+step,k)];D=a[np.ix_(k+step,k+step)]
 u=f[None,:];v=f[:,None]
 t=np.where(u+v<=1,A+(B-A)*u+(C-A)*v,D+(C-D)*(1-u)+(B-D)*(1-v))
 return np.abs(t-a)
r4=residual(4);r2=residual(2);r1=np.zeros_like(r4)
def stats(r):return {'p95':float(np.quantile(r,.95)),'p99':float(np.quantile(r,.99)),'max':float(r.max()),'posts_gt_1m':int((r>1).sum()),'posts_gt_2m':int((r>2).sum()),'posts_gt_5m':int((r>5).sum())}
rows=[]
for j in range(16):
 for i in range(16):
  sl=np.s_[j*160:(j+1)*160+1,i*160:(i+1)*160+1]
  rows.append({'tile_x':i,'tile_z':j,'p95_4m':float(np.quantile(r4[sl],.95)),'p95_2m':float(np.quantile(r2[sl],.95)),'max_4m':float(r4[sl].max()),'max_2m':float(r2[sl].max()),'spacing_m':4})
# Preserve 4m on outer apron-border tiles to match existing scenic ring edge.
interior=[x for x in rows if 0<x['tile_x']<15 and 0<x['tile_z']<15]
ones=sorted(interior,key=lambda r:(-r['p95_2m'],-r['max_2m'],r['tile_z'],r['tile_x']))[:16]
for x in ones:x['spacing_m']=1
twos=sorted([x for x in interior if x['spacing_m']==4],key=lambda r:(-r['p95_4m'],-r['max_4m'],r['tile_z'],r['tile_x']))[:128]
for x in twos:x['spacing_m']=2
rr=r4.copy()
for x in rows:
 # Conservative shared-border error: use maximum neighboring residual at tile edges.
 i=x['tile_x'];j=x['tile_z'];sl=np.s_[j*160+1:(j+1)*160,i*160+1:(i+1)*160]
 rr[sl]={1:r1,2:r2,4:r4}[x['spacing_m']][sl]
tri=sum(2*(160//x['spacing_m'])**2 for x in rows)
m={'source_decoded_sha256':sha,'source_grid_spacing_m':1,'physical_grid':2560,'tile_m':160,'grid_origin_world':[-1350,-447],'triangle_diagonal':'same as RegionalTerrainStream indices','policy':'16 worst interior 2m P95 tiles to exact 1m, 128 remaining worst interior 4m P95 to exact 2m, all outer tiles stay 4m; no invented terrain','uncropped_triangle_budget':tri,'baseline_triangles':256*2*40*40,'same_physical_colliders':True,'baseline_4m':stats(r4),'all_2m':stats(r2),'adaptive_conservative_edges':stats(rr),'tiles':rows}
(p/'MONTANAIA-LOD-MANIFEST.json').write_text(json.dumps(m,indent=2,sort_keys=True)+'\n')
print(json.dumps({k:v for k,v in m.items() if k!='tiles'},indent=2))
