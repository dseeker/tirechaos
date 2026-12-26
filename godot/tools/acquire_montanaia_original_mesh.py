import sys,io,zipfile,hashlib,subprocess,json,zlib,math,array,pathlib,urllib.request
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import minimum_filter,maximum_filter
from pyproj import Transformer
from osgeo import gdal,osr
from numba import njit
out=pathlib.Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
original=out/"originals";original.mkdir(exist_ok=True)
source_url="https://amsacta.unibo.it/id/eprint/7377/1/CVM_mesh_textured_20220718.zip"
readme_url="https://amsacta.unibo.it/id/eprint/7377/2/CVM_mesh_textured_20220718_README.rtf"
dtm_url="https://irdat.regione.fvg.it/cartogdownload/DTM_PCR/1M/6708/DTM01_PCR_047021_RDN2008_TM33.zip"
def download(url,path,size,sha):
    if not path.exists():
        subprocess.run(["curl","-fL","--retry","2","--max-time","240","-A","Tire Chaos open source terrain research / https://github.com/dseeker/tirechaos",url,"-o",str(path)],check=True)
    assert path.stat().st_size==size
    h=hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda:f.read(1<<20),b""):h.update(chunk)
    assert h.hexdigest()==sha,(path,h.hexdigest())
    return {"url":url,"bytes":size,"sha256":sha}
src=original/"CVM_mesh_textured_20220718.zip";readme=original/"CVM_mesh_textured_20220718_README.rtf";dtm=original/"DTM01_PCR_047021_RDN2008_TM33.zip"
m={"dataset":"Tavasci, Luca; Lambertini, Alessandro; Donati, Davide; Girelli, Valentina Alena (2023), georeferenced 3D model of Campanile di Val Montanaia, University of Bologna","doi":"https://doi.org/10.6092/unibo/amsacta/7377","paper":"https://doi.org/10.3390/rs15194854","license":"CC BY 4.0","license_url":"https://creativecommons.org/licenses/by/4.0/","survey_date":"2022-07-18","source_crs":"ITRF2014 projected UTM zone 33N EPSG:32633 as published; vertical datum not specified in deposit","files":{},"scope":"actual pinnacle and immediate surroundings, not the whole range; no production integration"}
m["files"]["mesh_archive"]=download(source_url,src,174504578,"171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638")
m["files"]["readme"]=download(readme_url,readme,71049,"a9ae99863ffcb1dd8237a0f51b39dac1f83e98d7a5cfcec398398b1b87dd7790")
assert hashlib.md5(src.read_bytes()).hexdigest()=="0d1beaf724f33eea5db8604635471687"
m["files"]["mesh_archive"]["provider_md5"]="0d1beaf724f33eea5db8604635471687"
m["files"]["DTM_archive"]=download(dtm_url,dtm,29106544,"6c015aa53a5d3804603b63816351fe3b9044ea9045124e1cd5109c5dbe506e9e")
m["DTM_license"]="Friuli-Venezia Giulia regional IODL 2.0, attribution; separate licensed input"
# Reconstruct the identical existing measured grid, no new terrain fit.
gdal.UseExceptions();osr.UseExceptions();s=osr.SpatialReference();s.ImportFromEPSG(6708);s.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER);w=s.ExportToWkt();paths=[]
with zipfile.ZipFile(dtm) as z:
    names=sorted(n for n in z.namelist() if n.lower().endswith(".asc"));assert len(names)==4
    for name in names:
        b=z.read(name);path="/vsimem/"+pathlib.Path(name).name;gdal.FileFromMemBuffer(path,b);d=gdal.Open(path);v=path+".vrt";gdal.Translate(v,d,format="VRT",outputSRS=w);paths.append(v)
E0,E1,N0,N1=305000,307600,5138900,5141500
r=gdal.Warp("",paths,format="MEM",outputBounds=(E0-.5,N0-.5,E1+.5,N1+.5),xRes=1,yRes=1,srcNodata=-9999.9,dstNodata=-9999.9,srcSRS=w,dstSRS=w,resampleAlg="bilinear",outputType=gdal.GDT_Float32)
h=r.ReadAsArray().astype("<f4");assert h.shape==(2601,2601) and np.isfinite(h).all() and (h>-9000).all()
hashh=hashlib.sha256(h.tobytes()).hexdigest();assert hashh=="cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8",hashh
m["DTM_original_game_grid_sha256"]=hashh
print("EXACT EXISTING DTM",hashh,flush=True)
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
@njit(cache=False)
def upper(Q,F,H,W):
    zbuf=np.full((H,W),-1.e9,np.float32)
    for k in range(len(F)):
        a,b,c=Q[F[k,0]],Q[F[k,1]],Q[F[k,2]]
        x0=max(0,int(np.ceil(min(a[0],b[0],c[0]))));x1=min(W-1,int(np.floor(max(a[0],b[0],c[0]))));y0=max(0,int(np.ceil(min(a[1],b[1],c[1]))));y1=min(H-1,int(np.floor(max(a[1],b[1],c[1]))))
        den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(den)<1e-10:continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                u=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/den
                v=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/den
                if u>=-1e-6 and v>=-1e-6 and u+v<=1.000001:
                    d=u*a[2]+v*b[2]+(1-u-v)*c[2]
                    if d>zbuf[y,x]:zbuf[y,x]=d
    return zbuf
emin=int(np.floor(e.min()));emax=int(np.ceil(e.max()));nmin=int(np.floor(n.min()));nmax=int(np.ceil(n.max()))
assert E0<emin<emax<E1 and N0<nmin<nmax<N1
W=emax-emin+1;H=nmax-nmin+1;Q=np.c_[e-emin,nmax-n,X[:,2]]
Z=upper(Q,F,H,W)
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
board.save(out/"actual-source-registration-board.jpg",quality=92)
# True original textured triangles, orthographic source-only inspection with software z-buffer.
# Use original UV and source texture (resampled only for preview); no generated material.
tex=tex_im.copy();tex.thumbnail((8192,8192));tex=np.ascontiguousarray(np.asarray(tex))
@njit(cache=False)
def render(Q,F,TF,T,tex,H,W):
    zbuf=np.full((H,W),-1.e9,np.float32);im=np.zeros((H,W,3),np.uint8);im[:,:,:]=24
    for k in range(len(F)):
        a,b,c=Q[F[k,0]],Q[F[k,1]],Q[F[k,2]]
        aa,bb,cc=T[TF[k,0]],T[TF[k,1]],T[TF[k,2]]
        x0=max(0,int(np.ceil(min(a[0],b[0],c[0]))));x1=min(W-1,int(np.floor(max(a[0],b[0],c[0]))));y0=max(0,int(np.ceil(min(a[1],b[1],c[1]))));y1=min(H-1,int(np.floor(max(a[1],b[1],c[1]))))
        den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(den)<1e-10:continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                u=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/den
                v=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/den
                if u>=-1e-6 and v>=-1e-6 and u+v<=1.000001:
                    t=1-u-v;d=u*a[2]+v*b[2]+t*c[2]
                    if d>zbuf[y,x]:
                        zbuf[y,x]=d;tu=u*aa[0]+v*bb[0]+t*cc[0];tv=u*aa[1]+v*bb[1]+t*cc[1]
                        i=min(tex.shape[1]-1,max(0,int(tu*(tex.shape[1]-1)+.5)));j=min(tex.shape[0]-1,max(0,int((1-tv)*(tex.shape[0]-1)+.5)))
                        im[y,x,0]=tex[j,i,0];im[y,x,1]=tex[j,i,1];im[y,x,2]=tex[j,i,2]
    return im,zbuf
source_views=[];center=(X.min(0)+X.max(0))/2;local=X-center
for k,eye in enumerate(([1.,-1.,.15],[-1.,.65,.18])):
    dv=np.asarray(eye);dv/=np.linalg.norm(dv);right=np.cross([0,0,1.],dv);right/=np.linalg.norm(right);up=np.cross(dv,right)
    P=np.c_[local@right,local@up,local@dv];pmin=P.min(0);pmax=P.max(0);scale=min(1030/(pmax[0]-pmin[0]),880/(pmax[1]-pmin[1]));Q=np.c_[600+(P[:,0]-(pmin[0]+pmax[0])/2)*scale,480-(P[:,1]-(pmin[1]+pmax[1])/2)*scale,P[:,2]]
    im,zb=render(Q,F,TF,T,tex,960,1200);Image.fromarray(im).save(out/f"actual-original-textured-view-{k}.jpg",quality=94)
    source_views.append({"view":k,"coverage_pixels":int((zb>-1e8).sum()),"camera_direction_from_center":dv.tolist(),"full_original_triangles_submitted":len(F),"preview_texture_size":list(tex.shape[:2][::-1])})
    print("SOURCE_VIEW",source_views[-1],flush=True)
m["actual_source_views"]=source_views
board=Image.new("RGB",(1600,680),(18,24,28));bd=ImageDraw.Draw(board)
for k in range(2):
    im=Image.open(out/f"actual-original-textured-view-{k}.jpg").resize((800,640));board.paste(im,(k*800,40));bd.text((k*800+8,7),"ACTUAL original 2022 Univ. Bologna textured triangles; source-only software projection, CC BY4.0",fill="white")
board.save(out/"original-textured-montanaia-board.jpg",quality=93)
(out/"SOURCES.json").write_text(json.dumps(m,indent=2,allow_nan=False)+"\n")
(out/"NOTICE.md").write_text("Tavasci, Luca; Lambertini, Alessandro; Donati, Davide; Girelli, Valentina Alena (2023), University of Bologna, Georeferenced 3D model of the rock pinnacle Campanile di Val Montanaia from Structure from Motion, DOI 10.6092/unibo/amsacta/7377, CC BY 4.0 https://creativecommons.org/licenses/by/4.0/. Source original archive unmodified. Derivatives: geographic horizontal CRS conversion and separately measured empirical vertical cross-survey comparison, original UV texture projected in software. Original RAFVG LiDAR DTM independently licensed IODL2.0 with attribution. Source only, no game integration, no calibrated vertical datum claim or whole-range model.")
print("FINAL SOURCE PROOF",json.dumps({"registration":q,"mesh":m["original_mesh"],"views":source_views}),flush=True)
