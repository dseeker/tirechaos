import numpy as np, pathlib, hashlib, json,zlib, math, sys
from osgeo import ogr
from scipy import ndimage as ndi
if len(sys.argv)!=4: raise SystemExit('usage: script.py ACTUAL_APRON_SOURCE_DIR ACTUAL_C_TERRAIN_ASSET_DIR OUTPUT_DIR')
base=pathlib.Path(sys.argv[1]); out=pathlib.Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True)
page_hashes={'nlc-0.geojson':'70807c4f3cfef380776679122d7f5d36ee43a8855e63bee61f810076e0dab0e2','nlc-1500.geojson':'81845ed17bba7b11e7c5aafe2e80173c609e1ec3c95f1f4c955b4937bdb7f01b','nlc-3000.geojson':'47bcc673652707689ab61e869cbcb39e38ef15abe23abfaf9372dd6da6073197'}
for p,h in page_hashes.items(): assert hashlib.sha256((base/p).read_bytes()).hexdigest()==h
raw=(base/'apron_class_oid.rgba').read_bytes(); assert hashlib.sha256(raw).hexdigest()=='da2354a09687e8f10ea7610b647f52a0252869d96ec7ef2b0a4e363642d930cc'
r=np.frombuffer(raw,np.uint8).reshape(1497,1493,4);cl=r[:,:,0];o=r[:,:,1].astype(np.uint32)|(r[:,:,2].astype(np.uint32)<<8)|(r[:,:,3].astype(np.uint32)<<16)
x=-1376+np.arange(1493)*2; z=-1552+np.arange(1497)*2;X,Z=np.meshgrid(x,z);D=np.hypot(np.maximum(np.maximum(-160-X,X-1280),0),np.maximum(np.maximum(-480-Z,Z-480),0));E=np.minimum(np.minimum(X+1376,1608-X),np.minimum(Z+1552,1440-Z));safe=(D>=68)&(E>=68)&(o>0)
hdir=pathlib.Path(sys.argv[2]);hr=zlib.decompress(b''.join(p.read_bytes() for p in sorted(hdir.glob('apron.*.bin'))));assert hashlib.sha256(hr).hexdigest()=='0a14d05c3910d296d16da4abe84d734612c1b95b54a0ffd47aa107cfcdfb7f4d';H=np.frombuffer(hr,'<f4').reshape(374,375)
def heights(x,z):
 f=(x+1376)/8;g=(z+1552)/8;i=min(int(f),372);j=min(int(g),373);u=f-i;v=g-j;a,b,c,d=map(float,(H[i,j],H[i+1,j],H[i,j+1],H[i+1,j+1]));return a+(b-a)*u+(c-a)*v if u+v<=1 else d+(c-d)*(1-u)+(b-d)*(1-v)
geom={}
for q in sorted(base.glob('nlc-*.geojson')):
 for f in json.loads(q.read_text())['features']:
  if f['properties']['LEVEL_2_VALUE'] not in ['Hedgerows','Treelines','Scrub','Broadleaved Forest and Woodland','Coniferous Forest','Transitional Forest']:continue
  p=ogr.CreateGeometryFromJson(json.dumps(f['geometry']));assert p.IsValid();geom[int(f['properties']['OBJECTID'])]=p
def thin(a):
 a=a.copy(); loops=0
 while True:
  loops+=1;changed=0
  for stage in range(2):
   p=np.pad(a,1);N=[p[:-2,1:-1],p[:-2,2:],p[1:-1,2:],p[2:,2:],p[2:,1:-1],p[2:,:-2],p[1:-1,:-2],p[:-2,:-2]]
   B=sum(n.astype(np.uint8) for n in N);A=sum((~N[k]&N[(k+1)%8]).astype(np.uint8) for k in range(8))
   T=(~(N[0]&N[2]&N[4]) & ~(N[2]&N[4]&N[6])) if stage==0 else (~(N[0]&N[2]&N[6]) & ~(N[0]&N[4]&N[6]))
   delete=a&(B>=2)&(B<=6)&(A==1)&T; changed+=int(delete.sum());a[delete]=False
  if not changed:break
 return a,loops
metrics={};allseg=[]
for code in [11,20]:
 mask=(cl==code)&safe;sk,it=thin(mask);coords=np.argwhere(sk);edges=[];reasons={'oid':0,'vector':0,'slope':0};length=0.;supported=0;rows=[]
 for j,i in coords:
  a=(int(x[i]),int(z[j])); oid=int(o[j,i])
  for dj,di in [(0,1),(1,0),(1,1),(1,-1)]:
   k=j+dj;l=i+di
   if k<0 or l<0 or k>=len(z) or l>=len(x) or not sk[k,l]:continue
   if di and dj and ((sk[j,l] and o[j,l]==oid) or (sk[k,i] and o[k,i]==oid)):continue
   b=(int(x[l]),int(z[k]));d=math.dist(a,b);length+=d
   if int(o[k,l])!=oid:reasons['oid']+=1;continue
   ln=ogr.Geometry(ogr.wkbLineString);ln.AddPoint_2D(443600-a[0],602500-a[1]);ln.AddPoint_2D(443600-b[0],602500-b[1])
   # .70m envelope, circumscribed margin to guarantee requested .65m footprint
   env=ln.Buffer(.70,8)
   if oid not in geom or not geom[oid].Contains(env):reasons['vector']+=1;continue
   ah=heights(*a);bh=heights(*b);mh=heights((a[0]+b[0])/2,(a[1]+b[1])/2)
   if max(abs(ah-mh),abs(bh-mh))/(d/2)>.65:reasons['slope']+=1;continue
   rows.append([code,oid,*a,*b,round(ah,6),round(mh,6),round(bh,6)]);supported+=d
 nodes=set()
 for row in rows:nodes.add((row[2],row[3]));nodes.add((row[4],row[5]))
 metrics[str(code)]={'source_posts':int(mask.sum()),'thinning_iterations':it,'skeleton_posts':int(sk.sum()),'supported_node_count':len(nodes),'candidate_length_m':round(length,3),'certified_length_m':round(supported,3),'certified_fraction':round(supported/length,5) if length else 0,'certified_segments':len(rows),'certified_source_oid_count':len(set(row[1] for row in rows)),'rejects':reasons,'16_face_proxy_triangles':len(rows)*16}
 allseg+=rows
record={'scope':'Actual source-only 2m source raster thinning with exact original same polygon vector envelope. No native render, actual tree inventory, physics, or runtime placement. .65m authored max leaf footprint (exact .70m conservative OGR buffer), geographic ≥68m safe root center; true original 8m visual terrain triangle endpoints/midpoint, no inside map or ocean; slopes >.65 excluded. Proxy geometry only.','metrics':metrics,'source_sha':hashlib.sha256(raw).hexdigest(),'apron_height_sha':hashlib.sha256(hr).hexdigest(),'actual_candidate_rows_sha':hashlib.sha256(json.dumps(allseg,separators=(',',':')).encode()).hexdigest(),'source_license':'Tailte Éireann EPA NLC2018 CC BY4.0; same exact geographic transform/native source apron; original vector page hashes required','source_vector_page_hashes':page_hashes,'rows_format':['class','OBJECTID','x0','z0','x1','z1','height0','height_mid','height1']}
rows=json.dumps(allseg,separators=(',',':')).encode();pack=zlib.compress(rows,9);record['plan_raw_bytes']=len(rows);record['plan_packed_bytes']=len(pack);record['plan_packed_sha256']=hashlib.sha256(pack).hexdigest();record['chunks']=[]
for i in range(0,len(pack),98304):
 c=pack[i:i+98304];name=f'hedge-segments.{i//98304:02d}.bin';(out/name).write_bytes(c);record['chunks'].append({'file':name,'sha256':hashlib.sha256(c).hexdigest(),'bytes':len(c)})
(out/'SOURCE-PLAN.json').write_text(json.dumps(record,indent=2)+'\n');print(json.dumps(record))

