#!/usr/bin/env python3
"""Complete Swiss authoritative 2m survey residual archive, without altering pilot files.

The exact same source registration, bilinear source-post sampling, base 10m
triangle interpolation and signed centimetre zlib format as the existing
prepare_swiss_2m_detail.py pilot. Existing 42 pilot source hashes must match;
only the 214 missing residual chunks are emitted into a separate directory.
"""
import argparse
import concurrent.futures
import hashlib
import json
from pathlib import Path
import time
import urllib.request
import zlib

from osgeo import gdal
import numpy as np
gdal.UseExceptions()

ROOT=Path(__file__).resolve().parents[1]
SWISS=ROOT/"assets/elevation/swiss"
SOURCE_SHA="047b07dcf11e3d859cc2843fbbfc9f0e69b4ea0aecbc72a8796c4572e008cdb8"
BASE_SHA="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"
SOURCE_BYTES_EXPECTED=162769384
POSTS=321
TILE_M=640
FULL_KEYS={(x,z) for z in range(16) for x in range(16)}
UA="Tire Chaos open Swiss survey DTM derivative (source credit swisstopo)"

def sha(b):return hashlib.sha256(b).hexdigest()

def verified_fetch(row,tile_dir):
    path=tile_dir/(row["item_id"]+".tif")
    expected=row["stac_multihash"].lower()
    assert expected.startswith("1220") and len(expected)==68
    assert row["year"]==2023 and row["gsd"]==2.0 and row["proj_epsg"]==2056
    if not path.exists() or sha(path.read_bytes())!=expected[4:]:
        for attempt in range(3):
            try:
                req=urllib.request.Request(row["url"],headers={"User-Agent":UA})
                with urllib.request.urlopen(req,timeout=60) as response:raw=response.read()
                assert sha(raw)==expected[4:],row["item_id"]
                part=path.with_suffix(".part");part.write_bytes(raw);part.replace(path)
                break
            except Exception:
                if attempt==2:raise
                time.sleep(2**attempt)
    ds=gdal.Open(str(path));gt=ds.GetGeoTransform()
    x,z=row["tile"]
    assert ds.RasterXSize==500 and ds.RasterYSize==500 and ds.RasterCount==1
    assert gt==(x*1000.,2.,0.,(z+1)*1000.,0.,-2.),(row["item_id"],gt)
    # Actual COG WKT contains horizontal EPSG:2056 only; the pinned
    # official asset identifier explicitly carries the 5728 LN02 vertical
    # source datum. Preserve its native numerical metre elevations.
    assert ds.GetSpatialRef().GetAuthorityCode(None)=="2056",row["item_id"]
    assert row["url"].endswith("_2_2056_5728.tif"),row["item_id"]
    assert ds.GetRasterBand(1).DataType==gdal.GDT_Float32 and ds.GetRasterBand(1).GetUnitType()=="metre"
    return path

def post_chunk(vrt,x,z,base):
    e=2776000+x*TILE_M;n=1196000-z*TILE_M
    raster=gdal.Warp("",vrt,format="MEM",outputBounds=[e-1,n-641,e+641,n+1],xRes=2,yRes=2,
                   resampleAlg=gdal.GRA_Bilinear,outputType=gdal.GDT_Float32,dstNodata=-9999)
    actual=raster.ReadAsArray().astype("<f4")
    assert actual.shape==(POSTS,POSTS) and (actual>500).all() and np.isfinite(actual).all()
    assert raster.GetGeoTransform()==(e-1,2.,0.,n+1,0.,-2.),(x,z,raster.GetGeoTransform())
    gx=x*320+np.arange(POSTS);gz=z*320+np.arange(POSTS)
    ix=np.minimum(gx//5,1023);iz=np.minimum(gz//5,1023)
    u=(gx-ix*5)[None,:]/5.;v=(gz-iz*5)[:,None]/5.
    a=base[iz[:,None],ix[None,:]];b=base[iz[:,None],ix[None,:]+1]
    c=base[iz[:,None]+1,ix[None,:]];d=base[iz[:,None]+1,ix[None,:]+1]
    interp=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
    residual=np.rint((actual-interp)*100.);assert residual.min()>=-32768 and residual.max()<=32767
    decoded=interp+residual/100.;error=float(np.max(np.abs(decoded-actual)));assert error<=.00501
    return actual,residual.astype("<i2"),error

def quantiles(hist):
    total=int(hist.sum());cum=np.cumsum(hist)
    assert total>0
    return {str(q):float(np.searchsorted(cum,int(np.ceil(q*total)),side="left")/100.)
            for q in (.5,.9,.95,.99,.999,1.)}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-posts",type=Path,required=True)
    parser.add_argument("--cache",type=Path,required=True)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--swiss-assets",type=Path,default=SWISS)
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    tile_dir=args.cache/"tiles";tile_dir.mkdir(parents=True,exist_ok=True)
    base_raw=args.base_posts.read_bytes();assert sha(base_raw)==BASE_SHA
    base=np.frombuffer(base_raw,dtype="<f4").reshape(1025,1025)
    source_path=args.swiss_assets/"swissalti3d_2023_sources.json"
    assert sha(source_path.read_bytes())==SOURCE_SHA
    source_rows=json.loads(source_path.read_text())
    needed=set()
    for x,z in FULL_KEYS:
        e=2776000+x*TILE_M;n=1196000-z*TILE_M
        for a in range((e-2)//1000,(e+642)//1000+1):
            for b in range((n-642)//1000,(n+2)//1000+1):needed.add((a,b))
    source_rows=[row for row in source_rows if tuple(row["tile"]) in needed]
    assert len(source_rows)==len(needed)==144
    pilot_dir=args.swiss_assets/"detail";pilot_path=pilot_dir/"manifest.json"
    pilot=json.loads(pilot_path.read_text())
    assert pilot["chunk_count"]==42 and pilot["source_manifest_sha256"]==SOURCE_SHA and pilot["base_10m_raw_sha256"]==BASE_SHA
    pilot_rows={tuple(row["key"]):row for row in pilot["chunks"]}
    assert len(pilot_rows)==42
    for row in pilot["chunks"]:
        raw=(pilot_dir/row["file"]).read_bytes()
        assert sha(raw)==row["packed_sha256"]
        assert sha(zlib.decompress(raw))==row["raw_sha256"]
    print("Verified preserved original pilot files",len(pilot_rows),flush=True)
    if (args.out/"manifest.json").exists():(args.out/"manifest.json").unlink()  # complete marker published last
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as executor:
        inputs=[]
        for i,path in enumerate(executor.map(lambda row:verified_fetch(row,tile_dir),source_rows),start=1):
            inputs.append(path)
            if i%20==0 or i==len(source_rows):
                print("Verified official native2m source COGs",i,"/",len(source_rows),flush=True)
    actual_bytes=sum(path.stat().st_size for path in inputs);assert actual_bytes==SOURCE_BYTES_EXPECTED
    vrt=gdal.BuildVRT(str(args.cache/"swiss_full_detail.vrt"),[str(path) for path in inputs]);assert vrt is not None
    all_hist=np.zeros(32769,dtype=np.int64)
    regional={q:np.zeros_like(all_hist) for q in ("NW","NE","SW","SE")}
    edges={}
    chunks=[];raw_complete=0;added_bytes=0;pilot_bytes=0;max_quant=0.;seams=0
    for z in range(16):
        for x in range(16):
            actual,residual,error=post_chunk(vrt,x,z,base)
            # True adjacent source posts and their quantized residuals must
            # equal exactly, independently produced on both sides of seam.
            if x:
                previous=edges[(x-1,z)]
                assert np.array_equal(previous["east_actual"],actual[:,0]) and np.array_equal(previous["east_raw"],residual[:,0]),(x,z,"west")
                seams+=1
            if z:
                previous=edges[(x,z-1)]
                assert np.array_equal(previous["south_actual"],actual[0,:]) and np.array_equal(previous["south_raw"],residual[0,:]),(x,z,"north")
                seams+=1
            edges[(x,z)]={"east_actual":actual[:,-1].copy(),"east_raw":residual[:,-1].copy(),
                           "south_actual":actual[-1,:].copy(),"south_raw":residual[-1,:].copy()}
            raw=residual.tobytes();digest=sha(raw);key=(x,z);file=f"detail_{x:02}_{z:02}.bin"
            if key in pilot_rows:
                old=pilot_rows[key]
                assert digest==old["raw_sha256"],(key,"source-pilot raw mismatch")
                packed=(pilot_dir/file).read_bytes();assert sha(packed)==old["packed_sha256"]
                pilot_bytes+=len(packed);location="pilot"
            else:
                packed=zlib.compress(raw,9)
                assert zlib.decompress(packed)==raw
                path=args.out/file;path.write_bytes(packed);assert sha(path.read_bytes())==sha(packed)
                added_bytes+=len(packed);location="full"
            hist=np.bincount(np.abs(residual.astype(np.int32)).ravel(),minlength=32769)
            all_hist+=hist;regional[("N" if z<8 else "S")+("W" if x<8 else "E")]+=hist
            raw_complete+=actual.size;max_quant=max(max_quant,error)
            chunks.append({"key":[x,z],"file":file,"location":location,"packed_sha256":sha(packed),
                           "raw_sha256":digest,"packed_bytes":len(packed),
                           "source_min_max_m":[float(actual.min()),float(actual.max())],
                           "residual_min_max_cm":[int(residual.min()),int(residual.max())],
                           "absolute_residual_quantiles_m":quantiles(hist),"quantization_max_error_m":error,
                           "valid_actual_posts":int(actual.size)})
            if len(chunks)%16==0:print("Derived and seam-verified chunks",len(chunks),"/256",flush=True)
    assert len(chunks)==256 and seams==480 and raw_complete==256*321*321
    assert {tuple(row["key"]) for row in chunks}==FULL_KEYS
    assert sum(row["location"]=="full" for row in chunks)==214
    assert len(list(args.out.glob("detail_*.bin")))==214
    manifest={"complete":True,"source":"Federal Office of Topography swisstopo / ©swisstopo, SwissALTI3D 2023 pinned native2m COG",
        "source_terms":"https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices",
        "dataset_url":"https://www.swisstopo.admin.ch/en/height-model-swissalti3d",
        "catalog":"https://data.geo.admin.ch/api/stac/v1/collections/ch.swisstopo.swissalti3d",
        "source_manifest_sha256":SOURCE_SHA,"base_10m_raw_sha256":BASE_SHA,
        "pilot_manifest_sha256":sha(pilot_path.read_bytes()),"source_tile_count":len(inputs),"source_bytes_total":actual_bytes,
        "source_extent_lv95_m":[2776000,1185760,2786240,1196000],"source_horizontal_crs":"EPSG:2056","source_vertical_crs":"EPSG:5728 LN02 (pinned official asset identifier; COG WKT horizontal only)",
        "source_spacing_m":2,"derived_post_spacing_m":2,"tile_extent_m":640,"tile_posts":[321,321],
        "full_extent_post_dimensions":[5121,5121],"unique_source_aligned_posts":5121*5121,
        "total_valid_chunk_posts_including_seams":raw_complete,"shared_boundaries_verified":seams,"shared_boundary_error_cm":0,
        "packing":"signed little-endian cm residual to exact existing 10m triangle, zlib DEFLATE, same as pilot",
        "chunk_count":256,"pilot_chunk_count":42,"full_chunk_count":214,
        "pilot_packed_bytes":pilot_bytes,"additional_packed_bytes":added_bytes,"combined_packed_bytes":pilot_bytes+added_bytes,
        "maximum_quantization_error_m":max_quant,"absolute_residual_quantiles_m":quantiles(all_hist),
        "regional_absolute_residual_quantiles_m":{k:quantiles(v) for k,v in regional.items()},
        "source_tile_ids":[row["item_id"] for row in source_rows],"chunks":chunks}
    (args.out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    print(json.dumps({k:v for k,v in manifest.items() if k not in ("chunks","source_tile_ids")},indent=2),flush=True)
if __name__=="__main__":main()
