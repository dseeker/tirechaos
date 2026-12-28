#!/usr/bin/env python3
"""Source-only projected-error feasibility for EVERY 960m tile camera anchor.
No frustum, device benchmark, dynamic renderer or silhouette proof claims.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from audit_everest_global_lod import C,G,COUNT,cellreduce,residual_grid,topo_policy
PACK='2cd19fba60d1bb10031f0efa6c23f0bbeb4833620a2cdbc84907feeb1d3dfb12'
MANIFEST='1b4b42fff8a0284dd1b61ac05b8cb3af5fe72c054027b0e7dd05257d4336fde6'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('source_pack',type=Path);p.add_argument('source_manifest',type=Path);p.add_argument('out',type=Path);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True);assert sha(a.source_pack)==PACK and sha(a.source_manifest)==MANIFEST
 b=a.source_pack.read_bytes();assert len(b)==COUNT*3+C*C;cm=np.frombuffer(b,dtype='<i2',count=COUNT).reshape(G,G);q=np.frombuffer(b,dtype='u1',offset=COUNT*2,count=COUNT).reshape(G,G).astype(bool)
 e30=cellreduce(np.abs(cm.astype(float)),'max');e15=cellreduce(np.abs(cm-residual_grid(cm,3)),'max');e30=np.ceil(e30).astype('<u2');e15=np.ceil(e15).astype('<u2');active=e30>0;full=cellreduce(q,'all');mixed=active&~full
 packed=e30.tobytes()+e15.tobytes()+active.astype('u1').tobytes()+mixed.astype('u1').tobytes();path=a.out/'global-lod-error-fields.bin';path.write_bytes(packed)
 x,z=np.meshgrid(np.arange(C)*30.+15.,np.arange(C)*30.+15.);fov=37.8492851257324;target_px=1.5;factor=1.5;near=150.;result={'schema':'tire-chaos-everest-lod-screen-feasibility-v1','source_pack_sha256':PACK,'source_manifest_sha256':MANIFEST,'error_field_sha256':sha(path),'error_field_bytes':len(packed),'encoding':'256x256 uint16le ceil cm 30m error; uint16le ceil cm 15m error; uint8 active; uint8 mixed active; row-major','method':'Every 960m tile-center horizontal anchor; all 65,536 cells considered regardless of frustum, no height assumption; min horizontal box distance lower than Euclidean; illustrative projection heuristic and extra 1.5 margin, not camera/GPU/silhouette proof','fov_vertical_deg':fov,'target_pixel_estimate':target_px,'projection_margin':factor,'force_measured5m_within_horizontal_m':near,'results':{}}
 for h in (540,1080,2160):
  f=h/(2*math.tan(math.radians(fov)/2));w=[]
  for tz in range(8):
   for tx in range(8):
    ax=tx*960+480.;az=tz*960+480.;d=np.hypot(np.maximum(abs(x-ax)-15.,0),np.maximum(abs(z-az)-15.,0));cutoff=(target_px*d/(f*factor))*100/2
    lod=np.ones((C,C),dtype=np.int16);lod[(e15<=cutoff)&full]=3;lod[(e30<=cutoff)&full]=6;lod[~active]=6;lod[active&(d<near)]=1;assert np.all(lod[mixed]==1)
    t=topo_policy(lod,proof=False);w.append({'anchor':[tx,tz],'triangles':t['triangles'],'payload_upper_bound_bytes':t['mesh_payload_upper_bound_bytes'],'cell_counts_30m_15m_5m':t['cell_counts_30m_15m_5m']})
  tri=[v['triangles'] for v in w];mem=[v['payload_upper_bound_bytes'] for v in w];result['results'][str(h)]={'focal_px':f,'triangle_min_median_max':[int(min(tri)),int(np.median(tri)),int(max(tri))],'payload_upper_bytes_min_median_max':[int(min(mem)),int(np.median(mem)),int(max(mem))],'all_64_camera_anchors':w}
 mp=a.out/'screen-budget-audit.json';mp.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n');print({k:{kk:vv for kk,vv in v.items() if kk!='all_64_camera_anchors'} for k,v in result['results'].items()});print('error field',sha(path),len(packed));print('manifest',sha(mp))
if __name__=='__main__':main()
