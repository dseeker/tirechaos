#!/usr/bin/env python3
"""Lightweight exact measured Heuglinbreen top-facing source analysis.

No added geometry or scale change. Raster samples are triangle barycentric
interpolants of already verified measured source faces. Source photo sampled
through the actual original UV mapping (baked illumination, not albedo).
Selection of candidate material detail excludes poor UV stretch and steep
reconstruction sides. Not a game asset nor a geographic Everest claim.
"""
from pathlib import Path
import numpy as np, json, struct,io,hashlib,math,sys
from PIL import Image
from scipy.ndimage import uniform_filter,gaussian_filter
R=Path(sys.argv[1] if len(sys.argv)>1 else 'research/glacial-source-heuglinbreen-2020');D=R/'terrain-fragments'
metrics=np.load(R/'triangle_quality_metrics.npy',mmap_mode='r')
pitch=.25
summary=[]
OUT=R/'top-source-relief';OUT.mkdir(exist_ok=True)
for p in sorted(D.glob('*.glb')):
 raw=p.read_bytes();jsz,jtyp=struct.unpack_from('<I4s',raw,12);assert jtyp==b'JSON';gltf=json.loads(raw[20:20+jsz]);bsz,btyp=struct.unpack_from('<I4s',raw,20+jsz);assert btyp==b'BIN\x00';binary=raw[28+jsz:28+jsz+bsz]
 def acc(i):
  a=gltf['accessors'][i];b=gltf['bufferViews'][a['bufferView']];d=np.frombuffer(binary,dtype='<u4' if a['componentType']==5125 else '<f4',count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']],offset=b['byteOffset']);
  return d.reshape(-1,{'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']])
 pos=acc(0).astype(float);uv=acc(2).astype(float);tri=acc(3).reshape(-1,3)
 faceids=np.array(json.loads(p.with_suffix('.lineage.json').read_text())['source_face_ids_1_based'])-1
 mm=np.array(metrics[faceids]);assert len(tri)==len(mm)
 XYZ=pos[tri];N=np.cross(XYZ[:,1]-XYZ[:,0],XYZ[:,2]-XYZ[:,0]);N/=np.maximum(1e-12,np.linalg.norm(N,axis=1)[:,None])
 top=(N[:,1]>=.78)&(mm[:,1]>=2)&(mm[:,2]<=3)&(mm[:,3]<=7)
 x0,z0=np.floor(pos[:,[0,2]].min(0)/pitch)*pitch;x1,z1=np.ceil(pos[:,[0,2]].max(0)/pitch)*pitch
 xs=np.arange(x0,x1+pitch/2,pitch);zs=np.arange(z0,z1+pitch/2,pitch)
 H=np.full((len(zs),len(xs)),-np.inf);U=np.full((*H.shape,2),np.nan);F=np.full(H.shape,-1,int)
 for i in np.flatnonzero(top):
  q=XYZ[i];xz=q[:,[0,2]];a,b,c=xz;det=np.linalg.det(np.array([b-a,c-a]).T)
  if abs(det)<1e-10:continue
  ix0=max(0,int(np.ceil((xz[:,0].min()-x0)/pitch-1e-8)));ix1=min(len(xs)-1,int(np.floor((xz[:,0].max()-x0)/pitch+1e-8)))
  iz0=max(0,int(np.ceil((xz[:,1].min()-z0)/pitch-1e-8)));iz1=min(len(zs)-1,int(np.floor((xz[:,1].max()-z0)/pitch+1e-8)))
  if ix1<ix0 or iz1<iz0:continue
  gx,gz=np.meshgrid(xs[ix0:ix1+1],zs[iz0:iz1+1]);v=np.stack((gx-a[0],gz-a[1]),axis=-1)@np.linalg.inv(np.array([b-a,c-a]).T).T; w=np.stack((1-v.sum(2),v[:,:,0],v[:,:,1]),axis=-1); inside=(w>=-1e-7).all(2)
  h=w@q[:,1];old=H[iz0:iz1+1,ix0:ix1+1];sel=inside&(h>old);old[sel]=h[sel]
  U[iz0:iz1+1,ix0:ix1+1][sel]=(w@uv[tri[i]])[sel];F[iz0:iz1+1,ix0:ix1+1][sel]=i
 valid=np.isfinite(H);record={'file':p.name,'actual_source_top_face_count':int(top.sum()),'total_faces':len(tri),'top_good_area_fraction':float(mm[top,0].sum()/mm[:,0].sum()),'raster_pitch_m':pitch,'raster_samples':list(H.shape),'actual_valid_top_raster_fraction':float(valid.mean()),'candidates':[]}
 # Search only full contiguous coverage. Real source spans no pseudo words:
 # desire 8–16m patches, all samples actual qualifying faces, no filled holes.
 for span in (24.,16.,12.,8.):
  n=round(span/pitch)+1
  vc=uniform_filter(valid.astype(float),size=n,mode='constant',cval=0)>1-1e-8
  centers=np.argwhere(vc)
  if not len(centers):continue
  # Candidate centers ranked by local measured height variation after plane
  # removal, while requiring actual distinct original measured triangles.
  best=None
  for iz,ix in centers[::max(1,len(centers)//250)]:
   k=n//2;hs=H[iz-k:iz+k+1,ix-k:ix+k+1];fs=F[iz-k:iz+k+1,ix-k:ix+k+1]
   if hs.shape!=(n,n) or not np.isfinite(hs).all():continue
   yy,xx=np.meshgrid(np.arange(n)*pitch,np.arange(n)*pitch,indexing='ij')
   fit=np.linalg.lstsq(np.stack((xx.flatten(),yy.flatten(),np.ones(n*n)),axis=1),hs.flatten(),rcond=None)[0];plane=fit[0]*xx+fit[1]*yy+fit[2];res=hs-plane
   # Deliberately retain real surface variation, no exaggeration.
   uniq=np.unique(fs);score=np.std(res)*min(1.0,len(uniq)/80.)
   if best is None or score>best[0]:best=(score,iz,ix,hs,fs,plane,res,fit,uniq)
  if best:
   score,iz,ix,hs,fs,plane,res,fit,uniq=best
   row={'span_m':span,'actual_center_game_xz_m':[float(xs[ix]),float(zs[iz])],'actual_distinct_source_faces':len(uniq),'plane_slope_deg':float(np.degrees(np.arctan(np.hypot(fit[0],fit[1])))),'source_height_range_m':float(np.ptp(hs)),'plane_removed_residual_p05_p50_p95_m':np.percentile(res,[5,50,95]).tolist(),'residual_range_m':float(np.ptp(res)),'residual_rms_m':float(np.sqrt(np.mean(res*res))),'mean_source_triangle_px_per_m_min':float(mm[uniq,1].mean()),'source_triangle_density_per_m2':float(len(uniq)/(span*span)),'all_samples_actual_qualifying_triangles':True,'source_face_original_ids_1based':(faceids[uniq]+1).tolist()}
   # Actual chosen patch with source triangle interpolants only. Use source
   # geometric residual after removing the fitted plane; 0.5m smoothing
   # prevents oversampled source face-edge artifacts, doesn't add geometry.
   use=U[iz-n//2:iz+n//2+1,ix-n//2:ix+n//2+1];assert use.shape==(n,n,2) and np.isfinite(use).all()
   gx,gz=np.meshgrid(xs[ix-n//2:ix+n//2+1],zs[iz-n//2:iz+n//2+1])
   # Independent barycentric verification using cross products on original
   # retained source triangles at all interpolated pixels.
   q=XYZ[fs];p2=np.stack((gx,gz),axis=-1);a,b,c=q[:,:,0][:,:,[0,2]],q[:,:,1][:,:,[0,2]],q[:,:,2][:,:,[0,2]]
   ac=c-a;ab=b-a;ap=p2-a
   cross=lambda v,w:v[...,0]*w[...,1]-v[...,1]*w[...,0]
   det=cross(ab,ac);wb=cross(ap,ac)/det;wc=cross(ab,ap)/det;wa=1-wb-wc
   assert np.min(np.stack((wa,wb,wc)))>=-1.00001e-7
   hs2=wa*q[:,:,0,1]+wb*q[:,:,1,1]+wc*q[:,:,2,1]
   uv2=wa[...,None]*uv[tri[fs,0]]+wb[...,None]*uv[tri[fs,1]]+wc[...,None]*uv[tri[fs,2]]
   h_err=float(np.max(abs(hs2-hs)));uv_err=float(np.max(abs(uv2-use)))
   assert h_err<1e-8 and uv_err<1e-8
   # Sample embedded, source-photo crop exactly corresponding to actual UV;
   # bilinear interpolation is for inspection; DO NOT treat baked photo as albedo.
   view=gltf['bufferViews'][gltf['images'][0]['bufferView']];rgb=np.asarray(Image.open(io.BytesIO(binary[view['byteOffset']:view['byteOffset']+view['byteLength']])).convert('RGB')).astype(float)
   th,tw=rgb.shape[:2];u=np.clip(use[:,:,0]*tw-.5,0,tw-1);v=np.clip(use[:,:,1]*th-.5,0,th-1)
   ix0=np.floor(u).astype(int);iy0=np.floor(v).astype(int);ix1=np.minimum(ix0+1,tw-1);iy1=np.minimum(iy0+1,th-1);fx=u-ix0;fy=v-iy0
   photo=((rgb[iy0,ix0]*(1-fx)[...,None]+rgb[iy0,ix1]*fx[...,None])*(1-fy)[...,None]+(rgb[iy1,ix0]*(1-fx)[...,None]+rgb[iy1,ix1]*fx[...,None])*fy[...,None])
   photo=np.clip(np.round(photo),0,255).astype(np.uint8)
   filtered=gaussian_filter(res,sigma=.5/pitch,mode='nearest')
   dz,dx=np.gradient(filtered,pitch,pitch)
   normal=np.stack((-dx,-dz,np.ones_like(dx)),axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
   angle=np.degrees(np.arccos(np.clip(normal[...,2],0,1)))
   normal8=np.clip(np.round((normal*.5+.5)*255),0,255).astype(np.uint8)
   lo,hi=float(filtered.min()),float(filtered.max());height16=np.round((filtered-lo)/(hi-lo)*65535).astype(np.uint16)
   base=p.stem+'-top-'+str(int(span))+'m'
   files={}
   for suffix,im in [("sampled-source-photo",Image.fromarray(photo)),("derived-visual-normal",Image.fromarray(normal8)),("derived-height16",Image.fromarray(height16))]:
    file=OUT/(base+'-'+suffix+'.png');im.save(file);files[file.name]=hashlib.sha256(file.read_bytes()).hexdigest()
   full=OUT/(base+'-actual-measured-grid.npz');np.savez_compressed(full,world_x=gx.astype('<f8'),world_z=gz.astype('<f8'),source_face_original_1based=(faceids[fs]+1).astype('<u4'),source_uv=use.astype('<f8'),source_y=hs.astype('<f8'),plane=plane.astype('<f8'),plane_removed_residual=res.astype('<f8'),filtered_visual_relief=filtered.astype('<f8'))
   files[full.name]=hashlib.sha256(full.read_bytes()).hexdigest()
   row['derived_material_prototype']={'actual_metric_original_geometry_interpolated':True,'actual_source_photo_baked_illumination_not_albedo':True,'source_texture_bilinear_interpolant_not_original_pixel_copy':True,'independent_barycentric_source_y_max_abs_m':h_err,'independent_barycentric_source_uv_max_abs':uv_err,'height_residual_filter_sigma_m':.5,'no_height_exaggeration':True,'normal_tangent_convention':'R=-dH/dworldX G=-dH/dworldZ B=+normalUp, normalized; explicit frame required, not direct renderer import assumption','actual_filtered_relief_range_m':[lo,hi],'normal_angle_deg_p50_p95_max':[float(np.median(angle)),float(np.percentile(angle,95)),float(np.max(angle))],'texture_samples':[n,n],'underlying_average_triangle_spacing_approx_m':float(np.sqrt(span*span/len(uniq))),'not_seamless_tiling':True,'no_game_runtime_or_collision_change':True,'sha256':files}
   record['candidates'].append(row)
 summary.append(record)
(OUT/'TOP-SOURCE-RELIEF-MANIFEST.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary,indent=2))

