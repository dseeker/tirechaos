"""Reproducible exact-survey minimax-free diagonal selection by minimum squared residual.
No vertices, heights, collision data or source geometry are modified.
"""
import tarfile,zlib,numpy as np,hashlib,json,pathlib
p=pathlib.Path(__file__).parent
with tarfile.open(p.parent/'verified-runtime-v2.tar.gz') as t:
 raw=zlib.decompress(t.extractfile('godot/assets/elevation/dolomite_montanaia/montanaia_1m_f32.bin').read())
sha=hashlib.sha256(raw).hexdigest();assert sha=='cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8'
a=np.frombuffer(raw,'<f4').reshape(2601,2601)[20:2581,20:2581]
def stats(r):return {'p95':float(np.quantile(r,.95)),'p99':float(np.quantile(r,.99)),'rmse':float(np.sqrt(np.mean(r*r))),'posts_gt_5m':int((r>5).sum())}
data=b'';meta={}
for step in [4,2]:
 n=2560//step;idx=np.arange(n)*step
 A=a[np.ix_(idx,idx)];B=a[np.ix_(idx,idx+step)];C=a[np.ix_(idx+step,idx)];D=a[np.ix_(idx+step,idx+step)]
 e1=np.zeros((n,n));e2=np.zeros((n,n));r1=[];r2=[]
 # Boundary samples are equivalent between diagonals. Evaluate all in-cell 1m
 # posts with same fixed diagonal equation as existing RegionalTerrainStream.
 for y in range(step):
  for x in range(step):
   u=x/step;v=y/step;actual=a[np.ix_(idx+y,idx+x)]
   t1=A+(B-A)*u+(C-A)*v if u+v<=1 else D+(C-D)*(1-u)+(B-D)*(1-v)
   t2=A+(B-A)*(u-v)+(D-A)*v if u>=v else A+(C-A)*(v-u)+(D-A)*u
   z1=np.abs(t1-actual);z2=np.abs(t2-actual);e1+=z1*z1;e2+=z2*z2;r1.append(z1);r2.append(z2)
 choose=e2<e1
 a1=np.stack(r1);a2=np.where(choose[None,:,:],np.stack(r2),a1)
 packed=np.packbits(choose.ravel(),bitorder='little').tobytes()
 assert np.array_equal(np.unpackbits(np.frombuffer(packed,np.uint8),bitorder='little')[:choose.size],choose.ravel())
 meta[str(step)]={'cells_x_z':n,'byte_offset':len(data),'byte_length':len(packed),'changed_cells':int(choose.sum()),'total_cells':choose.size,'fixed_diagonal':stats(a1),'optimal_measured_diagonal':stats(a2)}
 data+=packed
assert len(data)==256000
chunks=[]
for i in range(4):
 d=data[i*64000:(i+1)*64000];name=f'measured-diagonal-{i}.bin';(p/name).write_bytes(d)
 chunks.append({'name':name,'sha256':hashlib.sha256(d).hexdigest(),'bytes':len(d)})
m={'source_decoded_sha256':sha,'world_origin_xz':[-1350,-447],'grid_extent_m':2560,'source_post_spacing_m':1,'bit_order':'little, z-major, x-fast; 0 fixed b–a+1, 1 opposite a–b+1','selection':'minimum sum squared interpolation error from exact in-cell 1m source survey posts, ties keep fixed diagonal','actual_vertices_changed':0,'new_triangles':0,'gameplay_colliders_changed':False,'packed_sha256':hashlib.sha256(data).hexdigest(),'packed_bytes':len(data),'chunks':chunks,'cells':meta}
(p/'MONTANAIA-DIAGONAL-MANIFEST.json').write_text(json.dumps(m,indent=2,sort_keys=True)+'\n')
print(json.dumps(m,indent=2))
