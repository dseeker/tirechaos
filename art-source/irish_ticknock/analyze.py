import numpy as np, pathlib,json,math,sys
from PIL import Image,ImageDraw
D=pathlib.Path(__file__).parent
def read_rgbe(path):
 with open(path,'rb') as f:
  while f.readline().strip():pass
  axis=f.readline().split();h,w=int(axis[1]),int(axis[3]);out=np.zeros((h,w,4),np.uint8)
  for y in range(h):
   a=f.read(4);assert a[:2]==b'\x02\x02' and a[2]*256+a[3]==w,(y,a)
   for c in range(4):
    x=0
    while x<w:
     n=f.read(1)[0]
     if n>128:
      k=n-128;out[y,x:x+k,c]=f.read(1)[0];x+=k
     else:
      assert n;out[y,x:x+n,c]=np.frombuffer(f.read(n),np.uint8);x+=n
  assert not f.read(1)
 return out
raw=read_rgbe(D/'ticknock_04_2k.hdr');h,w,_=raw.shape
rgb=raw[:,:,:3].astype(np.float64)*np.exp2(raw[:,:,3:4].astype(np.int32)-136)
l=rgb@np.array([.2126,.7152,.0722]);az=(np.arange(w)+.5)*2*np.pi/w;el=np.pi/2-(np.arange(h)+.5)*np.pi/h
azm,elm=np.meshgrid(az,el);u=np.stack([np.sin(azm)*np.cos(elm),np.sin(elm),-np.cos(azm)*np.cos(elm)],axis=-1)
weights=np.cos(elm);upper=elm>0.;sky_clear=elm>np.radians(12)
i=np.unravel_index(np.argmax(np.where(sky_clear,l,-1)),l.shape);v=u[i];mu=u@v;angle=np.degrees(np.arccos(np.clip(mu,-1,1)))
def normdir(v):v=v/np.linalg.norm(v);return [(math.degrees(math.atan2(v[0],-v[2]))+360)%360,math.degrees(math.asin(v[1]))]
regions={}
for ang in [1,2,4,8,12,20,45]:
 m=angle<=ang;bright=upper&m;rest=upper&~m
 hweight=weights*np.maximum(0,u[:,:,1]);rgbdir=(rgb[bright]*hweight[bright,None]).sum(axis=0);rgbdiff=(rgb[rest]*hweight[rest,None]).sum(axis=0)
 vector=(u[bright]*(l[bright]*weights[bright])[:,None]).sum(axis=0)
 regions[ang]={'dir_az_el_deg':normdir(vector),'integrated_direct_horizontal_RGB':rgbdir.tolist(),'integrated_diffuse_horizontal_RGB':rgbdiff.tolist(),'ratio':float((rgbdir@[.2126,.7152,.0722])/(rgbdiff@[.2126,.7152,.0722])),'peak':float(l[i])}
q=[]
for elev in [0,2,4,6,8,10,12,15,20,30,45,60,80]:
 y=round((90-elev)/180*h-.5);r=rgb[y];lum=l[y];q.append({'elevation':elev,'median_RGB':np.median(r,axis=0).tolist(),'luma_p05_p50_p95':np.percentile(lum,[5,50,95]).tolist()})
print(json.dumps({'size':[w,h],'max_peak':{'pixel':[int(i[1]),int(i[0])],'az_el':normdir(v),'rgb':rgb[i].tolist(),'lum':float(l[i])},'upper_luma_p10_50_90_99':[float(x) for x in np.percentile(l[upper],[10,50,90,99])],'cone_relative':regions,'rows':q},indent=2))
# photographic source orientation preview, not game; a single display exposure
# is for inspection only. No edit to source bytes.
m=rgb/(1+rgb);out=(np.clip(m,0,1)**(1/2.2)*255).astype(np.uint8)
im=Image.fromarray(out).resize((1600,800));d=ImageDraw.Draw(im)
for e in [0,4,8,12,20]:
 y=round((90-e)/180*800);d.line((0,y,1599,y),fill='red',width=1);d.text((3,y-10),str(e)+' deg',fill='white')
im.save(D/'source-angular-review.jpg',quality=95)
