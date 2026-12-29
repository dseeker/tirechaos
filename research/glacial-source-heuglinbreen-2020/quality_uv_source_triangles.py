import numpy as np,pathlib,json
from scipy.spatial import cKDTree
r=pathlib.Path("native-terrain-review/glacial-source-heuglinbreen-2020");v=np.load(r/"vertices.npy",mmap_mode="r");uv=np.load(r/"uv.npy",mmap_mode="r");f=np.load(r/"faces.npy",mmap_mode="r");ft=np.load(r/"face_uv.npy",mmap_mode="r")
N=len(f);metrics=np.empty((N,5),np.float32);cent=np.empty((N,3),np.float32)
for start in range(0,N,100000):
 stop=min(start+100000,N);ff=f[start:stop];tt=ft[start:stop];p=v[ff,:3].astype(np.float64);t=uv[tt].astype(np.float64)*16384
 e1=p[:,1]-p[:,0];e2=p[:,2]-p[:,0];l=np.linalg.norm(e1,axis=1);cross=np.cross(e1,e2);cross_l=np.linalg.norm(cross,axis=1);area=cross_l*.5
 x2=np.sum(e1*e2,axis=1)/np.maximum(l,1e-12);y2=cross_l/np.maximum(l,1e-12)
 u1=t[:,1]-t[:,0];u2=t[:,2]-t[:,0]
 a=u1/np.maximum(l[:,None],1e-12);b=(u2-a*x2[:,None])/np.maximum(y2[:,None],1e-12)
 aa=np.sum(a*a,axis=1);bb=np.sum(b*b,axis=1);ab=np.sum(a*b,axis=1);d=np.sqrt(np.maximum(0,(aa-bb)**2+4*ab**2))
 smax=np.sqrt(np.maximum((aa+bb+d)*.5,0));smin=np.sqrt(np.maximum((aa+bb-d)*.5,0))
 stretch=smax/np.maximum(smin,1e-8);maxedge=np.maximum.reduce([l,np.linalg.norm(e2,axis=1),np.linalg.norm(e2-e1,axis=1)])
 aspect=maxedge*maxedge/np.maximum(cross_l,1e-12);nz=np.abs(cross[:,2])/np.maximum(cross_l,1e-12)
 metrics[start:stop]=np.stack((area,smin,stretch,aspect,nz),axis=1).astype(np.float32);cent[start:stop]=p.mean(1)
np.save(r/"triangle_quality_metrics.npy",metrics);np.save(r/"face_centroids.npy",cent)
QUALITY=(metrics[:,1]>=2)&(metrics[:,2]<=4)&(metrics[:,3]<=10)&(metrics[:,0]>1e-7)
print("actual whole source",N,"area",round(float(metrics[:,0].sum()),2),"min px/m quantiles",np.percentile(metrics[:,1],[1,10,50,90,99]),"stretch quantiles",np.percentile(metrics[:,2],[1,10,50,90,99]),"good area",float(metrics[QUALITY,0].sum()/metrics[:,0].sum()),flush=True)
def stats(ids):
 m=metrics[ids];a=m[:,0];total=float(a.sum());good=QUALITY[ids];steep=m[:,4]<.75;sa=float(a[steep].sum())
 return {"faces":len(ids),"area":total,"good_area":float(a[good].sum()/total),"steep_area":sa/total,"steep_good":float(a[steep&good].sum()/max(sa,1e-6)),"stretch_p90":float(np.percentile(m[:,2],90)),"min_px_m_p10":float(np.percentile(m[:,1],10)),"face_aspect_p90":float(np.percentile(m[:,3],90))}
for p in (r/"fragments").glob("*.lineage.json"):
 ids=np.array(json.loads(p.read_text())["source_face_ids_1_based"])-1;print("previous",p.stem,stats(ids),flush=True)
tree=cKDTree(cent[:,:2]);rng=np.random.default_rng(42);indices=np.flatnonzero((cent[:,2]>45)&(cent[:,2]<130)&QUALITY&(metrics[:,4]<.9));sample=rng.choice(indices,min(2800,len(indices)),replace=False);rs=[]
for radius in (25.,40.,55.):
 for i in sample:
  ids=np.asarray(tree.query_ball_point(cent[i,:2],radius))
  if len(ids)<2500 or len(ids)>50000:continue
  s=stats(ids)
  if s["good_area"]<.83 or s["steep_area"]<.19 or s["steep_good"]<.72:continue
  pts=cent[ids];relief=float(np.percentile(pts[:,2],95)-np.percentile(pts[:,2],5))
  if relief<5:continue
  score=s["good_area"]*4+s["steep_good"]*3+min(s["steep_area"],.55)*5+min(relief,25)*.09
  rs.append((score,int(i),radius,s,relief))
chosen=[]
for row in sorted(rs,reverse=True,key=lambda x:x[0]):
 _,i,rad,_,_=row
 if any(np.linalg.norm(cent[i,:2]-cent[a[1],:2])<max(rad,a[2]) for a in chosen):continue
 chosen.append(row)
 if len(chosen)==12:break
output=[]
for score,i,rad,s,relief in chosen:
 q={"source_face_id_1_based":i+1,"source_center":cent[i].tolist(),"radius_m":rad,"score":score,"source_relief_90pct_m":relief,**s};output.append(q);print("candidate",json.dumps(q),flush=True)
(r/"quality-low-stretch-source-candidates.json").write_text(json.dumps({"thresholds":{"max_uv_texture_anisotropy":4,"min_source_px_per_m":2,"max_triangle_aspect":10,"steep_abs_normal_z":.75},"actual_source_candidates":output},indent=2)+"\n")
