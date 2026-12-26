import argparse,hashlib,json,math,zlib
from pathlib import Path
from collections import defaultdict
import numpy as np
p=argparse.ArgumentParser();p.add_argument('--dtm',type=Path,required=True);p.add_argument('--dtm-manifest',type=Path,required=True);p.add_argument('--cliff-plan',type=Path,required=True);p.add_argument('--canopy-plan',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(a.canopy_plan)=='ff77a2084b7f6ae145c3a53da5a7ec402928d832668b9e9d8fdc0f19b1aaea17';assert sha(a.cliff_plan)=='465dbfd93b877e24ce5181926db397958e715b799f5b5f81c3e103854a9a2daa'
m=json.loads(a.dtm_manifest.read_text());d=np.frombuffer(zlib.decompress(a.dtm.read_bytes()),dtype='<i4').reshape(2981,2981);raw=(np.cumsum(np.cumsum(d,0,dtype=np.int64),1,dtype=np.int64)/100.).astype('<f4');assert hashlib.sha256(raw.tobytes()).hexdigest()==m['original_float32_le_sha256'];H=raw.astype(np.float64)-m['datum_offset_m'];o=m['source_world_origin_xz'];sp=m['spacing_m']
def h(x,z):
 u=(x-o[0])/sp;v=(z-o[1])/sp;i=int(u);j=int(v);f=u-i;g=v-j;return float((H[j,i]*(1-f)+H[j,i+1]*f)*(1-g)+(H[j+1,i]*(1-f)+H[j+1,i+1]*f)*g)
def tri(a,b,c,d,f,g):return a+(b-a)*f+(c-a)*g if f+g<=1 else d+(c-d)*(1-f)+(b-d)*(1-g)
rows=[r for r in json.loads(a.canopy_plan.read_text())['records'] if not r['outside_playable']];plan=json.loads(a.cliff_plan.read_text());spacing={tuple(r['tile']):r['spacing_m'] for r in plan['rows']};x0,z0=plan['play_min_xz'];T=plan['tile_m'];marked=defaultdict(set);root=[]
def locate(x,z):
 k=(int((x-x0)/T),int((z-z0)/T));step=spacing[k];tx=x0+k[0]*T;tz=z0+k[1]*T;cx=int((x-tx)//step);cz=int((z-tz)//step);ix=tx+cx*step;iz=tz+cz*step;f=(x-ix)/step;g=(z-iz)/step
 return k,step,cx,cz,ix,iz,f,g
for r in rows:
 x,z=r['world_xz'];k,step,cx,cz,ix,iz,f,g=locate(x,z);old=tri(h(ix,iz),h(ix+step,iz),h(ix,iz+step),h(ix+step,iz+step),f,g);source=h(x,z);err=old-source
 if abs(err)>.1:
  for dx in [-1,0,1]:
   for dz in [-1,0,1]:
    xx=cx+dx;zz=cz+dz
    if 0<=xx<T//step and 0<=zz<T//step:marked[k].add((xx,zz))
 root.append((r,k,step,cx,cz,ix,iz,f,g,old,source))
def fine_y(k,step,cx,cz,ix,iz,i,j):
 # Coarse edge against an unrefined neighbor or a separate tile remains
 # the same line between measured original coarse endpoints. Both sides
 # stitch to exactly that line. Interior fine posts retain true source.
 if i==0 and (cx-1,cz) not in marked[k]:return h(ix,iz)+(h(ix,iz+step)-h(ix,iz))*j/step
 if i==step and (cx+1,cz) not in marked[k]:return h(ix+step,iz)+(h(ix+step,iz+step)-h(ix+step,iz))*j/step
 if j==0 and (cx,cz-1) not in marked[k]:return h(ix,iz)+(h(ix+step,iz)-h(ix,iz))*i/step
 if j==step and (cx,cz+1) not in marked[k]:return h(ix,iz+step)+(h(ix+step,iz+step)-h(ix,iz+step))*i/step
 return h(ix+i,iz+j)
result=[]
for r,k,step,cx,cz,ix,iz,f,g,old,source in root:
 new=old
 if (cx,cz) in marked[k]:
  u=f*step;v=g*step;i=min(step-1,int(u));j=min(step-1,int(v));new=tri(fine_y(k,step,cx,cz,ix,iz,i,j),fine_y(k,step,cx,cz,ix,iz,i+1,j),fine_y(k,step,cx,cz,ix,iz,i,j+1),fine_y(k,step,cx,cz,ix,iz,i+1,j+1),u-i,v-j)
 result.append({'id':r['id'],'world_xz':r['world_xz'],'tile':list(k),'spacing':step,'old_visual_y':round(old,6),'new_visual_y':round(new,6),'source_y':round(source,6),'old_delta_m':round(old-source,6),'new_delta_m':round(new-source,6),'refined_cell':(cx,cz) in marked[k]})
tile_rows=[]
for k,cellset in sorted(marked.items()):
 if not cellset:continue
 step=spacing[k];N=T//step;added=0;stitched=0
 for cx in range(N):
  for cz in range(N):
   if (cx,cz) in cellset:
    added+=2*step*step-2
   else:
    # Each unchanged coarse half triangle is split by a coplanar center fan
    # only if its two exterior edges touch a refined neighboring cell.
    for dirs in [[(0,-1),(-1,0)],[(1,0),(0,1)]]:
     n=sum((cx+dx,cz+dz) in cellset for dx,dz in dirs)
     if n:stitched+=1;added+=2+n*(step-1)
 tile_rows.append({'tile':list(k),'spacing':step,'cells':[list(v) for v in sorted(cellset)],'additional_triangles':added,'coplanar_stitched_half_triangles':stitched})
old=np.abs([r['old_delta_m'] for r in result]);new=np.abs([r['new_delta_m'] for r in result]);stats={'source_roots':len(result),'tiles':len(tile_rows),'coarse_cells_refined':sum(len(r['cells']) for r in tile_rows),'additional_triangles':sum(r['additional_triangles'] for r in tile_rows),'old_p95_m':float(np.quantile(old,.95)),'new_p95_m':float(np.quantile(new,.95)),'old_max_m':float(old.max()),'new_max_m':float(new.max()),'remaining_over_0_2m':int(sum(new>.2)),'remaining_over_0_1m':int(sum(new>.1))}
out={'schema':1,'original_DTM_float32_sha256':m['original_float32_le_sha256'],'original_cliff_plan_sha256':sha(a.cliff_plan),'original_canopy_plan_sha256':sha(a.canopy_plan),'source_method':'Visual-only measured 1m interior posts localized around historical source canopy roots whose prior coarse triangulation differed >0.10m; refine 3x3 coarse cells. Edges against old cells or tile boundaries keep original coarse measured endpoints and linear boundary; unchanged adjacent coarse triangles split coplanar for matching tessellation. Existing terrain physics, original tile edge and source bounds untouched. No relocated crown roots or fabricated height.','stats':stats,'tiles':tile_rows,'roots':result};a.out.write_text(json.dumps(out,separators=(',',':'),sort_keys=True)+'\n');print(stats);print('plan SHA256',sha(a.out))
