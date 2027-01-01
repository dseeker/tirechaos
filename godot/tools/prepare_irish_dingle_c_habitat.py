#!/usr/bin/env python3
"""Actual coherent candidate-C source ecology (EPSG2157). Source-only.
Run /usr/bin/python3 with GDAL/Numpy. Reads exact terrain stage C raw npz and
actual official NLC all-class GeoJSON; reuses those inputs, no re-fetching.
Optional --out persists derived source-only candidates; no runtime activation.
"""
import argparse,json,numpy as np,hashlib,collections,pathlib,zlib,os,base64,subprocess
from osgeo import gdal,ogr,osr
P=argparse.ArgumentParser();P.add_argument('--terrain-dir',type=pathlib.Path,required=True);P.add_argument('--out',type=pathlib.Path);P.add_argument('--emit',choices=['receipt','id','macro'],default='receipt');args=P.parse_args();root=args.terrain_dir
h=lambda b:hashlib.sha256(b).hexdigest()
raw=(root/'nlc-itm-full.geojson').read_bytes();assert h(raw)=='4618ae17031575bddb4bb01f6b3a47832ccd90f812764b6246423dd8da43b5b1';src=json.loads(raw);assert len(src['features'])==3255 and len({f['properties']['OBJECTID'] for f in src['features']})==3255
names=sorted({f['properties']['LEVEL_2_VALUE'] for f in src['features']});codes={s:i+1 for i,s in enumerate(names)}
srs=osr.SpatialReference();srs.ImportFromEPSG(2157);mem=ogr.GetDriverByName('Memory').CreateDataSource('source');l=mem.CreateLayer('official',srs,ogr.wkbUnknown);l.CreateField(ogr.FieldDefn('classid',ogr.OFTInteger));l.CreateField(ogr.FieldDefn('source_oid',ogr.OFTInteger64));d=l.GetLayerDefn()
for q in src['features']:
 f=ogr.Feature(d);f.SetField('classid',codes[q['properties']['LEVEL_2_VALUE']]);f.SetField('source_oid',int(q['properties']['OBJECTID']));f.SetGeometry(ogr.CreateGeometryFromJson(json.dumps(q['geometry'])));assert l.CreateFeature(f)==0
r=gdal.GetDriverByName('MEM').Create('',721,481,3,gdal.GDT_UInt32);r.SetGeoTransform((443761.,-2.,0.,602981.,0.,-2.));r.SetProjection(srs.ExportToWkt())
for i in [1,2,3]:r.GetRasterBand(i).Fill(0)
assert gdal.RasterizeLayer(r,[1],l,options=['ATTRIBUTE=classid'])==0;l.ResetReading();assert gdal.RasterizeLayer(r,[2],l,options=['ATTRIBUTE=source_oid'])==0;l.ResetReading();assert gdal.RasterizeLayer(r,[3],l,burn_values=[1],options=['MERGE_ALG=ADD'])==0;l.ResetReading()
a=r.GetRasterBand(1).ReadAsArray().T.astype('<u2');ids=r.GetRasterBand(2).ReadAsArray().T.astype('<u4');o=r.GetRasterBand(3).ReadAsArray().T;src2=np.load(root/'candidate-2-actual-map-arrays.npz')
assert np.array_equal(a,src2['classes']) and np.array_equal(o,src2['overlap'])
assert h(a.tobytes())=='5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646' and h(src2['height'].astype('<f4').tobytes())=='5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440'
assert h(ids.tobytes())=='2b3ad0027a429b6d0dfa01ade244a33b6f4892e79454f9cf21171ebb6fff2373';valid=(o==1)&(ids!=0);assert np.count_nonzero(~valid)==4
ids[~valid]=0
same=valid[:-1,:-1]&valid[1:,:-1]&valid[:-1,1:]&valid[1:,1:]&(ids[:-1,:-1]==ids[1:,:-1])&(ids[:-1,:-1]==ids[:-1,1:])&(ids[:-1,:-1]==ids[1:,1:])
grass=np.isin(a[:-1,:-1],[1,8,9,12,22,23])&same
physical_grass=np.isin(a[:-1,:-1],[1,8,12,22])&same
assert int(same.sum())==302112 and int(grass.sum())==251005 and int(physical_grass.sum())==249082
rawid=ids.tobytes();packid=zlib.compress(rawid,9)
assert h(rawid)=='daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a' and h(packid)=='7f63697e1c3ab0e038284c1d2cee048aa619374be527a99308e1b9373fc26411'
if args.emit=='id':print(json.dumps({'base64':base64.b64encode(packid).decode(),'raw_sha':h(rawid),'pack_sha':h(packid),'raw_bytes':len(rawid),'pack_bytes':len(packid)}));raise SystemExit
# Genuine native 10m RGB source: exact complete C common geographic grid
# from the official original COG window, not any Annascaul or Wicklow imagery.
R='https://sentinel-cogs.s3.us-west-2.amazonaws.com/sentinel-s2-l2a-cogs/29/U/MT/2024/5/S2B_29UMT_20240519_0_L2A/'
gdal.SetConfigOption('GDAL_DISABLE_READDIR_ON_OPEN','EMPTY_DIR');gdal.SetConfigOption('CPL_VSIL_CURL_ALLOWED_EXTENSIONS','.tif')
native=[];hashes=['556404972bf7b1dfd2f1689b4f65b84f7425bdd77673ce1c4635e89c32674257','da5dada3ff19c8868371b9677498394e569dc0e25ccc343649bad759e3a697c6','d6f7640dd61f58c48fc9a934b6853b5f16cea8163c81e9dc2d5095840ee17b7c']
for b,expected in zip(['B04','B03','B02'],hashes):
 ds=gdal.Open('/vsicurl/'+R+b+'.tif');assert ds is not None
 band=ds.GetRasterBand(1).ReadAsArray(1045,1971,303,303).astype('<u2');assert h(band.tobytes())==expected,(b,h(band.tobytes()))
 native.append(band)
E=441990+(np.arange(299)+.5)*10;N=604050-(np.arange(299)+.5)*10;ee,nn=np.meshgrid(E,N);s=''.join(f'{x:.3f} {y:.3f}\n' for x,y in zip(ee.flat,nn.flat));rr=subprocess.run(['gdaltransform','-s_srs','EPSG:2157','-t_srs','EPSG:32629'],input=s.encode(),stdout=subprocess.PIPE,check=True);p=np.fromstring(rr.stdout,sep=' ').reshape(299,299,3)
i=np.floor((p[:,:,0]-399960)/10).astype(int);j=np.floor((5800020-p[:,:,1])/10).astype(int);rgb=np.stack([band[j-1971,i-1045] for band in native],axis=-1)
expected=['fc77a6f81d2e58f3f73d7ad7286118b7c54cbcc67fc474a23c10498534743510','e62b561019b9a51586e5f7d0a52c74a26dd411b3988e55829cf6430513b40de2','46996862ca9309e807ec66d8f29e64a72b5321792e80b1352a01642fedf75aec']
assert [h(rgb[:,:,k].astype('<u2').tobytes()) for k in range(3)]==expected
scld=gdal.Open('/vsicurl/'+R+'SCL.tif');sclarr=scld.GetRasterBand(1).ReadAsArray();S=sclarr[np.floor((5800020-p[:,:,1])/20).astype(int),np.floor((p[:,:,0]-399960)/20).astype(int)]
assert h(S.tobytes())=='b51f945aea0ddad486a5d952ba43cbf0ce36319d0454d4cdb431c1c7ad2452ea'
V=np.isin(S,[4,5])&np.all(rgb>0,axis=-1);assert V.sum()==89016
# C 144×96 square cell centres, x+ west and z+ south, exactly same
# terrain origin/axes. Array format z rows, x columns, field geometry
# source sample is conservative four exact 2m native posts same polygon.
x=np.arange(-155,1280,10);z=np.arange(-475,480,10);xx,zz=np.meshgrid(x,z);e=443600-xx;n=602500-zz
i=((e-(441990+5))/10).astype(int);j=(((604050-5)-n)/10).astype(int)
r0=rgb[j,i];s0=S[j,i];v0=V[j,i];assert r0.shape==(96,144,3) and np.all(v0)
ix=np.floor((xx+160)/2).astype(int);iz=np.floor((zz+480)/2).astype(int)
eligible=physical_grass[ix,iz]&v0;cls=a[ix,iz];oid=ids[ix,iz];assert np.all(oid[eligible]>0)
# Physically appropriate grassland spectral signal only; the raw RGB
# source is archived by digest, not a texture copied onto roads/water.
f=r0.astype(float)*.0001
def spectral(c):
 r,g,b=c[...,0],c[...,1],c[...,2];return np.stack([c@np.array([.2126,.7152,.0722]),(g-r)/np.maximum(.00001,g+r),b/np.maximum(.00001,c.sum(-1))],axis=-1)
m=spectral(f);ref=np.median(m[eligible&(s0==4)],axis=0)
signal=np.stack([np.clip(np.log2(np.maximum(m[...,0],.0001)/ref[0]),-1,1),np.clip((m[...,1]-ref[1])/.16,-1,1),np.clip((m[...,2]-ref[2])/.10,-1,1)],axis=-1)
rgba=np.empty((96,144,4),np.uint8);rgba[:,:,:3]=128;rgba[:,:,3]=0;rgba[:,:,:3][eligible]=np.rint((signal[eligible]*.5+.5)*255).astype(np.uint8);rgba[:,:,3][eligible]=255
rawmacro=rgba.tobytes();packmacro=zlib.compress(rawmacro,9)
assert int(eligible.sum())==9949 and h(rawmacro)=='15305d5a5008e2ec3a586be95688e21994124c1e0e1c6fd801d2fd4a2c7b80f8' and h(packmacro)=='92746a18a5ed6086a1c1fb75e8c16538e8805c0b357707d3f3397a81c38cbaf1'
receipt={'terrain_origin_itm':[443600,602500],'world_min_xz':[-160,-480],'world_max_xz':[1280,480],'native_posts_xz':[721,481],'terrain_height_sha':h(src2['height'].astype('<f4').tobytes()),'terrain_class_u16le_sha':h(a.tobytes()),'class_source_ambiguous_posts':int((~valid).sum()),'class_source_id_raw_before_mask_sha':'2b3ad0027a429b6d0dfa01ade244a33b6f4892e79454f9cf21171ebb6fff2373','actual_source_id_count':len(set(ids.ravel())-{0}),'actual_source_class_safe_cells':int(same.sum()),'actual_source_grass_safe_cells':int(grass.sum()),'actual_physical_grass_safe_cells':int(physical_grass.sum()),'actual_grass_source_safe_area_m2':int(physical_grass.sum())*4,'source_ids':{'raw_sha':h(rawid),'pack_sha':h(packid),'raw_bytes':len(rawid),'pack_bytes':len(packid)},'source_macro':{'dimensions_wh':[144,96],'center0_xz':[-155,-475],'step_m':10,'actual_clear_source_total':int(v0.sum()),'actual_meadow_supported_source_cells':int(eligible.sum()),'actual_masked_source_cells':int((~eligible).sum()),'class_counts':{names[int(k)-1]:int(np.count_nonzero(eligible&(cls==k))) for k in np.unique(cls[eligible])},'raw_sha':h(rawmacro),'pack_sha':h(packmacro),'raw_bytes':len(rawmacro),'pack_bytes':len(packmacro),'spectral_reference':ref.tolist(),'raw_rgb_C_SHA':[h(r0[:,:,k].astype('<u2').tobytes())for k in range(3)]},'same_source_material_geometry_only':True,'native_rendered_or_physics_qualified':False}
if args.emit=='macro':print(json.dumps({'base64':base64.b64encode(packmacro).decode(),'receipt':receipt}));raise SystemExit
print(json.dumps(receipt,sort_keys=True,indent=2))
if args.out:
 args.out.mkdir(parents=True,exist_ok=True);(args.out/'source_polygon_ids.bin').write_bytes(packid);(args.out/'source_macro_rgba.bin').write_bytes(packmacro);(args.out/'SOURCE-MANIFEST.json').write_text(json.dumps(receipt,indent=2)+'\n')
