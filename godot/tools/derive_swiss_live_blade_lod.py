"""Conservative 5-knot geometry envelope, original photographed opacity unchanged.
The original six-knot covered alpha pixels must be a strict subset of the new
five-knot envelope; no other photographed component may enter the envelope.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import label
ap=argparse.ArgumentParser();ap.add_argument('--rgba',required=True,type=Path);ap.add_argument('--source-pin',required=True,type=Path);ap.add_argument('--out',required=True,type=Path);a=ap.parse_args()
source=json.loads(a.source_pin.read_text());rgba=np.asarray(Image.open(a.rgba).convert('RGBA'));sha=hashlib.sha256(rgba.tobytes()).hexdigest();assert sha==source['source_rgba_pixels_sha256']
mask=rgba[:,:,3]>127;labels,_=label(mask);rows=[];total_old=0;total_new=0
for k,strip in enumerate(source['strips']):
 orig=np.array(strip['sections_uv'],dtype=float);assert orig.shape==(6,3)
 candidates=[]
 for i in range(1,len(orig)-1):
  left,mid,right=orig[i-1:i+2];t=(mid[0]-left[0])/(right[0]-left[0]);interp=left+(right-left)*t
  lower=max(0.,interp[1]-mid[1]);upper=max(0.,mid[2]-interp[2]);candidates.append((lower+upper,max(lower,upper),i,lower,upper))
 _,_,i,lower,upper=min(candidates)
 expanded=orig.copy();expanded[i-1,1]-=lower;expanded[i+1,1]-=lower;expanded[i-1,2]+=upper;expanded[i+1,2]+=upper
 keep=[j for j in range(6) if j!=i];new=expanded[keep];xs=np.arange(int(np.ceil(orig[0,0]*1024-.5)),int(np.floor(orig[-1,0]*1024-.5))+1);ys=np.arange(1024);xx=(xs+.5)/1024.;yy=(ys+.5)/1024.
 oldlo=np.interp(xx,orig[:,0],orig[:,1]);oldhi=np.interp(xx,orig[:,0],orig[:,2]);newlo=np.interp(xx,new[:,0],new[:,1]);newhi=np.interp(xx,new[:,0],new[:,2]);old_cover=(yy[:,None]>=oldlo)&(yy[:,None]<=oldhi);new_cover=(yy[:,None]>=newlo)&(yy[:,None]<=newhi)
 sub=mask[:,xs];lab=labels[:,xs]
 old_alpha=old_cover&sub;new_alpha=new_cover&sub
 # Identify the true single connected source leaf originally covered.
 ids,counts=np.unique(lab[old_alpha],return_counts=True);component=int(ids[np.argmax(counts)]);assert component>0
 lost=int((old_alpha&~new_alpha).sum());foreign=int((new_alpha&(lab!=component)).sum());assert lost==0 and foreign==0,(k,lost,foreign)
 rows.append({'source_strip':k,'removed_original_section':i,'uv_bounds_expanded_pixels':[lower*1024,upper*1024],'sections_uv_t':[[float(new[n,0]),float(new[n,1]),float(new[n,2]),keep[n]/5.] for n in range(5)],'original_covered_opaque_pixels':int(old_alpha.sum()),'lod_covered_opaque_pixels':int(new_alpha.sum()),'lost_original_opaque_pixels':lost,'foreign_opaque_pixels':foreign})
 total_old+=int(old_alpha.sum());total_new+=int(new_alpha.sum())
report={'source_rgba_pixels_sha256':sha,'technique':'Retain five original measured blade curvature knots and expand neighboring UV half-widths only enough for conservative containment of the six-knot original alpha cutout. Original RGB/opacity unchanged. Source root/length/yaw/density unchanged.','near_blades_per_tuft':10,'far_blades_per_tuft':5,'triangles_per_leaf_before':10,'triangles_per_leaf_after':8,'original_covered_opaque_pixels':total_old,'lod_covered_opaque_pixels':total_new,'lost_original_opaque_pixels':0,'foreign_opaque_pixels':0,'strips':rows};a.out.write_text(json.dumps(report,indent=2,sort_keys=True)+'\n');print(json.dumps(report))
