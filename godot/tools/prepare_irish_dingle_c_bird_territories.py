import numpy as np,scipy.ndimage as nd,zlib,hashlib,json,math,argparse,pathlib
ap=argparse.ArgumentParser();ap.add_argument('--terrain-dir',type=pathlib.Path,required=True);ap.add_argument('--ids',type=pathlib.Path,required=True);args=ap.parse_args();d=np.load(args.terrain_dir/'candidate-2-actual-map-arrays.npz');c=d['classes'];height=d['height'];assert hashlib.sha256(height.astype('<f4').tobytes()).hexdigest()=='5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440';assert hashlib.sha256(c.astype('<u2').tobytes()).hexdigest()=='5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646'
raw=zlib.decompress(args.ids.read_bytes());assert hashlib.sha256(raw).hexdigest()=='daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a';ids=np.frombuffer(raw,'<u4').reshape(721,481)
same=(ids[:-1,:-1]>0)&(ids[:-1,:-1]==ids[1:,:-1])&(ids[:-1,:-1]==ids[:-1,1:])&(ids[:-1,:-1]==ids[1:,1:]);grass=same&np.isin(c[:-1,:-1],[1,8,12,22])
x=np.arange(-159,1280,2);z=np.arange(-479,480,2);X,Z=np.meshgrid(x,z,indexing='ij')
dist=nd.distance_transform_edt(grass)*2;wet=nd.distance_transform_edt(~(c[:-1,:-1]==16))*2
regions=[('near_north_open',-40,120,-100,-20,[8,12],18,11,5.2),('near_south_open',-40,120,20,120,[8,12],18,11,5.2),('middle_north',160,360,-340,-80,[8,12],22,13,6.0),('middle_south',360,620,40,320,[12,22],22,13,6.0),('lower_wet_margin',650,950,180,420,[22],14,9,4.6),('far_north_open',950,1240,-380,-100,[8,12],22,13,6.0)]
out=[]
def terrain_at(x,z):
 qx=(x+160)/2;qz=(z+480)/2;i=int(qx);j=int(qz);u=qx-i;v=qz-j;a,b=height[i,j],height[i+1,j];cc,dd=height[i,j+1],height[i+1,j+1];return float(a+(b-a)*u+(cc-a)*v if u+v<=1 else dd+(cc-dd)*(1-u)+(b-dd)*(1-v))
for name,l,r,b,t,kinds,rx,rz,alt in regions:
 mask=(X>=l)&(X<=r)&(Z>=b)&(Z<=t)&np.isin(c[:-1,:-1],kinds)&grass
 if name=='lower_wet_margin':mask&=(wet>=22)&(wet<=65)
 # Certified actual native source cell rectangles, sufficiently wide for
 # whole continuous orbit and >2m horizontal source safety margin.
 safe=nd.minimum_filter(grass.astype('u1'),size=(2*math.ceil((rx+2)/2)+1,2*math.ceil((rz+2)/2)+1),mode='constant',cval=0)>0
 qualified=mask&safe
 if not qualified.any():out.append({'territory':name,'eligible':0,'status':'no candidate; no fallback'});continue
 best=float(dist[qualified].max());cand=np.argwhere(qualified&(dist==best));order=sorted([tuple(k) for k in cand],key=lambda ij:((int(ids[ij])*2654435761^int(ij[0])*73856093^int(ij[1])*19349663)&0xffffffff,ij));i,j=order[0];px,pz=int(X[i,j]),int(Z[i,j])
 heights=[terrain_at(px+math.cos(a)*rx,pz+math.sin(a)*rz)for a in np.linspace(0,2*np.pi,129)]
 out.append({'territory':name,'eligible':int(qualified.sum()),'anchor':[px,pz],'class':int(c[i,j]),'source_oid':int(ids[i,j]),'orbit':[rx,rz],'altitude_m':alt,'min_ground_clearance_m':alt-.65,'source_field_clearance_m':best,'mapped_stream_distance_m':float(wet[i,j]),'orbit_terrain_y_range':[min(heights),max(heights)],'full_bbox_native_support':True})
assert [r['anchor'] for r in out]==[[61,-93],[1,57],[335,-227],[473,103],[795,329],[1045,-149]]
assert [r['eligible'] for r in out]==[1351,746,1077,6308,68,6410]
print(json.dumps(out,indent=2))