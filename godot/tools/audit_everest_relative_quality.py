#!/usr/bin/env python3
"""Read-only measured source confidence and existing material diagnostics.
No outlier deletion, gap fill, absolute mapping, material or physics edits.
Geometry flags are candidates for inspection, not proof of bad stereo.
"""
import argparse,hashlib,json,re
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt,label,maximum_filter
from osgeo import gdal
from pyproj import Transformer
from PIL import Image
from build_everest_relative_relief import SOURCE_SHA,OLD_SHA,MANIFEST_SHA,triangles
ARRAY_SHA='5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab'

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def percent(a):return float(np.mean(a)*100) if a.size else 0.
def perc(a):return [float(x) for x in np.percentile(a,[0,1,25,50,75,95,99,100])]
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def hsh(x,z):
 # CPU approximation of existing GLSL hash; no GPU exact pixel claim.
 x=np.asarray(x,dtype='f4');z=np.asarray(z,dtype='f4');a=(x*.1031)%1;b=(z*.1031)%1;c=a.copy();d=a*(b+33.33)+b*(c+33.33)+c*(a+33.33);return ((a+d+b+d)*(c+d))%1

def noise(x,z):
 i=np.floor(x);j=np.floor(z);f=x-i;g=z-j;f=f*f*(3-2*f);g=g*g*(3-2*g)
 return (hsh(i,j)*(1-f)+hsh(i+1,j)*f)*(1-g)+(hsh(i,j+1)*(1-f)+hsh(i+1,j+1)*f)*g

def old_shape(old):
 p=np.pad(old,1,mode='edge');a=p[1:-1,:-2];b=p[1:-1,2:];c=p[:-2,1:-1];d=p[2:,1:-1];axial=(a+b+c+d)*.25-old;diagonal=(p[:-2,:-2]+p[:-2,2:]+p[2:,:-2]+p[2:,2:])*.25-old
 return [np.clip(.5+(axial*.75+diagonal*.25)/48,0,1),np.clip((abs(axial)+abs(diagonal)*.35+abs((a+b)-(c+d))*.12)/25,0,1),np.clip((np.maximum.reduce([a,b,c,d])-np.minimum.reduce([a,b,c,d]))/95,0,1)]
def role_prior(h,x,z,shape):
 dz,dx=np.gradient(h,5.);ns=np.sqrt(dx*dx+dz*dz+1.);nx=-dx/ns;ny=1/ns;nz=-dz/ns;slope=1-ny
 broad=noise(x/180,z/180);weather=noise(x/43+13.2,z/43+7.4);regional=.64*broad+.36*weather
 valley=smooth(.48,.77,shape[0]);ridge=1-smooth(.22,.51,shape[0]);rough=smooth(.12,.70,shape[1]);steep=smooth(.075,.40,slope);wind=smooth(.03,.59,(nx*(-.82)+nz*.57)/np.hypot(.82,.57));moraine=1-smooth(5550,6350,h);sunward=smooth(.04,.64,(nx*(-.43)+nz*.59)/np.hypot(.43,.59))
 exposed=np.clip(steep*(.71+.28*regional)+ridge*smooth(.035,.22,slope)*.21+wind*rough*.14+moraine*(.30+.24*(1-valley))+sunward*steep*.09-valley*(1-steep)*.12,0,.97)
 return exposed

def main():
 pa=argparse.ArgumentParser(description=__doc__);pa.add_argument('source',type=Path);pa.add_argument('candidate_npz',type=Path);pa.add_argument('original_tres',type=Path);pa.add_argument('manifest',type=Path);pa.add_argument('output',type=Path);pa.add_argument('--terrain-assets',type=Path);a=pa.parse_args()
 assert sha(a.source)==SOURCE_SHA and sha(a.candidate_npz)==ARRAY_SHA and sha(a.original_tres)==OLD_SHA and sha(a.manifest)==MANIFEST_SHA
 m=json.loads(a.manifest.read_text());lat,lon=m['center_lat_lon'];mx,mz=m['meters_per_degree_lon_lat'];to_local=Transformer.from_crs(32645,4326,always_xy=True);to_utm=Transformer.from_crs(4326,32645,always_xy=True)
 ds=gdal.Open(str(a.source));gt=ds.GetGeoTransform();left,top=3705,866;width,height=1388,1923
 b=ds.GetRasterBand(1);raw=b.ReadAsArray(left,top,width,height).astype('f4');valid=np.isfinite(raw)&(raw!=-9999)&(raw>0)&(raw<12000)&(b.GetMaskBand().ReadAsArray(left,top,width,height)!=0)
 yy,xx=np.meshgrid(np.arange(top,top+height),np.arange(left,left+width),indexing='ij');E=gt[0]+(xx+.5)*4.;N=gt[3]-(yy+.5)*4.;LON,LAT=to_local.transform(E,N);wx=(LON-lon)*mx;wz=(lat-LAT)*mz;stage=(wx>=-3840)&(wx<=3840)&(wz>=-1920)&(wz<=5760);mask=valid&stage
 # Symmetric opposite pairs cancel a local plane. A real narrow ridge can
 # still be an extremum; diagnostic only, never automatic deletion.
 center=raw[1:-1,1:-1];neighbors=[raw[:-2,:-2],raw[:-2,1:-1],raw[:-2,2:],raw[1:-1,:-2],raw[1:-1,2:],raw[2:,:-2],raw[2:,1:-1],raw[2:,2:]]
 core=mask[1:-1,1:-1].copy();
 for n in [valid[:-2,:-2],valid[:-2,1:-1],valid[:-2,2:],valid[1:-1,:-2],valid[1:-1,2:],valid[2:,:-2],valid[2:,1:-1],valid[2:,2:]]:core &= n
 pair=np.stack([(neighbors[0]+neighbors[7])*.5-center,(neighbors[1]+neighbors[6])*.5-center,(neighbors[2]+neighbors[5])*.5-center,(neighbors[3]+neighbors[4])*.5-center]);same_sign=(np.all(pair>0,axis=0)|np.all(pair<0,axis=0));min_abs=np.min(abs(pair),axis=0);max_abs=np.max(abs(pair),axis=0);extremum=(center>np.maximum.reduce(neighbors))|(center<np.minimum.reduce(neighbors));suspect=core&same_sign&extremum&(min_abs>8.0)
 sus_full=np.pad(suspect,1);labels,n_labels=label(sus_full,np.ones((3,3)));counts=np.bincount(labels.ravel())[1:];dist=distance_transform_edt(valid)*4.
 # Native source facet slopes computed only where all three posts valid/stage.
 a0,a1,a2,a3=raw[:-1,:-1],raw[:-1,1:],raw[1:,:-1],raw[1:,1:];m0=mask[:-1,:-1]&mask[:-1,1:]&mask[1:,:-1];m1=mask[:-1,1:]&mask[1:,:-1]&mask[1:,1:];s0=np.degrees(np.arctan(np.hypot((a1-a0)/4,(a2-a0)/4)));s1=np.degrees(np.arctan(np.hypot((a3-a2)/4,(a3-a1)/4)));slopes=np.concatenate([s0[m0],s1[m1]])
 report={'source_sha256':SOURCE_SHA,'candidate_sha256':ARRAY_SHA,'source_native_spacing_m':4,'vertical_reference':'unconfirmed; no conversion','source_native_game_overlap_posts':int(stage.sum()),'source_native_game_valid_posts':int(mask.sum()),'native_valid_fraction_inside_game_and_source_window':percent(mask[stage]),'native_source_complete_3x3_game_posts':int(core.sum()),'native_source_facet_slope_deg_percentiles':perc(slopes),'native_source_facets_gt70_deg_percent':percent(slopes>70),'native_source_facets_gt75_deg_percent':percent(slopes>75),'native_source_facets_gt80_deg_percent':percent(slopes>80),'weak_local_extremum_gate':'All 8 source neighbors valid, all four opposite-pair local plane deviations same sign and >8m, center strict extremum; inspection only; narrow real crevasse/rock can satisfy this','candidate_suspect_source_posts':int(suspect.sum()),'candidate_suspect_source_fraction_complete_core_percent':percent(suspect[core]),'candidate_suspect_components':int(n_labels),'candidate_suspect_components_single_post':int(np.count_nonzero(counts==1)),'candidate_suspect_largest_component_posts':int(counts.max(initial=0)),'candidate_suspect_min_distance_void_m':float(dist[sus_full].min()) if suspect.any() else None,'candidate_suspect_median_distance_void_m':float(np.median(dist[sus_full])) if suspect.any() else None,'source_geometry_modified':False,'material_modified':False}
 data=np.load(a.candidate_npz,allow_pickle=False);xg,zg=np.meshgrid(data['x_m'],data['z_m']);base=data['baseline_m'];candidate=data['candidate_m'];weight=data['weight'];rel=candidate-base;full=weight>=1
 # Candidate extreme locations are matched to native source pixels; identify
 # whether the very local suspicious point gate is present within <=8m.
 extreme=full&(abs(rel)>=20);e,n=to_utm.transform(lon+xg[extreme]/mx,lat-zg[extreme]/mz);ci=np.clip(np.floor((e-gt[0])/4).astype(int)-left,0,width-1);ri=np.clip(np.floor((gt[3]-n)/4).astype(int)-top,0,height-1);disk_y,disk_x=np.ogrid[-2:3,-2:3];near=maximum_filter(sus_full,footprint=(disk_y*disk_y+disk_x*disk_x<=4));report['relative_core_posts_abs_delta_ge20m']=int(extreme.sum());report['relative_core_posts_ge20m_near_native_local_extremum_percent']=percent(near[ri,ci]);
 # Greedy separated actual extremes: report geographic locations and native
 # local support metrics; never collapse native source peaks into a fake fill.
 ranked=np.argsort(np.where(full,abs(rel),-1).ravel())[::-1];picks=[]
 for i in ranked:
  iz,ix=np.unravel_index(i,rel.shape);X=float(xg[iz,ix]);Z=float(zg[iz,ix]);
  if any(np.hypot(X-q['x_m'],Z-q['z_m'])<50 for q in picks):continue
  e,n=to_utm.transform(lon+X/mx,lat-Z/mz);c=int(np.floor((e-gt[0])/4))-left;r=int(np.floor((gt[3]-n)/4))-top
  if not (1<=r<height-1 and 1<=c<width-1):continue
  picks.append({'x_m':X,'z_m':Z,'lat':float(lat-Z/mz),'lon':float(lon+X/mx),'relative_delta_m':float(rel[iz,ix]),'native_pixel_raw_unconverted_m':float(raw[r,c]),'native_3x3_all_valid':bool(np.all(valid[r-1:r+2,c-1:c+2])),'native_opposing_pair_min_abs_m':float(min_abs[r-1,c-1]),'native_opposing_pair_max_abs_m':float(max_abs[r-1,c-1]),'native_candidate_extremum_within_8m':bool(near[r,c]),'native_distance_to_void_m':float(dist[r,c]),'native_local_5x5_raw_unconverted_m':[[float(raw[rr,cc]) if valid[rr,cc] else None for cc in range(c-2,c+3)] for rr in range(r-2,r+3)] if 2<=r<height-2 and 2<=c<width-2 else None})
  if len(picks)==12:break
 report['separated_relative_extremes']=picks
 # Existing stage uses original 30m morphology channels; quantify only the
 # artistic rock/snow prior change caused by relative geometry normals. No
 # observed snow/rock classification is implied by this CPU mirror.
 old=np.fromstring(re.search(r'elevation_m = PackedFloat32Array\(([^)]*)\)',a.original_tres.read_text()).group(1),sep=',').reshape(257,257);shape=[triangles(zg,xg,s) for s in old_shape(old)];A=role_prior(base,xg,zg,shape);B=role_prior(candidate,xg,zg,shape);delta=B-A
 report['artistic_rock_prior_cpu_mirror']={'warning':'Existing shader artistic weighting only; not observed cover or exact GPU pixel. Old 30m morphology retained in both arms.','mean_old':float(A[full].mean()),'mean_relative':float(B[full].mean()),'mean_abs_change':float(abs(delta[full]).mean()),'absolute_change_ge_0_20_percent':percent(abs(delta[full])>=.20),'mean_old_in_abs20m_extreme':float(A[extreme].mean()),'mean_relative_in_abs20m_extreme':float(B[extreme].mean())}
 if a.terrain_assets:
  assets={}
  for name in ['snow_02_albedo','snow_03_albedo','marble_cliff_03_albedo','rock_ground_02_albedo','glacial_ice_albedo']:
   p=a.terrain_assets/(name+'.jpg');im=np.asarray(Image.open(p).convert('RGB')).astype('f4')/255.;l=im@np.array([.2126,.7152,.0722]);sat=im.max(axis=2)-im.min(axis=2);assets[name]={'sha256':sha(p),'mean_srgb_luma':float(l.mean()),'mean_srgb_channel_range':float(sat.mean()),'luma_p05_p95':[float(q) for q in np.percentile(l,[5,95])]}
  report['actual_original_PBR_albedo_source_stats']=assets
 a.output.write_text(json.dumps(report,indent=2,allow_nan=False)+'\n');print(json.dumps(report,indent=2,allow_nan=False))
if __name__=='__main__':main()
