#!/usr/bin/env python3
"""Stream official Sligo 1m DTM ZIP members without materializing giant TIFFs.

Requires Python3, numpy, GDAL Python bindings. No network. Source ZIPs
provided separately from official URLs and preserved unchanged. Full raw
TIFF bytes streamed for CRC32 + SHA256, only exact source pixel crop retained
as lossless derived GeoTIFF, no resample, no terrain filling. Output and
source paths must be different and output must not already exist. Use
--only NAME for first bounded single-tile qualification.
"""
import argparse,hashlib,json,math,os,shutil,struct,zipfile,zlib
from pathlib import Path
import numpy as np
from osgeo import gdal,osr
gdal.UseExceptions()
SOURCE=json.loads("[{\"name\":\"P_578814\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_578814.zip\",\"length\":21169013,\"etag\":\"\\\"1430375-573131a673cb0\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:32:48 GMT\",\"tail_sha256\":\"32debaf32a1c766352c4ba92d4528fdc7645948c6e98dd06b834b69ea0ce1aa7\",\"official_object_id\":1563,\"source_bounds_itm\":[578000,814000,580000,816000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_578814/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_578814/DTM/P_578814.tif\",\"flag\":0,\"method\":8,\"crc32\":\"11ba3584\",\"compressed_bytes\":10116708,\"uncompressed_bytes\":1538348984,\"local_header_offset\":11051226},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":21168017}]},{\"name\":\"P_576812\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_576812.zip\",\"length\":19275486,\"etag\":\"\\\"1261ede-5731317e0c8ee\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:32:05 GMT\",\"tail_sha256\":\"9069ecdf4bafe978316f9e82d4660c5320017a8331941de208c9398f9f22e2aa\",\"official_object_id\":1609,\"source_bounds_itm\":[576000,812000,578000,814000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_576812/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_576812/DTM/P_576812.tif\",\"flag\":0,\"method\":8,\"crc32\":\"e4596116\",\"compressed_bytes\":8945988,\"uncompressed_bytes\":1538348984,\"local_header_offset\":10328419},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":19274490}]},{\"name\":\"P_580814\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_580814.zip\",\"length\":23626057,\"etag\":\"\\\"1688149-573131ca74253\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:33:25 GMT\",\"tail_sha256\":\"a0fd0e75a957b2f1053a8d00dd00e9aa8e2315cfdd5dc167058fff47f3f4d13c\",\"official_object_id\":1571,\"source_bounds_itm\":[580000,814000,582000,816000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_580814/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_580814/DTM/P_580814.tif\",\"flag\":0,\"method\":8,\"crc32\":\"f72acf73\",\"compressed_bytes\":11401583,\"uncompressed_bytes\":1538348984,\"local_header_offset\":12223395},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":23625061}]},{\"name\":\"P_580816\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_580816.zip\",\"length\":23673912,\"etag\":\"\\\"1693c38-573131ce2dbce\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:33:29 GMT\",\"tail_sha256\":\"7df51b768d086cc19860d0d9697fae2010c6a050657d4533b641f5cce81bc61f\",\"official_object_id\":1572,\"source_bounds_itm\":[580000,816000,582000,818000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_580816/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_580816/DTM/P_580816.tif\",\"flag\":0,\"method\":8,\"crc32\":\"be064e6f\",\"compressed_bytes\":11032790,\"uncompressed_bytes\":1538348984,\"local_header_offset\":12640043},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":23672916}]},{\"name\":\"P_578812\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_578812.zip\",\"length\":10039828,\"etag\":\"\\\"993214-573131a3bd514\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:32:45 GMT\",\"tail_sha256\":\"45819670f11641c4203a211861f5bd1c92b72d03f4e4b1ea7c372984b5eb4067\",\"official_object_id\":1562,\"source_bounds_itm\":[578000,812000,580000,814000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_578812/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_578812/DTM/P_578812.tif\",\"flag\":0,\"method\":8,\"crc32\":\"c8863bf0\",\"compressed_bytes\":4709997,\"uncompressed_bytes\":1538348984,\"local_header_offset\":5328752},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":10038832}]},{\"name\":\"P_576816\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_576816.zip\",\"length\":23154127,\"etag\":\"\\\"1614dcf-573131838b779\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:32:11 GMT\",\"tail_sha256\":\"5567b5b1c30c3c6c757537c83a44d0ca5a719693b36a5257c1ce696c654b92db\",\"official_object_id\":1610,\"source_bounds_itm\":[576000,816000,578000,818000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_576816/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_576816/DTM/P_576816.tif\",\"flag\":0,\"method\":8,\"crc32\":\"b6e8b95f\",\"compressed_bytes\":10675179,\"uncompressed_bytes\":1538348984,\"local_header_offset\":12477869},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":23153131}]},{\"name\":\"P_578816\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_578816.zip\",\"length\":24244987,\"etag\":\"\\\"171f2fb-573131a97c995\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:32:51 GMT\",\"tail_sha256\":\"8953449d102858c82eb675f8eaf613f31a677946774f758db4f686fedfbc2408\",\"official_object_id\":1763,\"source_bounds_itm\":[578000,816000,580000,818000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_578816/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_578816/DTM/P_578816.tif\",\"flag\":0,\"method\":8,\"crc32\":\"b730362a\",\"compressed_bytes\":11263694,\"uncompressed_bytes\":1538348984,\"local_header_offset\":12980214},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":24243991}]},{\"name\":\"P_580812\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_580812.zip\",\"length\":23041555,\"etag\":\"\\\"15f9613-573131c7d429b\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:33:23 GMT\",\"tail_sha256\":\"a61f33e31237796e170d3d79865d74877ca7149256858e9bbfa31ae0370d35ec\",\"official_object_id\":1765,\"source_bounds_itm\":[580000,812000,582000,814000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_580812/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_580812/DTM/P_580812.tif\",\"flag\":0,\"method\":8,\"crc32\":\"6f7ca739\",\"compressed_bytes\":10937734,\"uncompressed_bytes\":1538348984,\"local_header_offset\":12102742},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":23040559}]},{\"name\":\"P_576814\",\"url\":\"https://gsi.geodata.gov.ie/downloads/LIDAR/P_576814.zip\",\"length\":14688754,\"etag\":\"\\\"e021f2-57313180e4e5e\\\"\",\"last_modified\":\"Fri, 10 Aug 2018 11:32:08 GMT\",\"tail_sha256\":\"97eba280a555f89696e194b718a848f949d076010c1075bbe842350ac94daf6b\",\"official_object_id\":1815,\"source_bounds_itm\":[576000,814000,578000,816000],\"resolution_m\":1,\"capture_date\":\"Oct 2017\",\"owner\":\"Geological Survey Ireland\",\"licence\":\"Please use this specific attribution statement: Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.\",\"entries\":[{\"member\":\"P_576814/Copyright_and_Licence.txt\",\"flag\":0,\"method\":8,\"crc32\":\"f94e53c6\",\"compressed_bytes\":216,\"uncompressed_bytes\":321,\"local_header_offset\":67},{\"member\":\"P_576814/DTM/P_576814.tif\",\"flag\":0,\"method\":8,\"crc32\":\"9aa18ccc\",\"compressed_bytes\":6893078,\"uncompressed_bytes\":1538348984,\"local_header_offset\":7794597},{\"member\":\"GSI_Licence_CC_BY_40.txt\",\"flag\":0,\"method\":8,\"crc32\":\"7f2f79c1\",\"compressed_bytes\":311,\"uncompressed_bytes\":530,\"local_header_offset\":14687758}]}]")
W,H=16446,23382
RAW=1538348984
START=187496
STRIP=W*4
SCALE=(0.9999891098139183,1.0000114147635402,0.0)
TIE=(0.0,0.0,0.0,568201.9239329593,830829.475584358,0.0)
NODATA=-9999.
CHUNK=1<<20
MAX_DERIVED_BYTES=150_000_000
SOURCE_CREDIT="Contains Irish Public Sector Data (Geological Survey Ireland) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence."
def sha_file(path):
    h=hashlib.sha256()
    with path.open('rb') as f:
        for b in iter(lambda:f.read(CHUNK),b''):h.update(b)
    return h.hexdigest()
def tiff_header(header):
    assert len(header)==START and header[:4]==b'II*\0'
    off=struct.unpack_from('<I',header,4)[0]
    assert off==8
    n=struct.unpack_from('<H',header,off)[0]
    assert 1<=n<=100
    tags={}
    for i in range(n):
        pos=off+2+i*12
        t,ty,c,v=struct.unpack_from('<HHII',header,pos)
        assert t not in tags and ty in (1,2,3,4,5,11,12)
        sz={1:1,2:1,3:2,4:4,5:8,11:4,12:8}[ty]*c
        start=pos+8 if sz<=4 else v
        assert 0<=start<=start+sz<=len(header)
        tags[t]=(ty,c,header[start:start+sz])
    def vals(t):
        ty,c,b=tags[t];fmt={1:'B',3:'H',4:'I',11:'f',12:'d'}[ty]
        return struct.unpack('<'+fmt*c,b)
    assert vals(256)==(W,) and vals(257)==(H,) and vals(258)==(32,)
    assert vals(259)==(1,) and vals(277)==(1,) and vals(278)==(1,) and vals(339)==(3,)
    assert vals(33550)==SCALE and vals(33922)==TIE, (vals(33550),vals(33922))
    assert tags[42113][2]==b'-9999\0'
    keys=vals(34735); kd={keys[i]:keys[i+1:i+4] for i in range(4,len(keys),4)}
    assert kd[1025]==(0,1,1) and kd[3072]==(0,1,2157)
    offsets=vals(273);sizes=vals(279)
    assert len(offsets)==len(sizes)==H and all(x==STRIP for x in sizes)
    assert all(x==START+i*STRIP for i,x in enumerate(offsets))
    assert offsets[-1]+sizes[-1]==RAW
    return {'width':W,'height':H,'geotransform':[TIE[3],SCALE[0],0.,TIE[4],0.,-SCALE[1]],'pixel_is_area':True,'epsg':2157,'nodata':NODATA,'header_sha256':hashlib.sha256(header).hexdigest(),'strip_start':START,'row_bytes':STRIP}
def crop_window(bounds):
    e0,n0,e1,n1=bounds;ox,sx,_,oy,_,negsy=[TIE[3],SCALE[0],0.,TIE[4],0.,-SCALE[1]];sy=-negsy
    c0=math.ceil((e0-ox)/sx-.5);c1=math.ceil((e1-ox)/sx-.5)
    r0=math.ceil((oy-n1)/sy-.5);r1=math.ceil((oy-n0)/sy-.5)
    assert 0<c0<c1<W and 0<r0<r1<H and 1999<=c1-c0<=2001 and 1999<=r1-r0<=2001
    assert e0<=ox+(c0+.5)*sx<e1 and e0<=ox+(c1-.5)*sx<e1
    assert n0<=oy-(r0+.5)*sy<n1 and n0<=oy-(r1-.5)*sy<n1
    assert ox+(c0-.5)*sx<e0 and ox+(c1+.5)*sx>=e1
    assert oy-(r0-.5)*sy>=n1 and oy-(r1+.5)*sy<n0
    return (c0,r0,c1,r1),(c0-2,r0-2,c1+2,r1+2)
def source_stats(a):
    assert a.dtype==np.dtype('<f4')
    valid=np.isfinite(a)&(a!=NODATA)
    assert np.all(np.isfinite(a)), 'nonfinite source samples distinct from nodata'
    return {'posts':a.size,'valid':int(valid.sum()),'nodata':int((~valid).sum()),'min_m':float(a[valid].min()) if valid.any() else None,'max_m':float(a[valid].max()) if valid.any() else None}
def extract_one(source,srcdir,outdir):
    name=source['name']; zpath=srcdir/(name+'.zip')
    assert zpath.is_file() and zpath.stat().st_size==source['length'],(name,'official archive size')
    assert shutil.disk_usage(outdir).free>=64*1024*1024
    archive_sha=sha_file(zpath)
    receipt={'official':source,'archive_sha256':archive_sha}
    names={q['member']:q for q in source['entries']}
    dtm_name=f'{name}/DTM/{name}.tif'
    core,crop=crop_window(source['source_bounds_itm'])
    c0,r0,c1,r1=crop
    crop_w=c1-c0;crop_h=r1-r0
    rawpath=outdir/(name+'-crop.raw.partial')
    geopath=outdir/(name+'-source-crop.tif')
    assert not rawpath.exists() and not geopath.exists()
    crc=0;sha=hashlib.sha256();written=0;rawpos=0
    with zipfile.ZipFile(zpath) as z:
        assert len(z.namelist())==len(set(z.namelist()))
        assert dtm_name in z.namelist() and f'{name}/DSM/{name}.tif' in z.namelist()
        for member,x in names.items():
            zi=z.getinfo(member)
            assert zi.CRC==int(x['crc32'],16) and zi.compress_size==x['compressed_bytes'] and zi.file_size==x['uncompressed_bytes'] and zi.header_offset==x['local_header_offset'] and zi.compress_type==x['method'] and zi.flag_bits==x['flag']
            if member!=dtm_name:
                assert zi.file_size<=65536
                lic=z.read(zi)
                assert len(lic)==zi.file_size and zlib.crc32(lic)&0xffffffff==zi.CRC
                lpath=outdir/(name+'-'+Path(member).name)
                lpath.write_bytes(lic)
                receipt.setdefault('licenses',[]).append({'member':member,'file':lpath.name,'sha256':hashlib.sha256(lic).hexdigest(),'bytes':len(lic)})
        zi=z.getinfo(dtm_name);assert zi.file_size==RAW and zi.compress_type==zipfile.ZIP_DEFLATED
        with z.open(zi) as f,rawpath.open('xb') as out:
            header=f.read(START);receipt['actual_tiff']=tiff_header(header)
            sha.update(header);crc=zlib.crc32(header,crc);rawpos=len(header)
            lo=START+r0*STRIP+c0*4;hi=START+(r1-1)*STRIP+c1*4
            while rawpos<RAW:
                b=f.read(min(CHUNK,RAW-rawpos))
                assert 0<len(b)<=CHUNK
                end=rawpos+len(b);sha.update(b);crc=zlib.crc32(b,crc)
                if end>lo and rawpos<hi:
                    top=max(r0,(max(rawpos,lo)-START)//STRIP)
                    bottom=min(r1-1,(min(end,hi)-1-START)//STRIP)
                    for row in range(top,bottom+1):
                        rowlo=START+row*STRIP+c0*4;rowhi=rowlo+crop_w*4
                        a=max(rawpos,rowlo);v=min(end,rowhi)
                        if a<v:out.write(b[a-rawpos:v-rawpos]);written+=v-a
                rawpos=end
            assert f.read(1)==b'' and rawpos==RAW and crc&0xffffffff==zi.CRC
        assert written==crop_w*crop_h*4 and written<17_000_000 and rawpath.stat().st_size==written
    receipt.update({'source_original_tiff_full_sha256':sha.hexdigest(),'source_original_tiff_full_bytes':rawpos,'source_original_tiff_crc32':f'{crc&0xffffffff:08x}','source_actual_crop_sha256':sha_file(rawpath),'source_actual_crop_bytes':written,'source_crop_global_indices':[c0,r0,c1,r1],'source_core_global_indices':list(core),'source_crop_size':[crop_w,crop_h]})
    a=np.memmap(rawpath,dtype='<f4',mode='r',shape=(crop_h,crop_w))
    receipt['crop_stats']=source_stats(a)
    ccore0,rcore0,ccore1,rcore1=core
    receipt['core_stats']=source_stats(a[rcore0-r0:rcore1-r0,ccore0-c0:ccore1-c0])
    ox=TIE[3]+c0*SCALE[0];oy=TIE[4]-r0*SCALE[1]
    geotransform=(ox,SCALE[0],0.,oy,0.,-SCALE[1]);receipt['crop_geotransform']=list(geotransform)
    drv=gdal.GetDriverByName('GTiff')
    ds=drv.Create(str(geopath),crop_w,crop_h,1,gdal.GDT_Float32,options=['COMPRESS=DEFLATE','PREDICTOR=3','TILED=YES'])
    ds.SetGeoTransform(geotransform);srs=osr.SpatialReference();srs.ImportFromEPSG(2157);ds.SetProjection(srs.ExportToWkt());ds.GetRasterBand(1).SetNoDataValue(NODATA)
    ds.GetRasterBand(1).WriteArray(a);ds.FlushCache();ds=None
    check=gdal.Open(str(geopath),gdal.GA_ReadOnly)
    assert check.RasterXSize==crop_w and check.RasterYSize==crop_h and tuple(check.GetGeoTransform())==geotransform
    assert check.GetRasterBand(1).GetNoDataValue()==NODATA
    verify=hashlib.sha256()
    for r in range(0,crop_h,64):
        v=check.GetRasterBand(1).ReadAsArray(0,r,crop_w,min(64,crop_h-r)).astype('<f4',copy=False)
        verify.update(v.tobytes(order='C'))
    check=None
    assert verify.hexdigest()==receipt['source_actual_crop_sha256'],'lossless derived TIFF must retain exact source crop pixels'
    del a
    receipt['derived_source_crop_tiff']={'file':geopath.name,'sha256':sha_file(geopath),'bytes':geopath.stat().st_size,'no_resampling':True,'actual_source_pixel_subset_sha256':verify.hexdigest()}
    rawpath.unlink()
    assert sum(p.stat().st_size for p in outdir.glob('*-source-crop.tif'))<=MAX_DERIVED_BYTES, 'derived source TIFF cap exceeded'
    (outdir/(name+'-receipt.json')).write_text(json.dumps(receipt,indent=2,sort_keys=True)+'\n')
    print(json.dumps({'tile':name,'core_stats':receipt['core_stats'],'archive_sha256':archive_sha,'full_tiff_sha256':receipt['source_original_tiff_full_sha256'],'derived_crop_sha256':receipt['derived_source_crop_tiff']['sha256']},sort_keys=True),flush=True)
    return receipt
def review_overlaps(receipts,outdir):
    result=[]
    for i,a in enumerate(receipts):
        ac0,ar0,ac1,ar1=a['source_crop_global_indices']
        for b in receipts[i+1:]:
            bc0,br0,bc1,br1=b['source_crop_global_indices']
            c0=max(ac0,bc0);c1=min(ac1,bc1);r0=max(ar0,br0);r1=min(ar1,br1)
            if c0>=c1 or r0>=r1:continue
            aa=gdal.Open(str(outdir/a['derived_source_crop_tiff']['file']),gdal.GA_ReadOnly)
            bb=gdal.Open(str(outdir/b['derived_source_crop_tiff']['file']),gdal.GA_ReadOnly)
            av=aa.GetRasterBand(1).ReadAsArray(c0-ac0,r0-ar0,c1-c0,r1-r0)
            bv=bb.GetRasterBand(1).ReadAsArray(c0-bc0,r0-br0,c1-c0,r1-r0)
            avgood=np.isfinite(av)&(av!=NODATA);bvgood=np.isfinite(bv)&(bv!=NODATA)
            both=avgood&bvgood
            mismatch=both&(av.astype('<f4',copy=False).view('<u4')!=bv.astype('<f4',copy=False).view('<u4'))
            item={'a':a['official']['name'],'b':b['official']['name'],'global_window':[c0,r0,c1,r1],'posts':int(av.size),'both_valid':int(both.sum()),'a_only_valid':int((avgood&~bvgood).sum()),'b_only_valid':int((bvgood&~avgood).sum()),'both_nodata':int((~avgood&~bvgood).sum()),'both_valid_bitwise_mismatch':int(mismatch.sum()),'max_abs_difference_m':float(np.max(np.abs(av[both]-bv[both]))) if both.any() else None}
            result.append(item)
    return result
def main():
    p=argparse.ArgumentParser();p.add_argument('source_dir',type=Path);p.add_argument('output_dir',type=Path);p.add_argument('--only',choices=[x['name'] for x in SOURCE]);a=p.parse_args()
    src=a.source_dir.resolve();out=a.output_dir.resolve()
    assert src.is_dir() and not out.exists() and src!=out and src not in out.parents,'separate fresh source-output directories'
    assert shutil.disk_usage(out.parent).free>=256*1024*1024
    out.mkdir()
    receipts=[]
    try:
        for source in sorted(SOURCE,key=lambda x:x['name']):
            if a.only and source['name']!=a.only:continue
            receipts.append(extract_one(source,src,out))
        overlaps=review_overlaps(receipts,out)
        (out/'overlap_actual_source.json').write_text(json.dumps(overlaps,indent=2,sort_keys=True)+'\\n')
        assert all(q['both_valid_bitwise_mismatch']==0 for q in overlaps), 'overlapping actual finite source values differ; do not combine automatically'
        (out/'source_receipts.json').write_text(json.dumps({'source_credit':SOURCE_CREDIT,'projection':'EPSG:2157','source_product':'official GSI archive explicit DTM member','preserved_original_zip':True,'all_source_height_pixels_lossless_crop':True,'gameplay_or_terrain_acceptance':False,'source_receipts':receipts},indent=2,sort_keys=True)+'\n')
    except BaseException as e:
        (out/'failure.json').write_text(json.dumps({'failure':str(e),'completed_tiles':[r['official']['name'] for r in receipts]},indent=2)+'\n')
        raise
    print('STREAMED EXACT SOURCE CROPS',len(receipts),flush=True)
if __name__=='__main__':main()
