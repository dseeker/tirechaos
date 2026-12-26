import sys,io,zipfile,hashlib,subprocess,json,zlib,math,array,pathlib,os,base64
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import minimum_filter,maximum_filter
from pyproj import Transformer
src=pathlib.Path(sys.argv[1]);dtm=pathlib.Path(sys.argv[2]);out=pathlib.Path(sys.argv[3]) if len(sys.argv)>3 else None
if out is not None:out.mkdir(parents=True,exist_ok=True)
assert src.stat().st_size==174504578 and hashlib.sha256(src.read_bytes()).hexdigest()=="171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638" and hashlib.md5(src.read_bytes()).hexdigest()=="0d1beaf724f33eea5db8604635471687"
h=np.frombuffer(zlib.decompress(dtm.read_bytes()),dtype="<f4").reshape(2601,2601)
assert hashlib.sha256(h.tobytes()).hexdigest()=="cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8"
E0,E1,N0,N1=305000,307600,5138900,5141500
m={"dataset":"Tavasci, Luca; Lambertini, Alessandro; Donati, Davide; Girelli, Valentina Alena (2023), georeferenced 3D model of Campanile di Val Montanaia, University of Bologna","doi":"https://doi.org/10.6092/unibo/amsacta/7377","paper":"https://doi.org/10.3390/rs15194854","license":"CC BY 4.0","license_url":"https://creativecommons.org/licenses/by/4.0/","survey_date":"2022-07-18","source_crs":"ITRF2014 projected UTM zone 33N EPSG:32633 as published; vertical datum not specified in deposit","scope":"actual pinnacle and immediate surroundings, not the whole range; no production integration","source_original_archive":{"url":"https://amsacta.unibo.it/id/eprint/7377/1/CVM_mesh_textured_20220718.zip","bytes":174504578,"provider_md5":"0d1beaf724f33eea5db8604635471687","sha256":"171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638"},"DTM_original_game_grid_sha256":"cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8","DTM_license":"Friuli-Venezia Giulia regional IODL 2.0, attribution; separate licensed input"}
# Exact full original triangle software rasterization, no external renderer or generated geometry.
def raster(Q,F,H,W,T=None,TF=None,tex=None):
    zb=np.full(H*W,-1e9,np.float32);im=np.full((H*W,3),24,np.uint8) if tex is not None else None
    samples=0
    for start in range(0,len(F),100000):
        stop=min(len(F),start+100000);P=Q[F[start:stop]]
        x0=np.maximum(0,np.ceil(P[:,:,0].min(1))).astype(np.int32);x1=np.minimum(W-1,np.floor(P[:,:,0].max(1))).astype(np.int32)
        y0=np.maximum(0,np.ceil(P[:,:,1].min(1))).astype(np.int32);y1=np.minimum(H-1,np.floor(P[:,:,1].max(1))).astype(np.int32)
        nx=x1-x0+1;ny=y1-y0+1;keep=(nx>0)&(ny>0)
        if not keep.any():continue
        ids=np.flatnonzero(keep);P=P[keep];x0=x0[keep];y0=y0[keep];nx=nx[keep];ny=ny[keep]
        sizes=nx.astype(np.int64)*ny
        # Rare huge source faces split separately; never drop triangle pixels.
        for begin in range(0,len(P),10000):
            end=min(len(P),begin+10000);ss=sizes[begin:end];N=int(ss.sum())
            if not N:continue
            k=np.repeat(np.arange(begin,end),ss);pos=np.arange(N)-np.repeat(np.cumsum(ss)-ss,ss)
            x=x0[k]+pos%nx[k];y=y0[k]+pos//nx[k]
            a,b,c=P[k,0],P[k,1],P[k,2]
            den=(b[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,1]-c[:,1]);ok=np.abs(den)>1e-10
            den=np.where(ok,den,1.)
            u=((b[:,1]-c[:,1])*(x-c[:,0])+(c[:,0]-b[:,0])*(y-c[:,1]))/den
            v=((c[:,1]-a[:,1])*(x-c[:,0])+(a[:,0]-c[:,0])*(y-c[:,1]))/den
            ok&=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
            if not ok.any():continue
            k=k[ok];x=x[ok];y=y[ok];u=u[ok];v=v[ok];a=a[ok];b=b[ok];c=c[ok];d=u*a[:,2]+v*b[:,2]+(1-u-v)*c[:,2];pidx=y*W+x
            order=np.lexsort((d,pidx));last=np.r_[pidx[order][1:]!=pidx[order][:-1],True];order=order[last];win=d[order]>zb[pidx[order]];o=order[win]
            zb[pidx[o]]=d[o]
            if im is not None:
                uv=T[TF[start+ids[k[o]]]];p=uv[:,0]*u[o,None]+uv[:,1]*v[o,None]+uv[:,2]*(1-u[o,None]-v[o,None])
                tx=np.clip(np.rint(p[:,0]*(tex.shape[1]-1)).astype(int),0,tex.shape[1]-1);ty=np.clip(np.rint((1-p[:,1])*(tex.shape[0]-1)).astype(int),0,tex.shape[0]-1);im[pidx[o]]=tex[ty,tx]
            samples+=len(pidx)
    print("RASTER exact triangle samples",samples,flush=True)
    return zb.reshape(H,W) if im is None else (im.reshape(H,W,3),zb.reshape(H,W))
class Output:
    def __init__(self):self.im={}
    def save(self,name,im,quality=92):
        if out is not None:im.save(out/name,quality=quality)
        else:self.im[name]=im.copy()
    def finish(self):
        if out is not None:return
        for name in ("actual-source-registration-board.jpg","original-textured-montanaia-board.jpg"):
            im=self.im[name].copy();im.thumbnail((900,650));f=io.BytesIO();im.save(f,"JPEG",quality=65);print("IMAGE:"+name+":"+base64.b64encode(f.getvalue()).decode(),flush=True)
images=Output()
# Stream source OBJ directly, preserve full original archive. No intermediary float32 world coordinates.
z=zipfile.ZipFile(src);obj=next(n for n in z.namelist() if n.endswith(".obj"));jpg=next(n for n in z.namelist() if n.endswith(".jpg"));mtl=next(n for n in z.namelist() if n.endswith(".mtl"))
vt=array.array("d");rgb=array.array("f");uv=array.array("f");faces=array.array("I");tfaces=array.array("I");vn=0;objsha=hashlib.sha256();ntri=0
with z.open(obj) as f:
    for line in f:
        objsha.update(line)
        if line.startswith(b"v "):
            a=line.split();assert len(a)>=7;vt.extend(map(float,a[1:4]));rgb.extend(map(float,a[4:7]))
        elif line.startswith(b"vt "):
            a=line.split();uv.extend(map(float,a[1:3]))
        elif line.startswith(b"vn "):vn+=1
        elif line.startswith(b"f "):
            a=line.split()[1:]
            assert len(a)==3,"source mesh nontriangle"
            for c in a:
                f=c.split(b"/");assert len(f)>=2 and int(f[0])>0 and int(f[1])>0
                faces.append(int(f[0])-1);tfaces.append(int(f[1])-1)
            ntri+=1
V=np.frombuffer(vt,dtype=np.float64).reshape(-1,3)
C=np.frombuffer(rgb,dtype=np.float32).reshape(-1,3);T=np.frombuffer(uv,dtype=np.float32).reshape(-1,2);F=np.frombuffer(faces,dtype=np.uint32).reshape(-1,3);TF=np.frombuffer(tfaces,dtype=np.uint32).reshape(-1,3)
assert len(V)==len(C) and F.max()<len(V) and TF.max()<len(T) and len(F)==ntri
texbytes=z.read(jpg);Image.MAX_IMAGE_PIXELS=400000000;tex_im=Image.open(io.BytesIO(texbytes)).convert("RGB")
m["original_mesh"]={"obj_member":obj,"obj_bytes":z.getinfo(obj).file_size,"obj_sha256":objsha.hexdigest(),"texture_member":jpg,"texture_bytes":len(texbytes),"texture_sha256":hashlib.sha256(texbytes).hexdigest(),"texture_dimensions":list(tex_im.size),"mtl_member":mtl,"mtl_sha256":hashlib.sha256(z.read(mtl)).hexdigest(),"mtl":z.read(mtl).decode("utf8"),"vertices":len(V),"triangles":len(F),"UV_vertices":len(T),"normals":vn,"original_ENZ_bounds":[V.min(0).tolist(),V.max(0).tolist()]}
print("ORIGINAL MESH",json.dumps(m["original_mesh"]),flush=True)
# Official horizontal CRS transform only. No XY fit, scale, rotate, or guessed photography.
tr=Transformer.from_crs(32633,6708,always_xy=True);e,n=tr.transform(V[:,0],V[:,1]);X=np.c_[e,n,V[:,2]]
m["horizontal_CRS_transform"]={"description":tr.description,"accuracy_m":tr.accuracy,"source_epsg":32633,"target_epsg":6708,"bounds_ENZ":[X.min(0).tolist(),X.max(0).tolist()],"max_horizontal_change_m":float(np.max(np.hypot(e-V[:,0],n-V[:,1]))),"no_XY_fit":True}
emin=int(np.floor(e.min()));emax=int(np.ceil(e.max()));nmin=int(np.floor(n.min()));nmax=int(np.ceil(n.max()))
assert E0<emin<emax<E1 and N0<nmin<nmax<N1
W=emax-emin+1;H=nmax-nmin+1;Q=np.c_[e-emin,nmax-n,X[:,2]]
Z=raster(Q,F,H,W)
valid=Z>-1e8
D=h[N1-nmax:N1-nmin+1,emin-E0:emax-E0+1]
dz,dx=np.gradient(h);slope=np.degrees(np.arctan(np.hypot(dx,dz)))[N1-nmax:N1-nmin+1,emin-E0:emax-E0+1]
yy,xx=np.indices(Z.shape)
padded=np.where(valid,Z,np.nan)
# Well-supported source upper envelope: full 3x3 mesh coverage, locally moderate old DTM slope,
# no cliff-edge mixed pixel bias, hold out whole 8m geographic blocks.
near=minimum_filter(valid.astype(np.uint8),size=3)>0
stable=valid&near&(slope<35)
d=Z-D;group=((xx//8)*3+(yy//8))%5
train=stable&(group!=1);test=stable&(group==1)
assert train.sum()>100 and test.sum()>30
bias=float(np.median(d[train]));rawerr=d[test];corr=rawerr-bias
q={"source_bbox_E_N":[emin,nmin,emax,nmax],"mesh_overhead_supported_cells":int(valid.sum()),"moderate_slope_supported_cells":int(stable.sum()),"train_n":int(train.sum()),"heldout_n":int(test.sum()),"raw_heldout_signed_median_m":float(np.median(rawerr)),"raw_heldout_abs_median_p90_m":np.percentile(np.abs(rawerr),[50,90]).tolist(),"training_estimated_constant_vertical_offset_m":bias,"heldout_after_constant_offset_abs_median_p90_m":np.percentile(np.abs(corr),[50,90]).tolist(),"vertical_note":"Published vertical datum unspecified. Estimated constant offset is empirical cross-survey registration at moderate ground only, not a certified geoid transform. Original coordinates retained."}
# Independently held-out elevation bands expose bias drift.
bands=[]
for lo,hi in zip(np.linspace(D[test].min(),D[test].max(),4)[:-1],np.linspace(D[test].min(),D[test].max(),4)[1:]):
    k=test&(D>=lo)&(D<=hi)
    if k.sum():bands.append({"old_DTM_elevation_range":[float(lo),float(hi)],"n":int(k.sum()),"median_residual_m":float(np.median(d[k]-bias)),"p90_abs_m":float(np.percentile(np.abs(d[k]-bias),90))})
q["heldout_elevation_bands"]=bands
q["registration_accepted_for_source_review"]=bool(test.sum()>=100 and q["heldout_after_constant_offset_abs_median_p90_m"][0]<=1.5 and q["heldout_after_constant_offset_abs_median_p90_m"][1]<=3.5 and len([b for b in bands if b["n"]>=10 and abs(b["median_residual_m"])<=2.5])>=2)
q["actual_source_upper_envelope_range_m"]=[float(Z[valid].min()),float(Z[valid].max())]
q["real_terrain_under_mesh_range_m"]=[float(D[valid].min()),float(D[valid].max())]
m["registration"]=q
print("REGISTRATION",json.dumps(q),flush=True)
# Actual source vs old elevation maps. No filling source holes; cells without mesh stay black.
def shade(A,mask):
    lo,hi=np.percentile(A[mask],[1,99]);a=np.clip((A-lo)/(hi-lo),0,1);col=np.uint8(np.stack([80+160*a,95+140*a,110+120*a],axis=-1));col[~mask]=0;return Image.fromarray(col)
board=Image.new("RGB",(1500,540),(18,24,28));dboard=ImageDraw.Draw(board)
zoom=(500,500)
for j,(im,label) in enumerate([(shade(D,np.ones_like(valid)),"Exact prior 1m RAFVG DTM (2007–09)"),(shade(Z-bias,valid),"Actual full 2022 triangle upper envelope; unknown black"),(Image.fromarray(np.uint8(np.stack([np.clip(128+(d-bias)*25,0,255),np.where(test,230,60),np.clip(128-(d-bias)*25,0,255)],axis=-1))),"Cross-survey residual; green held-out cells")]):
    board.paste(im.resize(zoom),(j*500,40));dboard.text((j*500+5,9),label,fill="white")
images.save("actual-source-registration-board.jpg",board,92)
# True original textured triangles, orthographic source-only inspection with software z-buffer.
# Use original UV and source texture (resampled only for preview); no generated material.
tex=tex_im.copy();tex.thumbnail((8192,8192));tex=np.ascontiguousarray(np.asarray(tex))
source_views=[];center=(X.min(0)+X.max(0))/2;local=X-center
for k,eye in enumerate(([1.,-1.,.15],[-1.,.65,.18])):
    dv=np.asarray(eye);dv/=np.linalg.norm(dv);right=np.cross([0,0,1.],dv);right/=np.linalg.norm(right);up=np.cross(dv,right)
    P=np.c_[local@right,local@up,local@dv];pmin=P.min(0);pmax=P.max(0);scale=min(1030/(pmax[0]-pmin[0]),880/(pmax[1]-pmin[1]));Q=np.c_[600+(P[:,0]-(pmin[0]+pmax[0])/2)*scale,480-(P[:,1]-(pmin[1]+pmax[1])/2)*scale,P[:,2]]
    im,zb=raster(Q,F,960,1200,T,TF,tex);images.save(f"actual-original-textured-view-{k}.jpg",Image.fromarray(im),94)
    source_views.append({"view":k,"coverage_pixels":int((zb>-1e8).sum()),"camera_direction_from_center":dv.tolist(),"full_original_triangles_submitted":len(F),"preview_texture_size":list(tex.shape[:2][::-1])})
    print("SOURCE_VIEW",source_views[-1],flush=True)
m["actual_source_views"]=source_views
board=Image.new("RGB",(1600,680),(18,24,28));bd=ImageDraw.Draw(board)
for k in range(2):
    im=(Image.open(out/f"actual-original-textured-view-{k}.jpg") if out is not None else images.im[f"actual-original-textured-view-{k}.jpg"]).resize((800,640));board.paste(im,(k*800,40));bd.text((k*800+8,7),"ACTUAL original 2022 Univ. Bologna textured triangles; source-only software projection, CC BY4.0",fill="white")
images.save("original-textured-montanaia-board.jpg",board,93)
if out is not None:(out/"SOURCES.json").write_text(json.dumps(m,indent=2,allow_nan=False)+"\n")
if out is not None:(out/"NOTICE.md").write_text("Tavasci, Luca; Lambertini, Alessandro; Donati, Davide; Girelli, Valentina Alena (2023), University of Bologna, Georeferenced 3D model of the rock pinnacle Campanile di Val Montanaia from Structure from Motion, DOI 10.6092/unibo/amsacta/7377, CC BY 4.0 https://creativecommons.org/licenses/by/4.0/. Source original archive unmodified. Derivatives: geographic horizontal CRS conversion and separately measured empirical vertical cross-survey comparison, original UV texture projected in software. Original RAFVG LiDAR DTM independently licensed IODL2.0 with attribution. Source only, no game integration, no calibrated vertical datum claim or whole-range model.")
print("FINAL SOURCE PROOF",json.dumps({"registration":q,"mesh":m["original_mesh"],"views":source_views}),flush=True)

images.finish()
