from highland_tree_source_sections import *
import hashlib
def inside_distance(p,s):
 a=s[:,0]-p;b=s[:,1]-p;v=b-a
 # parity for +x ray; do not treat open connected branch fragments as solid.
 cond=(a[:,1]>0)!=(b[:,1]>0)
 intersection=a[cond,0]-a[cond,1]*(b[cond,0]-a[cond,0])/(b[cond,1]-a[cond,1])
 if np.sum(intersection>0)%2!=1:return -1
 dist=np.linalg.norm(a+v*np.clip(-np.sum(a*v,axis=1)/np.maximum(np.sum(v*v,axis=1),1e-12),0,1)[:,None],axis=1)
 return float(dist.min())
def ring(tri,y,where,small=False):
 t=center_segments(section(tri,y))
 if small:t=[v for v in t if max(v[1])<.13]
 if not t:return None
 return min(t,key=lambda r:np.linalg.norm(r[0]-where))
def band(tris,lo,hi,pred,small=False):
 low=ring(tris[0],lo,pred(lo),small);high=ring(tris[0],hi,pred(hi),small)
 if low is None or high is None:return None
 A=low[0];B=high[0];mins=[]
 for i in np.linspace(0,1,25):
  y=(1-i)*lo+i*hi;c=(1-i)*A+i*B
  for mesh in tris:
   chosen=ring(mesh,y,c,small)
   if chosen is None:return None
   dist=inside_distance(c,chosen[2]);mins.append(dist)
 m=min(mins);slope=float(np.linalg.norm(B-A)/(hi-lo));r=m*.78/(1+slope*slope)**.5
 if r<=.012:return None
 return {'a':[float(A[0]),lo,float(A[1])],'b':[float(B[0]),hi,float(B[1])],'source_radius_m':r,'minimum_sampled_horizontal_bark_clearance_m':m,'slope':slope,'verified_cross_sections':len(mins)}
out={}
for id in ['grey-alder','rowan','silver-birch','norway-spruce','scots-pine']:
 data=[source_model(id,l) for l in range(3)];tris=[r[2] for r in data];lo,hi,_=data[0];H=hi[1];width=float(np.sqrt((hi[0]-lo[0])*(hi[2]-lo[2])))
 bands=[]
 if id=='grey-alder':
  base=band(tris,.006,.08,lambda y:np.array([.02,.02]));assert base
  bands.append(base)
  seeds=center_segments(section(tris[0],.25));assert len(seeds)==4
  for seed,_,_ in seeds:
   c2=ring(tris[0],1.9,seed,True)
   # Assign stem by angular quadrant and outward direction, not nearest crossing.
   candidates=[r for r in center_segments(section(tris[0],1.9)) if max(r[1])<.13]
   c2=max(candidates,key=lambda r:float(np.dot(seed,r[0])/np.linalg.norm(r[0])))
   pred=lambda y:seed+(c2[0]-seed)*(y-.25)/(1.9-.25)
   for a,b in [(.09,.55),(.53,1.25),(1.23,1.9),(1.88,2.4)]:
    got=band(tris,a,b,pred,True)
    if got:bands.append(got)
    else:print('rejected stem band',id,seed,a,b)
 else:
  # Lower trunk from near real ground up to quarter canopy height, segmented to follow measured centerline.
  for a,b in [(.005,.6),(.58,1.4),(1.38,float(min(4.,H*.24)))]:
   got=band(tris,a,b,lambda y:np.zeros(2))
   if got:bands.append(got)
   else:print('rejected band',id,a,b)
 assert len(bands)>=3,id
 print(id,'bands',len(bands),'radii',[round(b['source_radius_m'],4) for b in bands])
 out[id]={'source_height_above_ground_m':float(H),'source_width_equivalent_m':width,'source_lod_sha256':[hashlib.sha256((ROOT/id/f'{id}_lod{l}.glb').read_bytes()).hexdigest() for l in range(3)],'solid_segments':bands}
p=Path(os.environ.get('HIGHLAND_TRUNK_PROOF_OUT','godot/assets/elevation/highland_playable_tree_trunks.json'));p.write_text(json.dumps({'schema':1,'method':'Actual source bark triangle cross-sections at 25 heights per segment in all three original authored LODs, center line from original source triangles. Point-inside parity and minimum line-to-edge clearance; radius 78 percent conservative bound corrected for segment slope. Original trunk remains same source-root coordinates across LOD. Leaves and small branches non-solid. Only measured lower stem intervals used; no canopy hull. Ground root location source historic canopy proxy, not surveyed individual trunk census.','models':out},indent=2)+'\n');print('sha',hashlib.sha256(p.read_bytes()).hexdigest())
