#!/usr/bin/env python3
"""Review-only confidence and material mask from actual pinned 4m source.
No deleting/smoothing source, no new terrain, no absolute datum or observed cover.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree
from osgeo import gdal
from pyproj import Transformer
from pack_everest_relative_review import SOURCE_SHA,BASE_SHA,MANIFEST_SHA,KEYS,N
ORIGINAL_PACK_SHA='4ff10943951372044e6a702f017ceca40374bbce9975e2e1dd18ac4442717a62'
QUALITY_AUDIT_SHA='494b1ac3eb81fefbdc106cbae1fa700a18f446be1c490f8e06c9261ab3be591b'
COUNT=N*N

def digest(b):return hashlib.sha256(b).hexdigest()
def taper(d):
 t=np.clip((d-7.5)/30.,0,1);return t*t*(3-2*t)
def native_flags(source,m):
 ds=gdal.Open(str(source));gt=ds.GetGeoTransform();left,top=3705,866;width,height=1388,1923;b=ds.GetRasterBand(1);raw=b.ReadAsArray(left,top,width,height);valid=np.isfinite(raw)&(raw!=-9999)&(raw>0)&(raw<12000)&(b.GetMaskBand().ReadAsArray(left,top,width,height)!=0);c=raw[1:-1,1:-1];ns=[raw[:-2,:-2],raw[:-2,1:-1],raw[:-2,2:],raw[1:-1,:-2],raw[1:-1,2:],raw[2:,:-2],raw[2:,1:-1],raw[2:,2:]];core=valid[1:-1,1:-1].copy()
 for n in [valid[:-2,:-2],valid[:-2,1:-1],valid[:-2,2:],valid[1:-1,:-2],valid[1:-1,2:],valid[2:,:-2],valid[2:,1:-1],valid[2:,2:]]:core &= n
 pair=np.stack([(ns[0]+ns[7])*.5-c,(ns[1]+ns[6])*.5-c,(ns[2]+ns[5])*.5-c,(ns[3]+ns[4])*.5-c]);sus=core&(np.all(pair>0,0)|np.all(pair<0,0))&((c>np.maximum.reduce(ns))|(c<np.minimum.reduce(ns)))&(np.min(abs(pair),0)>8.)
 y,x=np.where(sus);e=gt[0]+(x+left+1+.5)*4.;n=gt[3]-(y+top+1+.5)*4.;lo,la=Transformer.from_crs(32645,4326,always_xy=True).transform(e,n);lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];X=(lo-lon)*mx;Z=(lat-la)*mz;stage=(X>=-3840)&(X<=3840)&(Z>=-1920)&(Z<=5760);assert int(stage.sum())==66;return np.stack([e[stage],n[stage]],axis=1)
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('stage_manifest',type=Path);p.add_argument('original_pack',type=Path);p.add_argument('quality_audit',type=Path);p.add_argument('output',type=Path);a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
 assert digest(a.source.read_bytes())==SOURCE_SHA and digest(a.stage_manifest.read_bytes())==MANIFEST_SHA and digest(a.quality_audit.read_bytes())==QUALITY_AUDIT_SHA;mp=a.original_pack/'relative-review-manifest.json';assert digest(mp.read_bytes())==ORIGINAL_PACK_SHA;old=json.loads(mp.read_text());m=json.loads(a.stage_manifest.read_text());lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];flags=native_flags(a.source,m);tree=cKDTree(flags);tx=Transformer.from_crs(4326,32645,always_xy=True)
 report={'schema':'tire-chaos-everest-uncertainty-material-review-v1','source_sha256':SOURCE_SHA,'old_resource_sha256':BASE_SHA,'stage_manifest_sha256':MANIFEST_SHA,'original_relative_pack_sha256':ORIGINAL_PACK_SHA,'quality_audit_sha256':QUALITY_AUDIT_SHA,'source_doi':'10.5281/zenodo.6979691','source_license':'CC BY 4.0','source_native_spacing_m':4,'local_spacing_m':5,'dimension':N,'vertical_datum':'unresolved: relative relief only','spectral_material':'artistic existing source PBR only; no observed cover/chroma','native_diagnostic_centers':66,'uncertainty_radius_m':12,'inward_guard_m':7.5,'inward_taper_m':30,'encoding':'int16le measured cm then int16le uncertainty cm then three uint8 arrays original qualified, quality qualified, material weight (0..255), row-major','tiles':{}}
 for name,(kx,kz) in KEYS.items():
  raw=(a.original_pack/(name+'.bin')).read_bytes();assert digest(raw)==old['tiles'][name]['sha256'];cm=np.frombuffer(raw,dtype='<i2',count=COUNT).reshape(N,N);q=np.frombuffer(raw,dtype='u1',offset=COUNT*2).reshape(N,N).astype(bool)
  X,Z=np.meshgrid(-3840+kx*960+np.arange(N)*5.,-1920+kz*960+np.arange(N)*5.);e,n=tx.transform(lon+X/mx,lat-Z/mz);d=tree.query(np.stack([e.ravel(),n.ravel()],axis=1))[0].reshape(N,N);safe=d>12.;qual=q&safe
  confidence=taper(d-12.);quality=np.rint(cm.astype(float)*confidence).astype('<i2');assert not np.any(quality[~qual]);assert np.array_equal(quality[d>=49.5],cm[d>=49.5]);assert np.max(abs(quality.astype(float)/100.-cm.astype(float)/100.*confidence))<=.005000001;assert not np.any(quality[::6,::6]);assert not np.any(quality[0]) and not np.any(quality[-1]) and not np.any(quality[:,0]) and not np.any(quality[:,-1]);
  # Material gate is independent of geometry value: no artistic changes on
  # invalid/uncertain/border/void-facing triangles. Padded tile boundary old.
  artdist=distance_transform_edt(np.pad(qual,1,constant_values=False))[1:-1,1:-1]*5.;art=np.rint(taper(artdist)*255.).astype('u1');assert not np.any(art[~qual]);assert not np.any(art[0]) and not np.any(art[-1]) and not np.any(art[:,0]) and not np.any(art[:,-1]);
  for v,k in [(qual[:-1,:-1]&qual[:-1,1:]&qual[1:,:-1],(quality[:-1,:-1]!=0)|(quality[:-1,1:]!=0)|(quality[1:,:-1]!=0)|(art[:-1,:-1]!=0)|(art[:-1,1:]!=0)|(art[1:,:-1]!=0)),(qual[:-1,1:]&qual[1:,:-1]&qual[1:,1:],(quality[:-1,1:]!=0)|(quality[1:,:-1]!=0)|(quality[1:,1:]!=0)|(art[:-1,1:]!=0)|(art[1:,:-1]!=0)|(art[1:,1:]!=0))]:assert not np.any(k&~v)
  if name=='uncovered':assert not np.any(q) and not np.any(qual) and not np.any(cm) and not np.any(quality) and not np.any(art)
  payload=cm.tobytes()+quality.tobytes()+q.astype('u1').tobytes()+qual.astype('u1').tobytes()+art.tobytes();(a.output/(name+'.bin')).write_bytes(payload)
  report['tiles'][name]={'key':[kx,kz],'bytes':len(payload),'sha256':digest(payload),'original_qualified_posts':int(q.sum()),'quality_qualified_posts':int(qual.sum()),'diagnostic_uncertain_posts_removed':int((q&~qual).sum()),'geometry_changed_vs_measured_posts':int((quality!=cm).sum()),'measured_modified_posts':int(np.count_nonzero(cm)),'quality_modified_posts':int(np.count_nonzero(quality)),'max_uncertainty_relative_delta_cm':int(np.max(np.abs(quality.astype(int)-cm.astype(int)))),'material_active_posts':int(np.count_nonzero(art))}
 s=json.dumps(report,indent=2,sort_keys=True)+'\n';(a.output/'uncertainty-review-manifest.json').write_text(s);print(s);print('MANIFEST_SHA256',digest(s.encode()))
if __name__=='__main__':main()
