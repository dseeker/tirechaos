#!/usr/bin/env python3
"""Independent actual GLB decode, original source retained posts and seam proof."""
from pathlib import Path
import numpy as np,json,hashlib,struct
from collections import Counter
r=Path(__file__).resolve().parent
h=np.load(r/'actual-gorner-2021-DSM-200m.npy').astype(np.float64);out=[]
for p in sorted(r.glob('gorner-actual-open-ice-metric-lod-*.glb')):
 raw=p.read_bytes();magic,version,size=struct.unpack_from('<4sII',raw);assert magic==b'glTF' and version==2 and size==len(raw)
 m,jtyp=struct.unpack_from('<I4s',raw,12);assert jtyp==b'JSON';j=json.loads(raw[20:20+m]);o=20+m;bs,typ=struct.unpack_from('<I4s',raw,o);assert typ==b'BIN\0';base=o+8
 vals=[]
 for i,typ in enumerate(['<f4','<f4','<u4']):
  a=j['accessors'][i];b=j['bufferViews'][a['bufferView']];q=np.frombuffer(raw,typ,count=a['count']*(3 if i<2 else 1),offset=base+b['byteOffset']).reshape((-1,3));vals.append(q)
 v,n,f=vals;assert f.max()<len(v) and np.isfinite(v).all() and np.isfinite(n).all();assert (np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])[:,1]>0).all()
 x=v[:,0]*2;z=v[:,2]*2;measured=(x==np.round(x))&(z==np.round(z));ix=x[measured].astype(int);iz=z[measured].astype(int)
 actual=v[measured,1].astype(float)+2460;assert np.array_equal(actual,h[iz,ix])
 boundary=(x==0)|(x==399)|(z==0)|(z==399);b=v[boundary];order=np.lexsort((b[:,2],b[:,0]));digest=hashlib.sha256(np.asarray(b[order],dtype='<f4').tobytes()).hexdigest();assert len(b)==1596
 edges=Counter(tuple(sorted((int(a),int(b)))) for row in f for a,b in zip(row,np.roll(row,-1)));assert set(edges.values())=={1,2} and sum(v==1 for v in edges.values())==1596
 out.append({'name':p.name,'actual_glb_sha256':hashlib.sha256(raw).hexdigest(),'actual_metric_measured_vertex_count':int(measured.sum()),'actual_measured_height_exact':True,'actual_source_boundary_count':len(b),'actual_source_boundary_sha256':digest,'actual_open_surface_edges_valid':True,'normal_length_max_abs_error':float(np.max(np.abs(np.linalg.norm(n,axis=1)-1))), 'actual_mesh_size_m':(v.max(0)-v.min(0)).tolist()})
assert len(out)==2 and len({q['actual_source_boundary_sha256'] for q in out})==1
(r/'INDEPENDENT-ACTUAL-METRIC-OPEN-PATCH-VERIFICATION.json').write_text(json.dumps(out,indent=2,sort_keys=True)+'\n');print(json.dumps(out,indent=2))
