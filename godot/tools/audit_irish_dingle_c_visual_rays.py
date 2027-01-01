import argparse,json,pathlib,numpy as np
from PIL import Image,ImageDraw
ap=argparse.ArgumentParser();ap.add_argument('capture_dir',type=pathlib.Path);ap.add_argument('source_atlas',type=pathlib.Path);ap.add_argument('output_dir',type=pathlib.Path);args=ap.parse_args();D=args.output_dir;D.mkdir(parents=True,exist_ok=True);R=args.capture_dir;A=np.fromfile(args.source_atlas,'<f4').reshape(1178,721,4);h=A[:481,:,1];c=A[:481,:,0].astype(int);cell=A[481:961,:720];report=json.loads((R/'report.json').read_text());
def source_height(x,z):
 qx=np.clip((x+160)/2,0,720);qz=np.clip((z+480)/2,0,480);i=np.minimum(np.floor(qx).astype(int),719);j=np.minimum(np.floor(qz).astype(int),479);u=qx-i;v=qz-j;a=h[j,i];b=h[j,i+1];c=h[j+1,i];d=h[j+1,i+1];return np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
def classify(x,z):
 i=np.clip(np.floor((x+160)/2+.5).astype(int),0,720);j=np.clip(np.floor((z+480)/2+.5).astype(int),0,480);return c[j,i],i,j
res={};colors={1:(119,181,64),8:(193,163,72),12:(70,158,51),22:(57,130,106),11:(64,47,114),15:(201,146,101),21:(100,100,100),5:(32,66,34),7:(42,86,79),18:(122,79,62),20:(103,38,161),16:(24,70,200),6:(220,72,60),9:(168,88,130),23:(70,90,166),19:(55,80,40)}
for row in report['rows'][1:]:
 n=row['name'];im=Image.open(R/(n+'.png')).convert('RGB');raw=np.array(im);w,hp=im.size;eye=np.array(row['view_eye']);basis=np.array(row['view_basis']);scale=np.tan(np.deg2rad(row['fov']/2));xx,yy=np.meshgrid(np.arange(4,w,8),np.arange(4,hp,8));px=xx.ravel();py=yy.ravel();nx=(2*(px+.5)/w-1)*scale*w/hp;ny=(1-2*(py+.5)/hp)*scale;direction=nx[:,None]*basis[0]+ny[:,None]*basis[1]-basis[2];direction/=np.linalg.norm(direction,axis=1,keepdims=True)
 # Actual source geometry CPU intersection, not native visible LOD readback.
 # During physical-source crossing we use exact native triangle model.
 active=np.ones(len(px),bool);hit=np.zeros(len(px),bool);last=np.zeros(len(px));end=np.zeros(len(px));first_inside=np.ones(len(px),bool)
 for t in np.arange(.5,1000,1.0):
  idx=np.flatnonzero(active)
  if not len(idx):break
  pos=eye+direction[idx]*t;inside=(pos[:,0]>=-160)&(pos[:,0]<=1280)&(pos[:,2]>=-480)&(pos[:,2]<=480);active[idx[~inside]]=False;idx=idx[inside];pos=pos[inside]
  if not len(idx):continue
  under=pos[:,1]<=source_height(pos[:,0],pos[:,2]);hit[idx[under]]=True;end[idx[under]]=t;active[idx[under]]=False;last[idx[~under]]=t
 ids=np.flatnonzero(hit);lo=last[ids];hi=end[ids]
 for _ in range(12):
  mid=(lo+hi)/2;pos=eye+direction[ids]*mid[:,None];under=pos[:,1]<=source_height(pos[:,0],pos[:,2]);hi=np.where(under,mid,hi);lo=np.where(under,lo,mid)
 pos=eye+direction[ids]*hi[:,None];cl,i,j=classify(pos[:,0],pos[:,2]);color=raw[py[ids],px[ids]].astype(int);tan=(color[:,0]-color[:,1]>7)&(color[:,0]>85)&(color[:,1]-color[:,2]>15);safe=np.ones(len(ids),bool)
 for a in [-1,0,1]:
  for b in [-1,0,1]:safe&=c[np.clip(j+b,0,480),np.clip(i+a,0,720)]==cl
 def counts(m):return {str(int(k)):int(v) for k,v in zip(*np.unique(cl[m],return_counts=True))}
 res[n]={'source_ray_samples':int(hit.sum()),'source_tan_samples':int(tan.sum()),'source_tan_class':counts(tan),'source_tan_class_same_3x3':counts(tan&safe),'actual_native_visual_source_geometry_ray_equivalent_only':True,'source_ray_all_class':counts(np.ones(len(ids),bool))}
 # Source projection overlay for diagnostic; actual untouched screenshot stored separately.
 overlay=im.copy();dd=ImageDraw.Draw(overlay)
 for qi,kind,ist in zip(ids,cl,tan):
  if ist:dd.rectangle((int(px[qi])-2,int(py[qi])-2,int(px[qi])+2,int(py[qi])+2),fill=colors.get(kind,(255,255,255)))
 overlay.save(D/(n+'-source-tan-ray-classes.png'))
print(json.dumps(res,indent=2));(D/'source-ray-audit.json').write_text(json.dumps(res,indent=2)+'\n')
