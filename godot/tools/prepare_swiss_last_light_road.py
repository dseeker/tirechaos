#!/usr/bin/env python3
"""Native road slice from verified official SWISSIMAGE 10cm / swissALTI3D .5m.
Explicitly digitized real track centerline + aerial-image crown candidates,
not surveyed tree positions/heights. No invented/elevation displaced road.
"""
from pathlib import Path
import argparse,hashlib,json,math
import numpy as np
from scipy import ndimage
from PIL import Image,ImageDraw
from prepare_swiss_last_light_slice import get,sha
PATCH=(3520,800,3680,960)
REGION=(3520,800,3680,960)
STEP=.5;N=321
# Manually digitized visible centerline of actual rural forest gravel route
# from official 2022 0.1m COG. Coordinates local +X east, +Z south.
ROAD=np.array([(3528,792),(3540,800),(3547,810),(3555,820),(3560,830),(3565,840),(3570.4,850),(3580.6,860),(3591.6,870),(3603,880),(3615.4,890),(3626,900),(3638,910),(3655.6,920),(3667,925),(3682,932)],float)
# Half-width measured visually along source photo, variable ~1.4–2.1m.
HALF=np.array([1.5,1.5,1.55,1.5,1.55,1.55,1.7,1.7,1.6,1.65,1.65,1.65,1.8,1.9,1.65,1.6])
def distance(x,y):
 d=np.full(np.broadcast(x,y).shape,1e9);w=np.zeros_like(d)
 for i in range(len(ROAD)-1):
  a,b=ROAD[i],ROAD[i+1];v=b-a
  u=np.clip(((x-a[0])*v[0]+(y-a[1])*v[1])/(v@v),0.,1.)
  e=np.hypot(x-a[0]-u*v[0],y-a[1]-u*v[1]);take=e<d
  d=np.minimum(d,e);w=np.where(take,HALF[i]+u*(HALF[i+1]-HALF[i]),w)
 return d,w
def smooth(lo,hi,x):
 u=np.clip((x-lo)/(hi-lo),0,1);return u*u*(3-2*u)
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--cache',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 photo,p=get('photo',a.cache);dem,z=get('height',a.cache)
 x0=int((PATCH[0]-3040)*10);y0=int((PATCH[1]-720)*10);dim=1600
 rgb=photo.ReadAsArray(x0,y0,dim,dim).transpose(1,2,0);assert rgb.shape==(dim,dim,3)
 # Actual image-derived colour/habitat. Use it for classification only;
 # no stretched canopy/shadows are painted onto near ground.
 f=rgb.astype(float)/255.;lum=f@np.array([.2126,.7152,.0722]);green=f[:,:,1]-.65*f[:,:,0]-.35*f[:,:,2]
 x,y=np.meshgrid(PATCH[0]+(np.arange(dim)+.5)*.1,PATCH[1]+(np.arange(dim)+.5)*.1)
 d,w=distance(x,y);road=1-smooth(w-.22,w+.45,d);verge=(1-smooth(w+1,w+5,d))*(1-road)
 # Source vegetation image determines woodland floor vs grassy verges. Road
 # gravel is selected exclusively by its measured footprint, not hue alone.
 greenery=smooth(.008,.045,ndimage.gaussian_filter(green,4))*smooth(.08,.18,ndimage.gaussian_filter(lum,4))
 grass=np.clip(np.maximum(verge*.8,greenery*verge)*(1-road),0,1)
 forest=np.clip(1-road-grass,0,1)
 mask=np.uint8(np.clip(np.stack([road,grass,forest],-1)*255+.5,0,255));Image.fromarray(mask).save(a.out/'road_landcover_10cm.png')
 # Detect green canopy-like local maxima near real forest track (not a tree
 # inventory / DSM). Crown center candidates from actual photo colour+local
 # contrast, enforce clearance measured from real road centerline. Height
 # comes from scale variation rather than claiming source canopy elevation.
 coarse=rgb.reshape(320,5,320,5,3).mean((1,3))/255.
 g=coarse[:,:,1]-.65*coarse[:,:,0]-.35*coarse[:,:,2];l=coarse@np.array([.2126,.7152,.0722])
 score=ndimage.gaussian_filter(g*2.+l*.22,2.1)-ndimage.gaussian_filter(l,8)*.10
 # Local high vegetation responses, 3m nonmaximum window and minimum greenness
 maxima=(score==ndimage.maximum_filter(score,size=7))&(ndimage.gaussian_filter(g,2.0)>.004)&(ndimage.gaussian_filter(l,2.0)>.075)
 yy,xx=np.nonzero(maxima);qx=PATCH[0]+(xx+.5)*.5;qy=PATCH[1]+(yy+.5)*.5;dd,ww=distance(qx,qy)
 accepted=[]
 # Prioritize actual source crowns within 42m road sightlines, then retain
 # enough actual outer stand for forest density. Bound model instance count.
 order=np.argsort(-(score[yy,xx]+.055*np.exp(-dd/32.0)),kind='stable')
 for i in order:
  px,py=float(qx[i]),float(qy[i]);dist=float(dd[i])
  if dist<float(ww[i])+1.1 or min(px-PATCH[0],PATCH[2]-px,py-PATCH[1],PATCH[3]-py)<1.5:continue
  spacing=4.1 if dist<28 else (5.4 if dist<58 else 7.)
  if any((px-r['x'])**2+(py-r['z'])**2<spacing**2 for r in accepted):continue
  # Natural scale variation; independent deterministic from image and coords.
  sample=float(g[yy[i],xx[i]]);seed=int((px*157+py*631)*1000)%10007
  h=9.0+((seed*37)%1000)/1000*7.2
  width=.82+((seed*17)%1000)/1000*.26
  accepted.append({'id':f'SWISS-ROAD-CROWN-{len(accepted):03d}','x':px,'z':py,'height_m':h,'width_scale':width,'yaw_rad':(seed%997)/997*2*math.pi,'road_distance_m':dist,'image_response':float(score[yy[i],xx[i]]),'source_green_response':sample})
  if len(accepted)>=260:break
 assert len(accepted)>=100,"Insufficient actual source canopy responses"
 # Actual 0.5m DTM source cells are pixel-centered +.25; exact physical
 # game grid uses bilinear resampling to world post lattice, no road shaping.
 src=dem.ReadAsArray().astype(np.float64);assert np.all(np.isfinite(src)) and np.all(src!=-9999)
 x=(np.arange(N)*STEP+PATCH[0]-3040)/.5-.5;y=(np.arange(N)*STEP+PATCH[1]-720)/.5-.5
 i=np.floor(x).astype('int32');j=np.floor(y).astype('int32');u=x-i;v=y-j
 h=(src[j[:,None],i[None,:]]*(1-u)+src[j[:,None],i[None,:]+1]*u)*(1-v[:,None])+(src[j[:,None]+1,i[None,:]]*(1-u)+src[j[:,None]+1,i[None,:]+1]*u)*v[:,None]
 (h-1000.).astype('<f4').tofile(a.out/'road_dtm_50cm.bin')
 # Source-derived 3D grass/understory distribution points: runtime variants
 # sample their exact mask; do not make a procedural flat random field.
 summary={'attribution':'©swisstopo','source_inputs':[p,z],'region_xz':list(REGION),'source_photo_gsd_m':.1,'dtm_m':.5,'native_dtm_grid_shape':[N,N],'micro':[53,38],'source_dtm_sha256':sha(a.out/'road_dtm_50cm.bin'),'landcover_sha256':sha(a.out/'road_landcover_10cm.png'),'landcover_raw_sha256':hashlib.sha256(mask.tobytes()).hexdigest(),'road_centerline_xz':ROAD.tolist(),'road_half_width_m':HALF.tolist(),'road_label':'manual digitization of actual photographed forest gravel road; surface type visually inferred, no road geometry invented','tree_method':'green canopy-like photo response maxima and source road clearing; proxy candidate centers, NOT surveyed individual trunk or height data. Deterministic plausible height/scale variation. Physical sites are shared in both comparison arms.','tree_sites':accepted,'candidate_count':len(accepted),'near_28m':sum(r['road_distance_m']<28 for r in accepted),'near_58m':sum(r['road_distance_m']<58 for r in accepted),'altitude_m_min_max':[float(h.min()),float(h.max())]}
 (a.out/'road_source_layout.json').write_text(json.dumps(summary,indent=2)+'\n')
 im=Image.fromarray(rgb);im.thumbnail((800,800));draw=ImageDraw.Draw(im)
 for k,r in enumerate(accepted):
  px=(r['x']-PATCH[0])*5.;py=(r['z']-PATCH[1])*5.;col='#ffbd48' if r['road_distance_m']<28 else '#58dfaf';draw.ellipse((px-3,py-3,px+3,py+3),outline=col,width=2)
 draw.line([((p[0]-PATCH[0])*5,(p[1]-PATCH[1])*5) for p in ROAD],fill='#ecf2ff',width=2)
 im.save(a.out/'source-layout-review.jpg',quality=92)
 print(json.dumps({k:v for k,v in summary.items() if k!='tree_sites'},indent=2))
if __name__=='__main__':main()
