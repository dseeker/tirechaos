import numpy as np,pathlib,math,hashlib,json
from scipy.ndimage import maximum_filter1d,minimum_filter1d,uniform_filter1d,distance_transform_edt
from PIL import Image,ImageDraw
D=pathlib.Path(__file__).parent
# Read exact Radiance encoded source rays, unchanged for source-valid sky.
exec((D/'analyze.py').read_text().split('raw=read_rgbe')[0])
raw=read_rgbe(D/'ticknock_04_2k.hdr');h,w,_=raw.shape
rgb=raw[:,:,:3].astype(np.float64)*np.exp2(raw[:,:,3:4].astype(np.int32)-136)
l=rgb@np.array([.2126,.7152,.0722]);y=np.arange(h)[:,None]
# Measured sky minimum and physical skylines are well separated in this
# HDR. Find highest dark ground/vegetation below +31 degrees. Require
# 2+ of 5 vertical samples to reject one-pixel source noise.
dark=(l<.15).astype(np.float64)
bad=uniform_filter1d(dark,size=5,axis=0,mode='nearest')>=.4
bad[:335]=False;bad[515:]=True
edge=np.argmax(bad,axis=0)
# Conservative 3-pixel angular halo, then 0.9 degree safety (5 pixels).
edge=minimum_filter1d(edge,size=31,mode='wrap')-16
# Preserve original v3 measured optical reference; calculate a conservative
# two-dimensional angular feather entirely inside known source sky.
old_blend=np.clip((edge[None,:]-y)/36.,0,1);old_blend=old_blend*old_blend*(3-2*old_blend)
safe=y<edge[None,:]
pad=96
# Source texels carry equal lat/lon angular increments; cos(18deg)
# approximates local angular horizontal spacing across the skyline zone.
# Periodic azimuth avoids a seam at the source panorama wrap.
dist=distance_transform_edt(np.pad(safe,((0,0),(pad,pad)),mode="wrap"),sampling=(1.,math.cos(math.radians(18.))))[:,pad:-pad]
blend=np.clip(dist/48.,0,1);blend=blend*blend*(3-2*blend)
assert not np.any((blend>0)&(~safe))
# Estimate actual low altitude (4–8 degree) unobstructed sky radiance
# from source rays with no landscape, and actual lower ground median.
el=90-(np.arange(h)+.5)*180/h
low=(el[:,None]>=9)&(el[:,None]<=16)&(old_blend>=.999)
horizon=np.median(rgb[low],axis=0)
ground=np.median(rgb[(el>=-55)&(el<=-25)],axis=(0,1))
# Dataset full HDR contains actual ground far darker than skylight; use
# measured median below tangent direction, continuous aerial extinction.
# The below-horizon fill is an explicit synthetic optical continuation,
# never claimed as real source photograph or physical terrain.
below=np.clip((-el)/65.,0,1);below=below*below*(3-2*below)
# Smooth neutral optical continuation from the measured sky at two
# actual unobstructed elevation bands; no vertical source-row stretching
# or azimuth columns. Retained photo rays remain exact.
high=np.median(rgb[(el>=28)&(el<=36)],axis=(0,1))
up=np.clip(el/32.,0,1);up=up*up*(3-2*up)
near=horizon[None,:]*(1-up[:,None])+high[None,:]*up[:,None]
aerial=near[:,None,:]*(1-below[:,None,None])+ground[None,None,:]*below[:,None,None]
linear=rgb*blend[:,:,None]+aerial*(1-blend[:,:,None])
def encode_rgb(v):
 p=np.max(v,axis=-1);m,e=np.frexp(p);scale=np.zeros_like(p);np.divide(m*256.,p,out=scale,where=p>0)
 q=np.clip(np.floor(v*scale[:,:,None]),0,255).astype(np.uint8);ee=np.where(p>1e-32,e+128,0).astype(np.uint8)
 return np.concatenate([q,ee[:,:,None]],axis=-1)
derived=encode_rgb(linear);exact=blend>=1.;derived[exact]=raw[exact]
# Deterministic Radiance RLE: encode runs >=4, literal groups <=128.
def row_rle(row):
 out=bytearray();i=0;n=len(row)
 while i<n:
  j=i+1
  while j<n and j-i<127 and row[j]==row[i]:j+=1
  if j-i>=4:out.extend((128+j-i,int(row[i])));i=j;continue
  start=i;i=j
  while i<n and i-start<128:
   j=i+1
   while j<n and j-i<127 and row[j]==row[i]:j+=1
   if j-i>=4:break
   i=min(j,start+128)
  out.append(i-start);out.extend(row[start:i].tolist())
 return out
p=D/'ticknock_04_directional_sky_v4.hdr'
with p.open('wb') as f:
 f.write(f'#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y {h} +X {w}\n'.encode())
 for row in derived:
  f.write(bytes([2,2,w//256,w%256]))
  for c in range(4):f.write(row_rle(row[:,c]))
check=read_rgbe(p);assert np.array_equal(check,derived);assert np.array_equal(check[exact],raw[exact])
def sha(b):return hashlib.sha256(b).hexdigest()
raw_bytes=(D/'ticknock_04_2k.hdr').read_bytes()
old_linear=rgb*old_blend[:,:,None]+aerial*(1-old_blend[:,:,None])
weight=np.where(el>0,np.sin(np.deg2rad(el))*np.cos(np.deg2rad(el)),0.)[:,None,None]
old_ibl=old_linear*np.minimum(1.,2.8/np.maximum(.001,old_linear.max(2)))[:,:,None]
new_ibl=linear*np.minimum(1.,2.8/np.maximum(.001,linear.max(2)))[:,:,None]
old_h=np.sum(old_ibl*weight,axis=(0,1));new_h=np.sum(new_ibl*weight,axis=(0,1));
roi=(el>=0)&(el<=34)
step=lambda b:np.abs(b-np.roll(b,1,axis=1))[roi]
old_steps=step(old_blend);new_steps=step(blend)
extra={"conservative_invalid_positive_count":int(((blend>0)&(~safe)).sum()),"old_exact_rays":int((old_blend>=1.).sum()),"old_exact_retained_count":int(((old_blend>=1.)&(blend>=1.)).sum()),"blend_step_v3_max_p99": [float(old_steps.max()),float(np.quantile(old_steps,.99))],"blend_step_v4_max_p99":[float(new_steps.max()),float(np.quantile(new_steps,.99))],"diffuse_horizontal_integral_relative_v4_vs_v3":(new_h/old_h).tolist(),"two_dimensional_feather_texels":48,"angular_sampling_horizontal_cos18":math.cos(math.radians(18.))}
out={'source_sha256':sha(raw_bytes),'source_md5':hashlib.md5(raw_bytes).hexdigest(),'source_dimensions':[w,h],'derived_sha256':sha(p.read_bytes()),'derived_bytes':p.stat().st_size,'source_exact_rays':int(exact.sum()),'source_exact_upper_fraction':float(exact[:h//2].mean()),'source_nonphoto_continuation_rays':int((~exact).sum()),'visible_horizon_min_max_elev':[(90-(edge.max()+.5)*180/h),(90-(edge.min()+.5)*180/h)],'source_low_sky_horizon_linear_rgb':horizon.tolist(),'source_lower_ground_linear_rgb':ground.tolist(),'source_high_aerial_linear_rgb':high.tolist(),'mask_edge_sha':sha(edge.astype('<u2').tobytes()),'exact_ray_sha':sha(derived[exact].tobytes()),'source_exact_difference_count':int(np.count_nonzero(derived[exact]!=raw[exact]))}
out.update(extra)
print(json.dumps(out,indent=2));(D/'derived-receipt-v4.json').write_text(json.dumps(out,indent=2)+'\n')
# Display actual source and derived sky with same fixed tone mapping.
display=lambda a:(np.clip(a/(1+a),0,1)**(1/2.2)*255).astype(np.uint8)
board=Image.new('RGB',(1400,1450),(20,25,29));dr=ImageDraw.Draw(board)
dr.text((20,10),'Actual Ticknock04 source | CC0 Savva Zakharov | red: conservative measured source horizon',fill='white')
im=Image.fromarray(display(rgb)).resize((1360,680));di=ImageDraw.Draw(im)
xy=[(round(x*1359/(w-1)),round(edge[x]*679/(h-1))) for x in range(w)];di.line(xy,fill='red',width=2)
board.paste(im,(20,30));dr.text((20,724),'Derived 2K original sky rays + explicitly non-photographic aerial continuation; no photographed ground.',fill='white')
board.paste(Image.fromarray(display(linear)).resize((1360,680)),(20,747));board.save(D/'source-sky-derivation-v4-review.jpg',quality=95)
