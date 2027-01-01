"""Reproduce the exact previously audited C visual apron from verified original pages."""
import argparse,hashlib,json,pathlib,zlib,numpy as np
from osgeo import gdal,ogr,osr
a=argparse.ArgumentParser();a.add_argument("source",type=pathlib.Path);a.add_argument("out",type=pathlib.Path);a=a.parse_args();d=a.source;o=a.out;o.mkdir(exist_ok=True,parents=True)
sha=lambda b:hashlib.sha256(b).hexdigest()
expected={0:"70807c4f3cfef380776679122d7f5d36ee43a8855e63bee61f810076e0dab0e2",1500:"81845ed17bba7b11e7c5aafe2e80173c609e1ec3c95f1f4c955b4937bdb7f01b",3000:"47bcc673652707689ab61e869cbcb39e38ef15abe23abfaf9372dd6da6073197"}
features=[]
for offset,digest in expected.items():
 raw=(d/f"nlc-{offset}.geojson").read_bytes();assert sha(raw)==digest;features+=json.loads(raw)["features"]
features=sorted(features,key=lambda x:int(x["properties"]["OBJECTID"]));assert len(features)==len(set(int(x["properties"]["OBJECTID"]) for x in features))==3255
classes=sorted(set(x["properties"]["LEVEL_2_VALUE"] for x in features));class_ids={s:i+1 for i,s in enumerate(classes)}
S=osr.SpatialReference();S.ImportFromEPSG(2157);mem=ogr.GetDriverByName("Memory").CreateDataSource("source");ly=mem.CreateLayer("official",S,ogr.wkbUnknown);ly.CreateField(ogr.FieldDefn("classid",ogr.OFTInteger));ly.CreateField(ogr.FieldDefn("oid",ogr.OFTInteger64));defn=ly.GetLayerDefn()
for obj in features:
 f=ogr.Feature(defn);f.SetField("classid",class_ids[obj["properties"]["LEVEL_2_VALUE"]]);f.SetField("oid",int(obj["properties"]["OBJECTID"]));f.SetGeometry(ogr.CreateGeometryFromJson(json.dumps(obj["geometry"])));assert ly.CreateFeature(f)==0
x0,z0=-1376,-1552;w,h=1493,1497;aff=(443600-x0+1,-2.,0.,602500-z0+1,0.,-2.)
assert (aff[0]-w*2,aff[3]-h*2,aff[0],aff[3])==(441991.,601059.,444977.,604053.)
m=gdal.GetDriverByName("MEM").Create("",w,h,3,gdal.GDT_UInt32);m.SetGeoTransform(aff);m.SetProjection(S.ExportToWkt())
for j in range(1,4):m.GetRasterBand(j).Fill(0)
assert gdal.RasterizeLayer(m,[1],ly,options=["ATTRIBUTE=classid"])==0;ly.ResetReading();assert gdal.RasterizeLayer(m,[2],ly,options=["ATTRIBUTE=oid"])==0;ly.ResetReading();assert gdal.RasterizeLayer(m,[3],ly,burn_values=[1],options=["MERGE_ALG=ADD"])==0;ly.ResetReading()
cl,oid,count=(m.GetRasterBand(j).ReadAsArray() for j in (1,2,3));assert cl.max()<=23 and oid.max()<16777216 and np.all((cl>0)==(oid>0));assert np.all((count>0)==(cl>0))
pclasses=zlib.decompress((d/"classes.00.bin").read_bytes());assert sha(pclasses)=="5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646";physical=np.frombuffer(pclasses,'<u2').reshape(721,481).T
px=(np.arange(-160,1281,2)-x0)//2;pz=(np.arange(-480,481,2)-z0)//2
assert np.array_equal(cl[pz[:,None],px],physical);assert np.count_nonzero(count[pz[:,None],px]>1)==4
valid=(count==1)&(cl>0)&(oid>0);class_safe=np.where(valid,cl,0).astype(np.uint8);oid_safe=np.where(valid,oid,0).astype(np.uint32)
physical_oid=zlib.decompress((d/"source_polygon_ids.bin").read_bytes());assert sha(physical_oid)=="daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a";assert oid_safe[pz[:,None],px].T.astype('<u4').tobytes()==physical_oid
rgba=np.empty((h,w,4),np.uint8);rgba[:,:,0]=class_safe;rgba[:,:,1]=oid_safe&255;rgba[:,:,2]=(oid_safe>>8)&255;rgba[:,:,3]=(oid_safe>>16)&255;raw=rgba.tobytes();packed=zlib.compress(raw,9)
assert sha(raw)=="da2354a09687e8f10ea7610b647f52a0252869d96ec7ef2b0a4e363642d930cc";assert sha(packed)=="d0abc024eb4c8cf5a2b15f4919531ee66caac7fce380e756f66cab15e055ed81";(o/"apron_class_oid.bin").write_bytes(packed);(o/"apron_class_oid.rgba").write_bytes(raw)
xx,zz=np.meshgrid(np.arange(w)*2+x0,np.arange(h)*2+z0);inside=(xx>=-160)&(xx<=1280)&(zz>=-480)&(zz<=480)
stats={}
for name,mask in [("whole",np.ones_like(valid,bool)),("physical",inside),("exterior",~inside)]:
 k,c=np.unique(class_safe[mask],return_counts=True);stats[name]={"posts":int(mask.sum()),"valid":int((valid&mask).sum()),"unknown":int(((count==0)&mask).sum()),"overlap_masked":int(((count>1)&mask).sum()),"class_counts":{str(int(i)):int(j) for i,j in zip(k,c)}}
report={"source":"Official Tailte Éireann EPA NLC 2018, CC BY4.0","pages_original_sha256":expected,"actual_source_world_to_itm":"E=443600-x,N=602500-z", "epsg":2157,"actual_world_bounds":[-1376,1608,-1552,1440],"source_spacing_m":2,"size":[w,h],"raw_bytes":len(raw),"raw_sha256":sha(raw),"compressed_bytes":len(packed),"compressed_sha256":sha(packed),"actual_physical_class_posts_equal":721*481,"actual_physical_polygon_posts_equal":721*481,"physical_id_sha256":sha(physical_oid),"source_stats":stats,"source_class_names":{str(i):s for s,i in class_ids.items()},"geometry_or_physics_writes":0,"native_rendered":False}
(o/"apron_nlc_source_receipt.json").write_text(json.dumps(report,indent=2)+"\n");print(json.dumps(report))
