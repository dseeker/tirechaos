"""Orthographic material exemplar extraction from exact audited local Montanaia scan.
The result is a reusable local rock exemplar, NOT georeferenced imagery of other cliffs.
Color comes from original photographic atlas; normals from actual source corner normals.
"""
import numpy as np,zipfile,io,pathlib,hashlib,json
from PIL import Image,ImageDraw,ImageFont
p=pathlib.Path(__file__).parent
z=zipfile.ZipFile(p.parent/'MONTANAIA-EXPANDED-SOURCE-QA.zip')
a=np.load(io.BytesIO(z.read('rotated-clip/near-geometry.npz')))
P=a['positions'];F=a['faces'];N=a['source_normal_per_corner'].reshape(-1,3,3);T=a['source_uv_per_corner'].reshape(-1,3,2)
photo_b=z.read('rotated-clip/original-photo.jpg');photo=np.array(Image.open(io.BytesIO(photo_b)).convert('RGB'))
C=P[F].mean(1);NC=N.mean(1)
size=512;extent=6.;cases=[('east',np.array([1.,0,0]),-49.25,883.),('west',np.array([-1.,0,0]),-49.75,952.75),('north',np.array([0,1.,0]),8.75,941.5),('south',np.array([0,-1.,0]),18.5,944.75)]
manifest=[]
for name,axis,uc,vc in cases:
 uaxis=np.cross(np.array([0.,0,1.]),axis);vaxis=np.array([0.,0,1.])
 U=P@uaxis;V=P[:,2];D=P@axis
 Uc=C@uaxis;Vc=C[:,2];Dc=C@axis;dot=NC@axis
 incenter=(abs(Uc-uc)<extent*.6)&(abs(Vc-vc)<extent*.6)&(dot>.55)
 ds=Dc[incenter]
 if not len(ds):continue
 hist,edges=np.histogram(ds,bins=max(1,int(np.ceil(ds.max()-ds.min()))))
 i=hist.argmax();depth_center=(edges[i]+edges[i+1])*.5
 uu=U[F];vv=V[F];dd=D[F]
 keep=(uu.max(1)>=uc-extent/2)&(uu.min(1)<=uc+extent/2)&(vv.max(1)>=vc-extent/2)&(vv.min(1)<=vc+extent/2)&(dot>.05)&(abs(Dc-depth_center)<7.)
 ids=np.flatnonzero(keep);depth=np.full((size,size),-np.inf,np.float32);uv=np.zeros((size,size,2),np.float32);normal=np.zeros((size,size,3),np.float32);facebuf=np.full((size,size),-1,np.int32)
 for k in ids:
  x=(uu[k]-(uc-extent/2))*size/extent-.5;y=((vc+extent/2)-vv[k])*size/extent-.5
  x0=max(0,int(np.ceil(x.min())));x1=min(size-1,int(np.floor(x.max())))
  y0=max(0,int(np.ceil(y.min())));y1=min(size-1,int(np.floor(y.max())))
  if x0>x1 or y0>y1:continue
  X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1))
  den=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2])
  if abs(den)<1e-10:continue
  b0=((y[1]-y[2])*(X-x[2])+(x[2]-x[1])*(Y-y[2]))/den
  b1=((y[2]-y[0])*(X-x[2])+(x[0]-x[2])*(Y-y[2]))/den
  b2=1-b0-b1
  B=np.stack([b0,b1,b2],-1)
  d=(B*dd[k]).sum(-1)
  sl=np.s_[y0:y1+1,x0:x1+1];m=(B.min(-1)>=-1e-6)&(d>depth[sl])
  if not np.any(m):continue
  depth[sl][m]=d[m];uv[sl][m]=(B@T[k])[m];normal[sl][m]=(B@N[k])[m];facebuf[sl][m]=k
 valid=facebuf>=0
 q=np.clip(np.rint(uv[...,0]*(photo.shape[1]-1)).astype(int),0,photo.shape[1]-1);r=np.clip(np.rint((1-uv[...,1])*(photo.shape[0]-1)).astype(int),0,photo.shape[0]-1)
 rgb=photo[r,q];rgb[~valid]=0
 norm=normal/np.maximum(np.linalg.norm(normal,axis=-1)[...,None],1e-8)
 tangent=np.stack([norm@uaxis,norm@vaxis,norm@axis],-1);normal_rgb=np.rint((np.clip(tangent,-1,1)*.5+.5)*255).astype(np.uint8);normal_rgb[~valid]=[128,128,255]
 Image.fromarray(rgb).save(p/(name+'-source-photo.png'));Image.fromarray(normal_rgb).save(p/(name+'-actual-normal.png'));Image.fromarray(valid.astype(np.uint8)*255).save(p/(name+'-coverage.png'))
 r={'name':name,'plane_normal_source_xyz':axis.tolist(),'u_axis_source_xyz':uaxis.tolist(),'world_projected_center_uv':[uc,vc],'depth_center_m':float(depth_center),'extent_m':extent,'pixels':size,'source_photo_sha256':hashlib.sha256(photo_b).hexdigest(),'source_mesh_triangles':len(F),'actual_projected_triangles_used':int(np.unique(facebuf[valid]).size),'valid_pixel_fraction':float(valid.mean()),'normal_axis_alignment_mean':float(tangent[...,2][valid].mean()),'normal_axis_alignment_p05':float(np.quantile(tangent[...,2][valid],.05)),'photo_rgb_sha256':hashlib.sha256(rgb.tobytes()).hexdigest(),'normal_rgb_sha256':hashlib.sha256(normal_rgb.tobytes()).hexdigest()}
 manifest.append(r);print(r)
(p/'SOURCE-EXEMPLARS.json').write_text(json.dumps(manifest,indent=2)+'\n')
o=Image.new('RGB',(1536,1200),'#101923');d=ImageDraw.Draw(o);f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',23);s=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',17)
d.text((12,8),'MONTANAIA • ACTUAL LOCAL SCAN MATERIAL EXEMPLARS (SOURCE ONLY)',font=f,fill='white')
d.text((12,42),'6m projected patch from real mesh / original photographic atlas / actual measured corner normals, black = no source',font=s,fill='#bec8d2')
for i,r in enumerate(manifest):
 name=r['name'];x=(i%2)*768;y=80+(i//2)*550
 for j,kind in enumerate(['source-photo','actual-normal','coverage']):
  im=Image.open(p/(name+'-'+kind+'.png')).convert('RGB');o.paste(im.resize((248,248),Image.Resampling.LANCZOS),(x+j*256+4,y))
 d.text((x+4,y+255),f'{name.upper()} • valid {r["valid_pixel_fraction"]*100:.1f}% • actual normals aligned {r["normal_axis_alignment_mean"]:.2f}',font=s,fill='white')
o.save(p/'MONTANAIA-SOURCE-EXEMPLARS-BOARD.jpg',quality=94)
