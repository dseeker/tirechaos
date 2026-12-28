#!/usr/bin/env python3
"""Offline measured relative-relief candidate, NOT a game terrain or source absolute heights.
Source: Etienne Berthier, Pléiades DEM of 23 March 2017, Khumbu region,
Nepal, DOI:10.5281/zenodo.6979691, CC BY 4.0. No imagery is used.
Output sampling 5 m in the existing tangent grid, retaining 30 m triangle
geometry exactly everywhere with no qualified observation. No physics/default.
Requires GDAL + numpy + scipy (system Python) and Pillow for evidence image.
"""
import argparse, hashlib, json, re
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt
from osgeo import gdal
from pyproj import Transformer
from PIL import Image, ImageDraw, ImageFont

SOURCE_SHA='33d2a79bcf2e20bb7bf502ac6abaa4f818ecaf4c737992d008d7a4ee6c5bec30'
SOURCE_MD5='44802a17c0272233d95e08188ca19488'
OLD_SHA='84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2'
MANIFEST_SHA='81c669ff3c2556dcb4329b5ac5e0be9d8ba995956e5a26189e5ac1b0b9270c8f'

def sha(p):
 return hashlib.sha256(p.read_bytes()).hexdigest()

def triangles(z,x,coarse,spacing=30.,origin=(-3840.,-1920.)):
 u=np.clip((x-origin[0])/spacing,0,coarse.shape[1]-1);v=np.clip((z-origin[1])/spacing,0,coarse.shape[0]-1)
 i=np.minimum(u.astype(int),coarse.shape[1]-2);j=np.minimum(v.astype(int),coarse.shape[0]-2);f=u-i;g=v-j
 a,b,c,d=coarse[j,i],coarse[j,i+1],coarse[j+1,i],coarse[j+1,i+1]
 t=f+g<=1
 return np.where(t,a+(b-a)*f+(c-a)*g,d+(c-d)*(1-f)+(b-d)*(1-g))

def sample(ds,x,z,m):
 lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];tr=Transformer.from_crs(4326,32645,always_xy=True)
 east,north=tr.transform(lon+x/mx,lat-z/mz);gt=ds.GetGeoTransform();c=(east-gt[0])/gt[1]-.5;r=(gt[3]-north)/(-gt[5])-.5
 i=np.floor(c).astype(int);j=np.floor(r).astype(int);f=c-i;g=r-j
 raw=ds.GetRasterBand(1).ReadAsArray();inside=(i>=0)&(j>=0)&(i+1<raw.shape[1])&(j+1<raw.shape[0]);i=np.clip(i,0,raw.shape[1]-2);j=np.clip(j,0,raw.shape[0]-2)
 a,b,cc,d=raw[j,i],raw[j,i+1],raw[j+1,i],raw[j+1,i+1];v=inside
 for k in (a,b,cc,d):v=v & np.isfinite(k) & (k>0)&(k<12000)&(k!=-9999)
 h=(a*(1-f)+b*f)*(1-g)+(cc*(1-f)+d*f)*g
 return np.where(v,h,np.nan),v

def pct(a):return float(np.mean(a)*100)
def q(a):return [float(t) for t in np.percentile(a,[0,1,25,50,75,90,95,99,100])]
def slope(h,step):
 dz,dx=np.gradient(h,step);return np.degrees(np.arctan(np.hypot(dx,dz)))
def facet_slopes(h,step):
 a,b,c,d=h[:-1,:-1],h[:-1,1:],h[1:,:-1],h[1:,1:]
 return np.degrees(np.arctan(np.hypot((b-a)/step,(c-a)/step))), np.degrees(np.arctan(np.hypot((d-c)/step,(d-b)/step)))

def face_masks(m):
 a,b,c,d=m[:-1,:-1],m[:-1,1:],m[1:,:-1],m[1:,1:]
 return a&b&c,b&c&d

def hillshade(h):
 dz,dx=np.gradient(h,5.);ns=np.sqrt(dx*dx+dz*dz+1.)
 # Same illumination and exposure for both observed geometries (NW light, 40 deg).
 light=(np.sin(np.radians(40.))+dx*np.cos(np.radians(40.))/np.sqrt(2)+dz*np.cos(np.radians(40.))/np.sqrt(2))/ns
 return np.clip(.20+.80*light,0,1)

def draw_map(a,lo,hi,title,mask=None,size=(500,500)):
 p=np.clip((a-lo)/(hi-lo),0,1);p=np.where(np.isfinite(p),p,0);rgb=np.stack([20+215*p,27+218*p,31+214*p],-1).astype('uint8')
 if mask is not None:rgb[~mask]=[56,38,47]
 im=Image.fromarray(rgb).resize(size,Image.Resampling.BILINEAR);dr=ImageDraw.Draw(im);dr.rectangle([0,0,size[0],26],fill=(13,16,19));dr.text((7,6),title,fill=(245,245,245));return im

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('baseline',type=Path);p.add_argument('manifest',type=Path);p.add_argument('output',type=Path);a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
 assert sha(a.source)==SOURCE_SHA and hashlib.md5(a.source.read_bytes()).hexdigest()==SOURCE_MD5,'exact published source bytes required'
 assert sha(a.baseline)==OLD_SHA,'original shipped 30m resource required'
 assert sha(a.manifest)==MANIFEST_SHA,'exact original coordinate-frame manifest required'
 m=json.loads(a.manifest.read_text());assert m['derived_resource_sha256']==OLD_SHA
 ds=gdal.Open(str(a.source));assert ds.GetSpatialRef().GetAuthorityCode(None)=='32645' and ds.GetGeoTransform()==(473954.,4.,0.,3101266.,0.,-4.) and ds.GetRasterBand(1).GetNoDataValue()==-9999
 old=np.fromstring(re.search(r'elevation_m = PackedFloat32Array\(([^)]*)\)',a.baseline.read_text()).group(1),sep=',').reshape(257,257)
 xs=np.arange(-3840,3840+1,5,dtype=float);zs=np.arange(-1920,5760+1,5,dtype=float);x,z=np.meshgrid(xs,zs)
 x30,z30=np.meshgrid(xs[::6],zs[::6]);h4,valid=sample(ds,x,z,m);h30,v30=sample(ds,x30,z30,m)
 base=triangles(z,x,old);source_low=triangles(z,x,h30);qualified=valid & np.isfinite(source_low)
 # Valid source required at all sampled points and conservative coarse interpolation controls.
 # Inward-only taper leaves unqualified terrain byte-identical to old geometry.
 dist=distance_transform_edt(qualified)*5.;w=np.clip((dist-7.5)/30.,0,1);w=w*w*(3-2*w)
 residual=np.where(qualified,h4-source_low,0.);candidate=base+w*residual
 assert np.array_equal(candidate[~qualified],base[~qualified]);assert np.array_equal(candidate[::6,::6],base[::6,::6])
 # Any triangle touching unqualified data is wholly unchanged. Inward-only taper
 # creates no modified triangle spanning a source void; no gap extrapolation.
 f0,f1=face_masks(qualified);modified=candidate!=base
 for valid_face,v in [(f0,modified[:-1,:-1]|modified[:-1,1:]|modified[1:,:-1]),(f1,modified[:-1,1:]|modified[1:,:-1]|modified[1:,1:])]:assert not np.any(v&~valid_face)
 # 5m divides 30m; every source-fallback subtriangle is coplanar to the exact old triangle.
 activated=w>0;core=w>=1.;cs=slope(candidate,5);bs=slope(base,5)
 # Exclude all gradient stencils near invalid cells; use only interior core.
 metric_core=core.copy();metric_core[1:,:]&=core[:-1,:];metric_core[:-1,:]&=core[1:,:];metric_core[:,1:]&=core[:,:-1];metric_core[:,:-1]&=core[:,1:]
 # Actual facets (not merely centered slopes) with 100% core-qualified vertices.
 f0,f1=face_masks(core);a0,a1=facet_slopes(base,5.);b0,b1=facet_slopes(candidate,5.)
 facet_old=np.concatenate((a0[f0],a1[f1]));facet_new=np.concatenate((b0[f0],b1[f1]))
 # Exact geometry arrays separate validity and measured residual from baseline, no inferred source fill.
 np.savez_compressed(a.output/'everest-relative-candidate.npz',x_m=xs,z_m=zs,baseline_m=base.astype('f4'),candidate_m=candidate.astype('f4'),source_valid=valid,qualified=qualified,weight=w.astype('f4'),source_raw_m=h4.astype('f4'),source_triangle_residual_m=residual.astype('f4'))
 # Export one representative 960m tile (real summit chunk) as explicit proper 5m triangles;
 # entire output remains offline and cannot replace game collision or default geometry.
 for label,kx,kz in [('summit',4,1),('southwest-summit',3,2)]:
  ix,iz=kx*192,kz*192;sl=np.s_[iz:iz+193,ix:ix+193];xx,zz=x[sl],z[sl]
  for arm,hh in [('old',base[sl]),('relative',candidate[sl])]:
   path=a.output/f'{label}-{arm}.obj'
   with path.open('w') as f:
    f.write('# OFFLINE candidate only; world x east/z south, y existing stage datum\n')
    for X,Y,Z in zip(xx.flat,hh.flat,zz.flat):f.write(f'v {X:.3f} {Y-5000:.5f} {Z:.3f}\n')
    for j in range(192):
     for i in range(192):
      k=j*193+i+1;f.write(f'f {k} {k+193} {k+1}\nf {k+1} {k+193} {k+194}\n')
 # Honest elevation/slope comparison and footprint board, not a game screenshot.
 board=Image.new('RGB',(1500,1036),(12,16,19));d=ImageDraw.Draw(board);d.text((12,8),'EVEREST / OFFLINE GEOMETRY EVIDENCE / SAME 7.68 km GAME COORDINATES / NO RUNTIME CHANGE',fill='white')
 for col,(arr,lo,hi,ttl,mask) in enumerate([(base,5000,8850,'GLO-30 / old geometry',None),(candidate,5000,8850,'5m local candidate / measured residual only',None),(w,0,1,'qualified weight (voids/edge fallback dark)',None),(bs,0,80,'old exact-triangle slope / degrees',None),(cs,0,80,'relative candidate slope / degrees',None),(candidate-base,-30,30,'candidate minus old / -30 to +30m',qualified)]):
  board.paste(draw_map(arr,lo,hi,ttl,mask),((col%3)*500,30+(col//3)*500))
 board.save(a.output/'everest-relative-audit-board.png')
 # Three fixed geographic tiles and identical lighting. These are geometry
 # hillshades, not screenshots, orthophotos, or visual acceptance.
 close=Image.new('RGB',(1200,1255),(13,16,19));d=ImageDraw.Draw(close);d.text((10,6),'MEASURED RELATIVE RELIEF / matched 960m tiles / identical NW directional hillshade',fill='white')
 for row,(name,kx,kz) in enumerate([('Summit 4,1',4,1),('Southwest summit 3,2',3,2),('Western ridge 0,3',0,3)]):
  sl=np.s_[kz*192:kz*192+193,kx*192:kx*192+193]
  for col,(arr,title) in enumerate([(hillshade(base[sl]),name+' / old'),(hillshade(candidate[sl]),name+' / relative'),(w[sl],name+' / qualified weight')]):
   close.paste(draw_map(arr,0,1,title,size=(400,400)),(col*400,30+row*405))
 close.save(a.output/'everest-relative-close-board.png')
 metrics={'source_sha256':SOURCE_SHA,'source_md5':SOURCE_MD5,'source_doi':'10.5281/zenodo.6979691','source_license':'CC BY 4.0','source_acquired_date':'2017-03-23','source_native_spacing_m':4,'candidate_local_spacing_m':5,'stage_extent_m':[7680,7680],'vertical_datum':'unresolved; relative detail only, no absolute source height used in candidate','candidate_valid_source_percent':pct(valid),'candidate_conservative_qualified_percent':pct(qualified),'candidate_activated_percent':pct(activated),'candidate_full_weight_percent':pct(core),'candidate_source_missing_percent':pct(~valid),'original_post_valid_percent':pct(v30),'source_center_summit_raw_m':float(h30[60,130]),'source_residual_interior_m_percentiles_0_1_25_50_75_90_95_99_100':q(residual[metric_core]),'old_core_slope_deg_percentiles':q(bs[metric_core]),'candidate_core_slope_deg_percentiles':q(cs[metric_core]),'old_core_gt60deg_percent':pct(bs[metric_core]>60),'actual_core_triangle_count':int(facet_old.size),'actual_old_gt60deg_facet_percent':pct(facet_old>60),'actual_new_gt60deg_facet_percent':pct(facet_new>60),'actual_old_gt70deg_facet_percent':pct(facet_old>70),'actual_new_gt70deg_facet_percent':pct(facet_new>70),'actual_old_facet_p99_deg':float(np.percentile(facet_old,99)),'actual_new_facet_p99_deg':float(np.percentile(facet_new,99)), 'triangles_touching_unqualified_source_unchanged':True,'candidate_core_gt60deg_percent':pct(cs[metric_core]>60),'old_core_gt70deg_percent':pct(bs[metric_core]>70),'candidate_core_gt70deg_percent':pct(cs[metric_core]>70),'all_original_30m_posts_unchanged':True,'unqualified_points_identical_to_baseline':True,'candidate_geometry_ready':False,'candidate_absolute_alignment_ready':False,'runtime_unchanged':True,'mesh_tile_triangle_count_each':192*192*2}
 for name,ar in [('NW',np.s_[:769,:769]),('NE',np.s_[:769,769:]),('SW',np.s_[769:,:769]),('SE',np.s_[769:,769:])]:metrics[f'{name}_activated_percent']=pct(activated[ar])
 (a.output/'relative-metrics.json').write_text(json.dumps(metrics,indent=2)+'\n');print(json.dumps(metrics,indent=2))
if __name__=='__main__':main()
