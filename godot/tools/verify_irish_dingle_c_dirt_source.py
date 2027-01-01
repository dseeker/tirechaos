import numpy as np, json, hashlib, zlib, argparse
from pathlib import Path
from PIL import Image
from scipy.ndimage import distance_transform_edt
a=argparse.ArgumentParser();a.add_argument("godot",type=Path);a.add_argument("--out",type=Path);args=a.parse_args();g=args.godot
base=g/"assets/elevation/irish_dingle_c"
raw=zlib.decompress(b"".join(p.read_bytes() for p in sorted(base.glob("classes.*.bin"))))
assert hashlib.sha256(raw).hexdigest()=="5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646"
classes=np.frombuffer(raw,"<u2").reshape(721,481)
xx,zz=np.indices(classes.shape);edge=np.minimum.reduce([xx,720-xx,zz,480-zz])*2
grass=np.isin(classes,[1,8,12,22]);w=np.clip(edge/16,0,1);w=w*w*(3-2*w)
eligible=(~grass)&(w>0);wood=np.isin(classes,[5,7,11,13,18,19,20]);target=np.isin(classes,[5,7,11,13,18,19,20,9,10,16,21])&eligible
assert not np.any(target&grass) and not np.any(target&(edge==0))
counts={str(c):int(np.count_nonzero(target&(classes==c))) for c in np.unique(classes)}
anchors={}
for c in [9,10,11,16,21]:
 d=distance_transform_edt((classes==c)&(edge>=16));i,j=np.unravel_index(d.argmax(),d.shape);anchors[str(c)]={"p":[int(i)*2-160,int(j)*2-480],"same_class_radius_m":float(d[i,j]*2)}
def hash2(i,j):
 i=np.asarray(i,dtype=np.uint64);j=np.asarray(j,dtype=np.uint64);mask=np.uint64(0xffffffff);h=((i*1597334677)^(j*3812015801))&mask;h=((h^(h>>np.uint64(16)))*2146121005)&mask;h=((h^(h>>np.uint64(15)))*2221713035)&mask;return h^(h>>np.uint64(16))
def rot(p,a):return np.stack([np.cos(a)*p[...,0]-np.sin(a)*p[...,1],np.sin(a)*p[...,0]+np.cos(a)*p[...,1]],-1)
def sample(img,p):
 u=(p%1)*np.array([img.shape[1],img.shape[0]])-.5
 i=np.floor(u).astype(int);f=u-i
 def pix(dx,dy):return img[(i[...,1]+dy)%img.shape[0],(i[...,0]+dx)%img.shape[1]]
 return (pix(0,0)*(1-f[...,0,None])+pix(1,0)*f[...,0,None])*(1-f[...,1,None])+(pix(0,1)*(1-f[...,0,None])+pix(1,1)*f[...,0,None])*f[...,1,None]
def phases(p):
 q=(p+np.array([160,480]))/3;i=np.floor(q).astype(int);u=q-i;upper=(u[...,0]+u[...,1]>1);v=np.stack([1-u[...,0]-u[...,1],u[...,0],u[...,1]],-1);v=np.where(upper[...,None],np.stack([u[...,0]+u[...,1]-1,1-u[...,0],1-u[...,1]],-1),v)
 cells=np.stack([i+upper[...,None],i+np.where(upper[...,None],[0,1],[1,0]),i+np.where(upper[...,None],[1,0],[0,1])],-2)
 w=v*v*(3-2*v);w/=np.sum(w,-1,keepdims=True)
 return cells,w
def blend(img,p,scale,angle):
 uv=rot(p,angle)/scale;cells,w=phases(p);out=0
 for n in range(3):
  c=cells[...,n,:];h=hash2(c[...,0],c[...,1]);k=hash2(c[...,0]+71,c[...,1]+113);turn=(h&3).astype(float)*np.pi/2
  offset=np.stack([((h>>np.uint64(8))&65535).astype(float),((k>>np.uint64(8))&65535).astype(float)],-1)/65536
  out=out+sample(img,rot(uv,turn)+offset)*w[...,n,None]
 return out
R=np.random.default_rng(20270101);p=R.uniform([100,100],[120,120],(25000,2));tex=[]
for file,scale,ang in [("assets/irish_surface/grass_path_3_albedo.jpg",1,-.31),("assets/terrain/rock_ground_albedo.jpg",2,.83),("assets/terrain/highland_survey/wet_mud_albedo.jpg",1.3,-.25)]:
 path=g/file;img=np.asarray(Image.open(path).convert("RGB"),dtype=float)/255;img=np.where(img<=.04045,img/12.92,((img+.055)/1.055)**2.4)
 delta=rot(np.array([scale,0]),-ang);s=sample(img,rot(p,ang)/scale);t=sample(img,rot(p+delta,ang)/scale);b=blend(img,p,scale,ang);c=blend(img,p+delta,scale,ang)
 lum=np.array([.2126,.7152,.0722]);corr=lambda x,y:float(np.corrcoef(x@lum,y@lum)[0,1])
 edgep=np.zeros((100,2));edgep[:,0]=np.linspace(0,3,100);edgep[:,1]=3-edgep[:,0];edgep+=np.array([140,120]);diff=np.max(np.abs(blend(img,edgep+1e-8,scale,ang)-blend(img,edgep-1e-8,scale,ang)))
 rec={"path":file,"sha256":hashlib.sha256(path.read_bytes()).hexdigest(),"stock_periodic_correlation":corr(s,t),"phase_periodic_correlation":corr(b,c),"stock_linear_luma":float(np.mean(s@lum)),"phase_linear_luma":float(np.mean(b@lum)),"stock_stdev":float(np.std(s@lum)),"phase_stdev":float(np.std(b@lum)),"boundary_max_delta":float(diff)}
 assert rec["stock_periodic_correlation"]>.999999 and rec["phase_periodic_correlation"]<.98 and diff<.001 and abs(rec["stock_linear_luma"]-rec["phase_linear_luma"])<.015,rec
 tex.append(rec)
res={"source_classes_sha256":hashlib.sha256(raw).hexdigest(),"native_posts":classes.size,"grass_protected":int(grass.sum()),"edge_protected":int((edge==0).sum()),"target_dry_class_posts":int(target.sum()),"targets_by_class":counts,"anchors":anchors,"actual_texture_cpu_phase_probe":tex,"notes":"CPU source/texture diagnostic only; not native raster, no actual water recipe runtime proof. New shader tests exact site_code==0 for all recipes."}
print(json.dumps(res,indent=2))
if args.out:args.out.write_text(json.dumps(res,indent=2)+"\n")
