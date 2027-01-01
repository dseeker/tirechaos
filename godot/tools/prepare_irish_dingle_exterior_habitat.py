#!/usr/bin/env python3
"""Exact Dingle exterior source habitat: actual 2018 classified polygons,
2m center-post raster and deterministic polygon-derived botanical root
proxies. No surveyed individual tree or height claim. Original raw source
GeoJSON retained separately; source terrain/scene physics never edited.
"""
import argparse, base64, collections, gzip, hashlib, json, math, pathlib, struct, urllib.parse, urllib.request, zlib
import numpy as np
from scipy import ndimage
P=argparse.ArgumentParser()
P.add_argument("--terrestrial")
P.add_argument("--water")
P.add_argument("--satellite",required=True)
P.add_argument("--out")
P.add_argument("--emit",choices=["summary","runtime","raw-terrestrial","raw-water"],default="summary")
a=P.parse_args()
URL="https://services-eu1.arcgis.com/FH5XCsx8rYXqnjF5/arcgis/rest/services/MapGenieNationalLandCover2018ITM/FeatureServer/0/query"
BBOX="-10.2835416667,52.1629166667,-10.1864583333,52.2259722222"
TERR=["Hedgerows","Treelines","Scrub","Broadleaved Forest and Woodland","Mixed Forest"]
WATER=["Marine Water","Transitional Waterbodies","Lakes and Ponds","Rivers and Streams","Artificial Waterbodies"]
RAW_T="71809fd6cc4ecbbf58b1f5513a5c833fef41044530f73b074ecec9e5fd751624"
RAW_W="63ece4be3b094b0180194d713aa903de4280e19a29041c49c0c8b3ef7e54c11f"
SOURCE_SHA="0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64"
SAT_RAW_SHA="6bc32410fbf26456c18fb8fd36430d94be54d38577b990571580b9cc8a3d4eeb"
SAT_PACK_SHA="3b82204819e208d70a1413e7500476755c9e069aa7b49b7fe0dbb4161f2d2881"
XMIN,XMAX,ZMIN,ZMAX=-2784,3904,-3104,3104
STEP=2;W=(XMAX-XMIN)//STEP;H=(ZMAX-ZMIN)//STEP
LAT0,LON0=52.19444444444445,-10.235
LAT_M,LON_M=111270.6758715427,68409.89003473327
NATIVE_X,NATIVE_Z=30.9085210754285,28.5041208478055
sha=lambda b:hashlib.sha256(b).hexdigest()
def get_raw(path,classes,expected):
 params={"where":"LEVEL_2_VALUE IN ("+",".join("'"+k+"'" for k in classes)+")","geometry":BBOX,"geometryType":"esriGeometryEnvelope","inSR":"4326","spatialRel":"esriSpatialRelIntersects","outSR":"4326","outFields":"OBJECTID,LEVEL_2_VALUE","returnGeometry":"true","orderByFields":"OBJECTID","resultRecordCount":2000,"f":"geojson"}
 url=URL+"?"+urllib.parse.urlencode(params)
 if path:
  b=pathlib.Path(path).read_bytes()
  if b[:2]==b"\x1f\x8b":b=gzip.decompress(b)
 else:
  with urllib.request.urlopen(url,timeout=60) as response:
   assert response.status==200;b=response.read()
 assert sha(b)==expected,("provider raw changed",sha(b))
 d=json.loads(b);assert d["type"]=="FeatureCollection" and d["crs"]["properties"]["name"]=="EPSG:4326"
 features=d["features"];assert len({x["properties"]["OBJECTID"] for x in features})==len(features)
 assert all(f["geometry"]["type"]=="Polygon" and f["properties"]["LEVEL_2_VALUE"] in classes for f in features)
 return b,features,url
raw_t,ft,url_t=get_raw(a.terrestrial,TERR,RAW_T);raw_w,fw,url_w=get_raw(a.water,WATER,RAW_W)
assert len(ft)==381 and len(fw)==121
if a.emit.startswith("raw-") and not a.out:
 raw=raw_t if a.emit=="raw-terrestrial" else raw_w;packed=gzip.compress(raw,compresslevel=9,mtime=0)
 print(json.dumps({"base64":base64.b64encode(packed).decode(),"raw_sha256":sha(raw),"gzip_sha256":sha(packed),"raw_bytes":len(raw),"gzip_bytes":len(packed)}));raise SystemExit
satpack=pathlib.Path(a.satellite).read_bytes();assert sha(satpack)==SAT_PACK_SHA
satraw=zlib.decompress(satpack);assert sha(satraw)==SAT_RAW_SHA
sat=np.frombuffer(satraw,dtype=np.uint8).reshape(227,233,4)[:,:,3]
classes=np.zeros((H,W),np.uint8);ids=np.zeros((H,W),np.int32)
bbox_by_id={};attrs={};overlap=0;water_overwrite=0
def world_ring(ring):
 m=np.asarray(ring,dtype=np.float64);return np.column_stack((560+(m[:,1]-LAT0)*LAT_M,-(m[:,0]-LON0)*LON_M))
def raster_feature(f,code):
 global overlap,water_overwrite
 oid=int(f["properties"]["OBJECTID"]);attrs[oid]=f["properties"]["LEVEL_2_VALUE"]
 rings=[world_ring(r) for r in f["geometry"]["coordinates"]]
 allp=np.concatenate(rings);x0=max(0,int(np.ceil((allp[:,0].min()-XMIN)/STEP-.5)));x1=min(W-1,int(np.floor((allp[:,0].max()-XMIN)/STEP-.5)))
 z0=max(0,int(np.ceil((allp[:,1].min()-ZMIN)/STEP-.5)));z1=min(H-1,int(np.floor((allp[:,1].max()-ZMIN)/STEP-.5)))
 if x0>x1 or z0>z1:return
 bbox_by_id[oid]=(x0,x1,z0,z1)
 edges=np.concatenate([np.column_stack((r[:-1],r[1:])) for r in rings if len(r)>3])
 # Exact scanline center-post polygon inclusion with even-odd holes.
 for iz in range(z0,z1+1):
  z=ZMIN+(iz+.5)*STEP
  mask=(edges[:,1]>z)!=(edges[:,3]>z)
  e=edges[mask]
  if not len(e):continue
  xs=np.sort(e[:,0]+(z-e[:,1])*(e[:,2]-e[:,0])/(e[:,3]-e[:,1]))
  assert len(xs)%2==0,(oid,iz)
  for lo,hi in zip(xs[::2],xs[1::2]):
   i=max(x0,int(np.ceil((lo-XMIN)/STEP-.5+1e-10)));j=min(x1,int(np.floor((hi-XMIN)/STEP-.5-1e-10)))
   if i>j:continue
   old=classes[iz,i:j+1]
   if code==6:water_overwrite+=int(np.count_nonzero((old!=0)&(old!=6)))
   else:overlap+=int(np.count_nonzero((old!=0)&(old!=code)))
   classes[iz,i:j+1]=code;ids[iz,i:j+1]=oid
for f in ft:raster_feature(f,TERR.index(f["properties"]["LEVEL_2_VALUE"])+1)
for f in fw:raster_feature(f,6)
# No roots in physical playable rectangle or 160m source-safe seam.
xv=XMIN+(np.arange(W)+.5)*STEP;zv=ZMIN+(np.arange(H)+.5)*STEP
dx=np.maximum.reduce([np.zeros(W),-160-xv,xv-1280]);dz=np.maximum.reduce([np.zeros(H),-480-zv,zv-480])
outside=dz[:,None]**2+dx[None,:]**2>=160.**2
def satellite_safe(x,z):
 u=116-z/NATIVE_Z;v=113-(x-560)/NATIVE_X
 if not (4<=u<=228 and 4<=v<=222):return False
 ix=int(np.floor(u));iy=int(np.floor(v))
 return min(sat[iy,ix],sat[iy,ix+1],sat[iy+1,ix],sat[iy+1,ix+1])>=141
def class_at(x,z):
 ix=int(np.floor((x-XMIN)/STEP));iz=int(np.floor((z-ZMIN)/STEP))
 return (int(classes[iz,ix]),int(ids[iz,ix])) if 0<=ix<W and 0<=iz<H else (0,0)
def footprint(x,z,axis,length,width,code,oid):
 direction=np.array([math.cos(axis),math.sin(axis)]);side=np.array([-direction[1],direction[0]])
 for f in [-.42,0,.42]:
  for g in [-.36,0,.36]:
   q=np.array([x,z])+direction*length*f+side*width*g
   if class_at(*q)!=(code,oid) or not satellite_safe(*q):return False
   ex=max(0,-160-q[0],q[0]-1280);ez=max(0,-480-q[1],q[1]-480)
   if ex*ex+ez*ez<160**2:return False
 return True
def thin(mask):
 z=np.pad(mask.astype(bool),1)
 while True:
  changed=False
  for phase in [0,1]:
   p2=z[:-2,1:-1];p3=z[:-2,2:];p4=z[1:-1,2:];p5=z[2:,2:];p6=z[2:,1:-1];p7=z[2:,:-2];p8=z[1:-1,:-2];p9=z[:-2,:-2]
   ns=[p2,p3,p4,p5,p6,p7,p8,p9];n=sum(x.astype(np.uint8) for x in ns);trans=sum((~ns[i]&ns[(i+1)%8]).astype(np.uint8) for i in range(8))
   c=z[1:-1,1:-1];cut=c&(n>=2)&(n<=6)&(trans==1)
   cut&=(~(p2&p4&p6)&~(p4&p6&p8)) if phase==0 else (~(p2&p4&p8)&~(p2&p6&p8))
   if cut.any():changed=True;c[cut]=False
  if not changed:break
 return z[1:-1,1:-1]
def stable(oid,i,j):
 return ((oid*2654435761)^(i*73856093)^(j*19349663))&0xffffffff
def orientation(mask,i,j,oid):
 window=mask[max(0,i-5):i+6,max(0,j-5):j+6];pts=np.argwhere(window)
 if len(pts)<3:return stable(oid,i,j)/2**32*math.pi
 pts=pts[:,[1,0]].astype(float);pts-=pts.mean(0)
 val,vec=np.linalg.eigh(pts.T@pts);d=vec[:,-1];conf=(val[-1]-val[0])/max(.001,val.sum())
 if conf<.12:return stable(oid,i,j)/2**32*math.pi
 return math.atan2(d[1],d[0])%math.pi
def candidate_points(mask,code,oid):
 if code in [1,2]:
  sk=thin(mask);coords=np.argwhere(sk);degree=ndimage.convolve(sk.astype(np.uint8),np.ones((3,3),np.uint8),mode="constant")-sk
  coords=sorted((int(i),int(j)) for i,j in coords)
  coords.sort(key=lambda t:(0 if degree[t]<=1 or degree[t]>=3 else 1,stable(oid,*t)))
  pitch=3.6 if code==1 else 7.5
  chosen=[];bins=collections.defaultdict(list)
  for i,j in coords:
   key=(int(i*STEP//pitch),int(j*STEP//pitch))
   if any((i-u)**2+(j-v)**2<(pitch/STEP)**2 for ki in range(-1,2) for kj in range(-1,2) for u,v in bins[(key[0]+ki,key[1]+kj)]):continue
   chosen.append((i,j));bins[key].append((i,j))
  return chosen
 pitch=4 if code==3 else 5
 chosen=[]
 for i in range(0,mask.shape[0],pitch):
  for j in range(0,mask.shape[1],pitch):
   pts=np.argwhere(mask[i:i+pitch,j:j+pitch])
   if not len(pts):continue
   h=stable(oid,i,j);prob=.55+.23*math.sin((i+oid%51)*.17+(j%17)*.13) if code==3 else .77
   if h/2**32>prob:continue
   q=pts[(h>>7)%len(pts)];chosen.append((i+int(q[0]),j+int(q[1])))
 return chosen
records=[];reject=collections.Counter();per_class=collections.Counter();per_poly=collections.Counter()
for f in ft:
 oid=int(f["properties"]["OBJECTID"]);code=TERR.index(attrs[oid])+1
 if oid not in bbox_by_id:continue
 x0,x1,z0,z1=bbox_by_id[oid];mask=(ids[z0:z1+1,x0:x1+1]==oid)&(classes[z0:z1+1,x0:x1+1]==code)&outside[z0:z1+1,x0:x1+1]
 if not mask.any():continue
 distance=ndimage.distance_transform_edt(np.pad(mask,1))[1:-1,1:-1]*STEP
 for i,j in candidate_points(mask,code,oid):
  ix=x0+j;iz=z0+i;x=int(xv[ix]);z=int(zv[iz])
  if not satellite_safe(x,z):reject["satellite_mask"]+=1;continue
  angle=orientation(mask,i,j,oid);yaw=round(angle/math.pi*65535);angle=yaw/65535*math.pi
  h=stable(oid,i,j)/2**32
  if code in [1,3]:
   width=min(4.5,max(.9,distance[i,j]*1.30));lengths=[6.4,5.2,4.0,2.8,1.8] if code==1 else [4.5,3.8,2.8,1.8]
   fit=None
   for length in lengths:
    for m in [1.,.80,.60]:
     wd=math.floor(width*m*10)/10
     if wd>=.6 and footprint(x,z,angle,length,wd,code,oid):fit=(length,wd);break
    if fit:break
   if not fit:reject["source_footprint"]+=1;continue
   length,width=fit;height=1.35+h*1.35 if code==1 else .75+h*.85
  else:
   length=width=3.1+h*1.9;height=4.8+h*4.9 if code==2 else 5.3+h*6.8
  # Numeric source geometry sizes are authored proxy values, not surveyed.
  records.append((x,z,oid,code,yaw,round(length*10),round(width*10),round(height*10)))
  per_class[code]+=1;per_poly[oid]+=1
# Exact stable source order; root geometry remains bounded separately by
# native prefab profile, not a random quality-dependent source reduction.
records.sort(key=lambda r:(r[3],r[2],r[0],r[1]))
rec=bytearray()
for x,z,oid,code,yaw,l,w,h in records:rec.extend(struct.pack("<hhIBHBBB",x,z,oid,code,yaw,l,w,h))
classraw=classes.tobytes();rootraw=bytes(rec);classpack=zlib.compress(classraw,9);rootpack=zlib.compress(rootraw,9)
source_counts=collections.Counter(f["properties"]["LEVEL_2_VALUE"] for f in ft)
manifest={"schema":1,"official_source":"Tailte Éireann and Environmental Protection Agency, National Land Cover 2018","license":"https://creativecommons.org/licenses/by/4.0/","source_item":"https://www.arcgis.com/home/item.html?id=3f3cec799db545a684f1361ab433ab5e","source_urls":[url_t,url_w],"source_raw_sha256":[RAW_T,RAW_W],"source_raw_bytes":[len(raw_t),len(raw_w)],"source_polygon_counts":[len(ft),len(fw)],"source_polygon_ids_sha256":sha(np.array(sorted(int(f["properties"]["OBJECTID"]) for f in ft+fw),dtype="<u4").tobytes()),"source_terrestrial_classes":dict(source_counts),"source_water_classes":dict(collections.Counter(f["properties"]["LEVEL_2_VALUE"] for f in fw)),"geographic_transform":{"world_x":"560 + (lat-52.19444444444445)*111270.6758715427","world_z":"-(lon+10.235)*68409.89003473327","terrain_sha256":SOURCE_SHA,"satellite_raw_sha256":SAT_RAW_SHA,"satellite_mask_min_alpha":141},"world_rect":[XMIN,ZMIN,XMAX,ZMAX],"class_raster":{"shape":[H,W],"step_m":STEP,"codes":{"1":"Hedgerows","2":"Treelines","3":"Scrub","4":"Broadleaved Forest and Woodland","5":"Mixed Forest","6":"water","0":"not classified source habitat"},"raw_sha256":sha(classraw),"packed_sha256":sha(classpack),"raw_bytes":len(classraw),"packed_bytes":len(classpack),"class_pixels":dict(collections.Counter(map(int,classes.ravel()))),"different_terrestrial_overlap_pixels":overlap,"water_overwrite_pixels":water_overwrite},"roots":{"record_schema":"little endian i16 world x,z; u32 source polygon OBJECTID; u8 class; u16 orientation over pi; u8 authored length,width,height in 0.1m","record_bytes":14,"raw_sha256":sha(rootraw),"packed_sha256":sha(rootpack),"raw_bytes":len(rootraw),"packed_bytes":len(rootpack),"count":len(records),"counts_by_class":dict(per_class),"represented_source_polygon_count":len(per_poly),"rejected":dict(reject),"no_plant_inner_seam_m":160},"note":"Source polygon center membership and actual class raster, water/no-data source rejection. Native exact rendered terrain triangles seat visual-only botanical proxies; no measured hedge/tree height, individual tree or surveyed boundary claim. Source-derived root seeds do not change playable terrain, colliders or scoring."}
assert len(rootraw)==14*len(records)
if a.out:
 out=pathlib.Path(a.out);out.mkdir(parents=True,exist_ok=True)
 (out/"exterior_habitat_class.bin").write_bytes(classpack);(out/"exterior_habitat_roots.bin").write_bytes(rootpack)
 (out/"EXTERIOR-HABITAT-MANIFEST.json").write_text(json.dumps(manifest,indent=2)+"\n")
 (out/"terrestrial.geojson.gz").write_bytes(gzip.compress(raw_t,9,mtime=0));(out/"water.geojson.gz").write_bytes(gzip.compress(raw_w,9,mtime=0))
elif a.emit=="runtime":
 print(json.dumps({"manifest":manifest,"class_base64":base64.b64encode(classpack).decode(),"roots_base64":base64.b64encode(rootpack).decode()}))
else:print(json.dumps(manifest))
