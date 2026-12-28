#!/usr/bin/env python3
"""Pack only pinned offline measured residual for isolated native Godot review.
Not a source elevation/orthophoto, physical terrain, or public export asset.
Source: E. Berthier, DOI 10.5281/zenodo.6979691, CC BY 4.0, modified relative relief.
"""
import argparse, hashlib, json
from pathlib import Path
import numpy as np

ARRAY_SHA='5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab'
SOURCE_SHA='33d2a79bcf2e20bb7bf502ac6abaa4f818ecaf4c737992d008d7a4ee6c5bec30'
BASE_SHA='84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2'
MANIFEST_SHA='81c669ff3c2556dcb4329b5ac5e0be9d8ba995956e5a26189e5ac1b0b9270c8f'
KEYS={'summit':(4,1),'southwest_summit':(3,2),'western_ridge':(0,3),'uncovered':(7,7)}
N=193

def digest(data): return hashlib.sha256(data).hexdigest()

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('pinned_npz',type=Path);p.add_argument('output',type=Path);a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
 assert digest(a.pinned_npz.read_bytes())==ARRAY_SHA,'exact audited and reproduced offline output required'
 data=np.load(a.pinned_npz,allow_pickle=False);origin=data['baseline_m'];candidate=data['candidate_m'];qual=data['qualified'];assert origin.shape==(1537,1537)
 # A selected isolated scenic tile adjoins old 30m scenery. Taper inward 30m
 # at all four tile edges; border remains exactly old even at 5m subposts.
 # This second taper is strictly a review seam, not a measured source claim.
 ij=np.arange(N);edge=np.minimum(ij,N-1-ij)*5.;d=np.minimum(edge[:,None],edge[None,:]);t=np.clip(d/30.,0,1);t=t*t*(3-2*t)
 report={'schema':'tire-chaos-everest-relative-review-v1','source_sha256':SOURCE_SHA,'relative_npz_sha256':ARRAY_SHA,'old_resource_sha256':BASE_SHA,'old_manifest_sha256':MANIFEST_SHA,'source_doi':'10.5281/zenodo.6979691','source_license':'CC BY 4.0','source_acquisition_date':'2017-03-23','source_native_spacing_m':4,'local_spacing_m':5,'tile_size_m':960,'dimension':N,'vertical_datum':'unresolved: relative relief only','encoding':'little-endian signed int16 cm then uint8 qualified per sample; row major','review_tile_edge_taper_m':30,'tiles':{}}
 for name,(x,z) in KEYS.items():
  sl=np.s_[z*192:z*192+N,x*192:x*192+N];raw=(candidate[sl].astype('f8')-origin[sl].astype('f8'))*t;q=qual[sl];cm=np.rint(raw*100.).astype('<i2');assert np.max(abs(raw-cm.astype(float)/100.))<=.005000001;assert not np.any(cm[~q]);assert not np.any(cm[::6,::6]);assert not np.any(cm[0]) and not np.any(cm[-1]) and not np.any(cm[:,0]) and not np.any(cm[:,-1]);
  # Any triangle touching unqualified data has all three residuals exact zero.
  for v,k in [(q[:-1,:-1]&q[:-1,1:]&q[1:,:-1],(cm[:-1,:-1]!=0)|(cm[:-1,1:]!=0)|(cm[1:,:-1]!=0)),(q[:-1,1:]&q[1:,:-1]&q[1:,1:],(cm[:-1,1:]!=0)|(cm[1:,:-1]!=0)|(cm[1:,1:]!=0))]:assert not np.any(k&~v)
  if name=='uncovered':assert not np.any(q) and not np.any(cm)
  payload=cm.tobytes()+q.astype('u1').tobytes();path=a.output/f'{name}.bin';path.write_bytes(payload)
  report['tiles'][name]={'key':[x,z],'bytes':len(payload),'sha256':digest(payload),'qualified_posts':int(q.sum()),'modified_posts':int(np.count_nonzero(cm)),'min_max_cm':[int(cm.min()),int(cm.max())]}
 manifest=json.dumps(report,indent=2,sort_keys=True)+'\n';(a.output/'relative-review-manifest.json').write_text(manifest);print(manifest);print('MANIFEST_SHA256',digest(manifest.encode()))
if __name__=='__main__':main()
