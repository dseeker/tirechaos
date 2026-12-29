import pathlib,numpy as np,math,json,hashlib,sys
p=pathlib.Path(sys.argv[1] if len(sys.argv)>1 else "godot/assets/skies/kloofendal_43d_clear_puresky.hdr")
raw=p.read_bytes()
with p.open("rb") as f:
 header=[]
 while True:
  l=f.readline();header.append(l)
  if l==b'\n':break
 spec=f.readline().split();assert spec[0]==b'-Y' and spec[2]==b'+X';h,w=int(spec[1]),int(spec[3]);out=np.empty((h,w,4),np.uint8)
 for y in range(h):
  a,b,c,d=f.read(4);assert (a,b,(c<<8)|d)==(2,2,w)
  for ch in range(4):
   i=0
   while i<w:
    count=f.read(1)[0]
    if count>128:
     count-=128;v=f.read(1)[0];out[y,i:i+count,ch]=v
    else:
     out[y,i:i+count,ch]=np.frombuffer(f.read(count),dtype=np.uint8)
    i+=count
 assert f.read()==b''
x=out[:,:,:3].astype(np.float32)*np.ldexp(1.0,out[:,:,3].astype(np.int32)-136)[...,None]
weight=np.array([.2126,.7152,.0722]);L=x@weight
theta=(np.arange(h)+.5)/h*np.pi;phi=(np.arange(w)+.5)/w*2*np.pi;solid=np.sin(theta)[:,None]*(np.pi/h)*(2*np.pi/w);Y=np.cos(theta)[:,None]
clamped=x*np.minimum(1,2.8/np.maximum(np.max(x,2),1e-3))[...,None];lc=clamped@weight
idx=np.unravel_index(L.argmax(),L.shape)
I0=float(np.sum(np.where(Y>0,L*Y*solid,0)));I1=float(np.sum(np.where(Y>0,lc*Y*solid,0)))
q={"actual_file":str(p),"sha256":hashlib.sha256(raw).hexdigest(),"size":[w,h],"actual_scene_Hdr_pixel_linear_rgb":True,"luma_quantiles_all_sky":np.quantile(L,[0,.1,.25,.5,.75,.9,.95,.99,.999,1.]).tolist(),"upper_hemisphere_integral_raw_relative":I0,"upper_hemisphere_integral_after_actual_shader_rgb_ceiling_relative":I1,"authored_background_multiplier":13000*.86,"indicative_upper_hemisphere_illuminance_lux_if_physical_multiplier_applies_to_diffuse":I1*13000*.86,"not_measured_actual_godot_ibl":True,"brightest_source_texel_row_col":list(map(int,idx)),"brightest_source_texel_raw_luma":float(L[idx]),"source_uv_at_peak":[float((idx[1]+.5)/w),float((idx[0]+.5)/h)],"source_equirect_elevation_deg":float(90-theta[idx[0]]*180/np.pi),"orientation_note":"Horizontal angle requires Godot SKY_COORDS convention and actual sky shader test; no sun alignment claim."}
print(json.dumps(q,indent=2))

