import sys,io,hashlib,json,numpy as np,math,cv2
from pathlib import Path
from scipy.ndimage import map_coordinates,minimum_filter
from PIL import Image,ImageOps,ImageDraw
from scipy.optimize import differential_evolution
from scipy.ndimage import median_filter,gaussian_filter
class Folder:
    def __init__(self,path):self.path=Path(path)
    def read(self,s):return (self.path/s).read_bytes()
ob,co,ov=map(Folder,sys.argv[1:4]);out=Path(sys.argv[4]);out.mkdir(parents=True,exist_ok=True)
assert hashlib.sha256(co.read("assets/height.f32")).hexdigest()=="e00e294533cd3233a307b812ed9f1b0565cb742db6617b8a3157b0c48a03b39d"
assert hashlib.sha256(ob.read("height-east.f32")).hexdigest()=="675acfebe5b55b9b18e8fdb34f1258becc301262b0e308fb932a93da4f389781"
assert hashlib.sha256(co.read("assets/SOURCES.json")).hexdigest()=="c40e40fc139256305a69fb7f448ccf669ff2a68185ef96dd959892ce41400807"
assert hashlib.sha256(ov.read("assets/SOURCES.json")).hexdigest()=="7ac28529c7a32624fcd5b83219a21bdd0aecb805000399dedf07f673e66e7044"
assert hashlib.sha256(ob.read("originals/olaf2_01.jpg")).hexdigest()=="f996d26842cab3ab87ef37b44b8dcbb8ffb6f9587ceaaf46b96de9b5512e6104"
assert hashlib.sha256(ob.read("originals/olaf2_02.jpg")).hexdigest()=="706407fe04832498576e7f4b17a6eb6be8b56512a8f96bbee2356921f96a1939"
assert hashlib.sha256(ob.read("originals/olaf2_06.jpg")).hexdigest()=="776bc0a2463cf21264b73fb69da5c842320311be8189feb5b39bc2dbbf7605b0"
m=json.loads(ob.read("SOURCES.json"));w=np.frombuffer(co.read("assets/height.f32"),dtype="<f4").reshape(2048,2048);e=np.frombuffer(ob.read("height-east.f32"),dtype="<f4").reshape(2048,2048);assert np.array_equal(w[:,1024:],e[:,:1024])
hc=np.concatenate([w,e[:,1024:]],axis=1);z=hc.reshape(1024,2,1536,2).mean((1,3));yy,xx=np.indices(z.shape,dtype=np.float32);X=xx+.5;Y=1024-yy-.5;E0,N0=365774.,7649630.
ovm=json.loads(ov.read("assets/SOURCES.json"))["areas"][0];o=np.frombuffer(ov.read("assets/overview-4480m/height.f32"),dtype="<f4").reshape(560,560);oy,ox=np.indices(o.shape,dtype=np.float32);OX=ovm["bbox"][0]-E0+(ox+.5)*8;OY=ovm["bbox"][3]-N0-(oy+.5)*8;outside=(OX<0)|(OX>=1536)|(OY<0)|(OY>=1024)
maxi=np.unravel_index(hc.argmax(),hc.shape);peak=np.array([(maxi[1]+.5)*.5,1024-(maxi[0]+.5)*.5,hc[maxi]],float);print("peak",peak,flush=True)
BINS=7200;angles=np.arange(BINS)*360/BINS
def horizon(cam):
    hor=np.full(BINS,-90.,dtype=np.float32)
    for x,y,h in [(X,Y,z),(OX[outside],OY[outside],o[outside])]:
        dx=x-cam[0];dy=y-cam[1];r=np.hypot(dx,dy);mask=r>40
        az=np.degrees(np.arctan2(dx,dy))%360;idx=np.rint(az*BINS/360).astype(np.int32)%BINS;elev=np.degrees(np.arctan2(h-cam[2],r))
        np.maximum.at(hor,idx[mask],elev[mask])
    good=hor>-89
    return np.interp(angles,angles[good],hor[good],period=360)
def basis(ya,pi,ro):
    a,b,c=np.radians([ya,pi,ro]);f=np.array([np.sin(a)*np.cos(b),np.cos(a)*np.cos(b),np.sin(b)]);rr=np.array([np.cos(a),-np.sin(a),0.]);u=np.cross(rr,f);return f,rr*np.cos(c)+u*np.sin(c),-rr*np.sin(c)+u*np.cos(c)
def rays(param,px,py,W,H):
    ya,pi,ro,ff=param;f,r,u=basis(ya,pi,ro);fp=24.*np.hypot(W,H)/43.2666153*ff
    return f[None,:]+((px-W/2)/fp)[:,None]*r[None,:]-((py-H/2)/fp)[:,None]*u[None,:]
def proj(param,cam,pts,W,H):
    f,r,u=basis(*param[:3]);v=pts-cam;d=v@f;fp=24.*np.hypot(W,H)/43.2666153*param[3]
    return np.array([W/2+(v@r)/d*fp,H/2-(v@u)/d*fp]).T,d
def fit(photo):
    i=photo["id"];im=ImageOps.exif_transpose(Image.open(io.BytesIO(ob.read("originals/olaf2_"+i+".jpg")))).convert("RGB");im=im.resize((768,576));a=np.asarray(im,dtype=np.float32);W,H=im.size
    blue=(a[:,:,2]>135)&(a[:,:,2]>a[:,:,0]+40)&(a[:,:,2]>a[:,:,1]+10)
    sky=np.argmax(~blue,axis=0);sky=median_filter(sky,size=9)
    px=np.arange(W,dtype=float);py=sky.astype(float)
    valid=(px>W*.055)&(px<W*.945)&(py>10)&(py<H*.75)&(blue[:5].mean(0)>.8)
    train=valid&((px.astype(int)//48)%3!=1);test=valid&~train
    cam=np.array([photo["camera_E_N_EPSG2975"][0]-E0,photo["camera_E_N_EPSG2975"][1]-N0,photo["actual_current_source_ground_m"]+1.6])
    hor=horizon(cam)
    def res(par,mask):
        ray=rays(par,px[mask],py[mask],W,H);az=np.degrees(np.arctan2(ray[:,0],ray[:,1]))%360;el=np.degrees(np.arctan2(ray[:,2],np.hypot(ray[:,0],ray[:,1])));return el-np.interp(az,angles,hor,period=360)
    def loss(par):
        e=np.abs(res(par,train));return (np.where(e<.35,e*e,.7*e-.1225)).mean()+.035*(par[3]-1)**2+.0002*par[2]**2
    opt=differential_evolution(loss,[(200,330),(-40,12),(-10,10),(.82,1.18)],seed=23,popsize=14,maxiter=180,tol=.0000001,polish=True)
    param=opt.x;err=np.abs(res(param,test));fit_err=np.abs(res(param,train));ppeak,d=proj(param,cam,peak[None,:],W,H)
    print("FIT",i,"cam",cam,"param",param,"loss",opt.fun,"fit median/p90",np.percentile(fit_err,[50,90]),"heldout",np.percentile(err,[50,90]),"peak",ppeak,"n",test.sum(),flush=True)
    # show observed and source skyline reconstructed at best calibrated camera
    az=np.radians(angles);el=np.radians(hor);v=np.stack([np.sin(az)*np.cos(el),np.cos(az)*np.cos(el),np.sin(el)],axis=1);q,depth=proj(param,np.zeros(3),v,W,H)
    ddraw=ImageDraw.Draw(im);last=None
    for j in range(len(q)):
        ux,uy=q[j];ok=depth[j]>0 and -5<ux<W+5 and -5<uy<H+5
        if ok and last is not None and np.linalg.norm(q[j]-last)<10:ddraw.line((tuple(last),tuple(q[j])),fill=(255,185,0),width=2)
        last=q[j] if ok else None
    for j in range(0,W,7):
        if test[j]:ddraw.ellipse((j-1,sky[j]-1,j+1,sky[j]+1),fill=(0,240,240))
    ddraw.ellipse((ppeak[0,0]-4,ppeak[0,1]-4,ppeak[0,0]+4,ppeak[0,1]+4),fill="red")
    return im,param,cam,{"train_deg":np.percentile(fit_err,[50,90]).tolist(),"heldout_deg":np.percentile(err,[50,90]).tolist(),"heldout_n":int(test.sum()),"camera_local":cam.tolist(),"parameters":param.tolist()}

def first_hit(cam,ray):
    dr=ray/np.hypot(ray[0],ray[1]); t=np.arange(.5,1750,.75); p=cam+t[:,None]*dr
    def height(p):return map_coordinates(hc,[(1024-p[:,1])*2-.5,p[:,0]*2-.5],order=1,mode="constant",cval=-1.e6)
    d=p[:,2]-height(p);hit=np.flatnonzero(d<=0)
    if not len(hit):return None
    k=hit[0]
    if k==0 or t[k]<80:return None
    lo,hi=t[k-1],t[k]
    for _ in range(10):
        md=(lo+hi)/2.;q=(cam+md*dr)[None,:]
        if q[0,2]>height(q)[0]:lo=md
        else:hi=md
    p=cam+hi*dr
    if not (1<p[0]<1535 and 1<p[1]<1023):return None
    return p
board=Image.new("RGB",(1536,2*630),(20,23,26));draw=ImageDraw.Draw(board)
fits={};metrics={"source_manifests":{n:hashlib.sha256(a.read(s)).hexdigest() for n,a,s in [("oblique",ob,"SOURCES.json"),("west",co,"assets/SOURCES.json"),("overview",ov,"assets/SOURCES.json")]},"skyline":{},"registration_model":"Consumer camera EXIF position + actual ground 1.6m; four estimated orientation/focal terms using measured skyline, independent held-out columns; not calibrated survey."}
for i,p in enumerate(m["original_photographs"]):
    im,param,cam,qa=fit(p);key=p["id"];fits[key]=(param,cam);metrics["skyline"][key]=qa;x=i%2*768;y=i//2*630
    board.paste(im,(x,y+34));draw.text((x+4,y+2),f"Actual Olaf2 photo {key} CC BY-SA4 / orange source skyline / cyan held-out / red Bory summit",fill="white")
    im.save(out/f"skyline-{key}.jpg",quality=92)
board.save(out/"registration-skyline-board.jpg",quality=91)
def photo(key):
    return np.asarray(ImageOps.exif_transpose(Image.open(io.BytesIO(ob.read("originals/olaf2_"+key+".jpg")))).convert("RGB").resize((1024,768)),dtype=np.uint8)
W,H=1024,768
def mask(a):
    blue=(a[:,:,2].astype(float)>135)&(a[:,:,2].astype(float)>a[:,:,0].astype(float)+40)&(a[:,:,2].astype(float)>a[:,:,1].astype(float)+10)
    sky=median_filter(np.argmax(~blue,axis=0),size=9)
    yy,xx=np.indices((H,W));return ((yy>sky[None,:]+30)&(yy<H*.87)&(xx>W*.05)&(xx<W*.95)).astype(np.uint8)*255
sift=cv2.SIFT_create(nfeatures=4000)
a,b=photo("01"),photo("02");ka,da=sift.detectAndCompute(cv2.cvtColor(a,cv2.COLOR_RGB2GRAY),mask(a));kb,db=sift.detectAndCompute(cv2.cvtColor(b,cv2.COLOR_RGB2GRAY),mask(b))
matcher=cv2.BFMatcher();forward=matcher.knnMatch(da,db,k=2);reverse=matcher.knnMatch(db,da,k=2)
rev={x.queryIdx:x.trainIdx for x,y in reverse if x.distance<.75*y.distance}
pairs=[(ka[x.queryIdx].pt,kb[x.trainIdx].pt) for x,y in forward if x.distance<.75*y.distance and rev.get(x.trainIdx)==x.queryIdx]
p1,p2=np.array(pairs,dtype=float).transpose(1,0,2)
pa,ca=fits["01"];pb,cb=fits["02"];world=[];actual=[];observed=[]
for u,v,ray in zip(p1,p2,rays(pa,p1[:,0],p1[:,1],W,H)):
    hit=first_hit(ca,ray)
    if hit is not None:world.append(hit);actual.append(v);observed.append(u)
world=np.array(world);actual=np.array(actual);observed=np.array(observed)
assert len(world)>=20,"Too few independent natural interior matches"
pred,depth=proj(pb,cb,world,W,H);errors=np.linalg.norm(pred-actual,axis=1)
# Cross-view interior features are wholly independent of both skyline fits; no refit here.
q={"reciprocal_sift":len(pairs),"actual_first_source_hits_80m_plus":len(world),"heldout_pixel_median_p90":np.percentile(errors,[50,90]).tolist(),"within_10px":int((errors<=10).sum()),"p90_range_m":float(np.percentile(np.linalg.norm(world-ca,axis=1),90)),"resolution":[W,H]}
metrics["heldout_crossview"]=q
print("CROSSVIEW",json.dumps(q),flush=True)
ims=Image.fromarray(b);d=ImageDraw.Draw(ims)
for k in np.linspace(0,len(world)-1,min(len(world),120),dtype=int):
    u,v=actual[k],pred[k];d.line((tuple(u),tuple(v)),fill=(255,155,0),width=1);d.ellipse((u[0]-2,u[1]-2,u[0]+2,u[1]+2),fill=(0,240,240))
ims.save(out/"independent-interior-photo02.jpg",quality=93)
# Conservative only: actual measured 1m west terrain cells, steep/facing both cameras,
# nearest full-source visibility and mutual photo-color agreement. Unknown is alpha=0.
points=np.column_stack([X.ravel(),Y.ravel(),z.ravel()]);gy,gx=np.gradient(z)
normal=np.stack([-gx,gy,np.ones_like(z)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
slope=normal[:,:,2].ravel()<.75
def visible(p,c,im):
    pix,depth=proj(p,c,points,W,H);u,v=pix.T;inside=(depth>80)&(u>W*.04)&(u<W*.96)&(v>H*.04)&(v<H*.90)
    ix=np.clip(np.rint(u),0,W-1).astype(int);iy=np.clip(np.rint(v),0,H-1).astype(int)
    zb=np.full(W*H,np.inf);np.minimum.at(zb,(iy[inside]*W+ix[inside]),depth[inside]);zb=minimum_filter(zb.reshape(H,W),size=3)
    face=(np.sum(normal.reshape(-1,3)*(c-points),axis=1)/np.linalg.norm(c-points,axis=1))>.2
    valid=inside&face&slope&(depth<=zb[iy,ix]+np.maximum(1.,.003*depth))&(mask(im)[iy,ix]>0)
    return valid,im[iy,ix]
ma,ra=visible(pa,ca,a);mb,rb=visible(pb,cb,b);both=ma&mb&(points[:,0]<1024)
la=ra.mean(1);lb=rb.mean(1);count=int(both.sum())
r=float(np.corrcoef(la[both],lb[both])[0,1]) if count>100 else 0
gain=float(np.median(la[both])/max(1,np.median(lb[both]))) if count>100 else 1
agree=np.abs(la-lb*gain)<22
valid=both&agree
metrics["coverage_before_gate"]={"seen_steep_both_west_cells":count,"luma_corr":r,"luma_gain_for_agreement_only":gain,"same_luma_22_count":int(valid.sum())}
# Raster output requires independent geometry gate, not smooth-looking art.
approved=(len(world)>=50 and q["heldout_pixel_median_p90"][0]<=8 and q["heldout_pixel_median_p90"][1]<=20 and count>500 and r>.6)
witness=[]
if approved:
    ix=np.flatnonzero(valid)
    for k in ix[np.linspace(0,len(ix)-1,min(250,len(ix)),dtype=int)]:
        for p,c in ((pa,ca),(pb,cb)):
            uv,_=proj(p,c,points[k:k+1],W,H);h=first_hit(c,rays(p,uv[:,0],uv[:,1],W,H)[0])
            witness.append(float(np.linalg.norm(h-points[k])) if h is not None else 1000.)
    metrics["actual_visibility_witness_m"]=np.percentile(witness,[50,90]).tolist();approved=metrics["actual_visibility_witness_m"][1]<=6
metrics["role_map_approved"]=bool(approved)
if approved:
    rgba=np.zeros((1024,1536,4),np.uint8);rgba.reshape(-1,4)[valid,:3]=ra[valid];rgba.reshape(-1,4)[valid,3]=255
    role=rgba[:,:1024];Image.fromarray(role).save(out/"west-wall-source-color-rgba.png");metrics["role_map"]={"bbox_epsg2975":[365774,7649630,366798,7650654],"pixel_m":1,"valid_cells":int(valid.sum()),"description":"Photo 01 source RGB including illumination; unknown transparent; not calibrated albedo or true stratigraphy."}
else:
    metrics["rejection"]="Independent cross-view alignment or conservative visibility/coverage gate did not pass. No wall texture emitted."
metrics["photos_license"]="CC BY-SA 4.0, Olaf2 (Olaf Meister), Wikimedia Commons, Krater Dolomieu 2024 01/02/06. All photo-derived outputs retain this license. IGN terrain Open Licence 2.0 separately."
(out/"REGISTRATION.json").write_text(json.dumps(metrics,indent=2,allow_nan=False)+"\n")
(out/"NOTICE.md").write_text("Photo originals and derivatives: Olaf2 (Olaf Meister), Wikimedia Commons, CC BY-SA 4.0 https://creativecommons.org/licenses/by-sa/4.0/. Originals https://commons.wikimedia.org/wiki/File:Krater_Dolomieu_2024_01.jpg , https://commons.wikimedia.org/wiki/File:Krater_Dolomieu_2024_02.jpg , https://commons.wikimedia.org/wiki/File:Krater_Dolomieu_2024_06.jpg . Changes: resized, estimated camera projection, annotations, optional sampled RGBA. IGN LiDAR HD terrain: IGN Open Licence 2.0, distinct source. No calibrated survey or production game claim.")
print(json.dumps(metrics,indent=2),flush=True)
