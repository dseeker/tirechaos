#!/usr/bin/env python3
"""Derive a view-only historical island exterior from actual GRAFCAN MDT25.
Requires GDAL Python bindings / NumPy. No seam, date blending, or nodata fill.
"""
from pathlib import Path
import argparse,hashlib,json,math,struct,zlib,collections
import numpy as np
from osgeo import gdal,osr
def sha(x):return hashlib.sha256(x).hexdigest()
SOURCE_SHA="4eddb637cfa634d07e93faebe378f91af58e62d48308fac2236820aeaf6ef194"
PHOTO_SHA="2f04c1d9bee9b42dc03592c815b5a8e757616f4c1d5257c933a5dab449fcd738"
SOURCE_URL="https://opendata.sitcan.es/upload/136/MDT/tif/136_MDT25_LP.zip"
PHOTO_URL="https://www.ign.es/wms/pnoa-historico?SERVICE=WMS&VERSION=1.1.1&REQUEST=GetMap&LAYERS=PNOA2024&STYLES=&SRS=EPSG:4083&BBOX=210000,3159500,228500,3178000&WIDTH=3072&HEIGHT=3072&FORMAT=image/jpeg"
# Entire Jan 2022 source rectangle plus 200 metres of geographic margin,
# rounded conservatively outward in game world coordinates. No pre-eruption
# elevations inside the eruption deposit survey or July 2024 core.
EXCLUDED=(-890.,-1865.,6868.,2408.)
PHOTO=(210000.,3159500.,228500.,3178000.)
ORIGIN=(219748.5,3168621.5)
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--source-tiff",type=Path,required=True);p.add_argument("--photo",type=Path,required=True);p.add_argument("--output-dir",type=Path,required=True);p.add_argument("--overlap-proof",type=Path,required=True);args=p.parse_args()
 assert sha(args.source_tiff.read_bytes())==SOURCE_SHA
 photo=args.photo.read_bytes();assert sha(photo)==PHOTO_SHA
 d=gdal.Open(str(args.source_tiff));band=d.GetRasterBand(1);a=band.ReadAsArray();t=d.GetGeoTransform();nodata=band.GetNoDataValue();valid=np.isfinite(a)&(a!=nodata)&(np.abs(a)<10000)
 assert a.shape==(1883,1185) and t==(205302.5,25.,0.,3196707.5,0.,-25.) and int(valid.sum())==1492197
 src=osr.SpatialReference();src.ImportFromEPSG(32628);src.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
 dst=osr.SpatialReference();dst.ImportFromEPSG(4083);dst.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
 tr=osr.CoordinateTransformation(src,dst)
 # Actual 25m source pixel centers selected every fourth post (100m).
 # Coordinates are genuinely transformed to the game REGCAN95 CRS.
 cols=list(range(0,a.shape[1],4));rows=list(range(0,a.shape[0],4))
 pts=[(t[0]+(x+.5)*t[1],t[3]+(y+.5)*t[5]) for y in rows for x in cols]
 xy=np.array(tr.TransformPoints(pts),dtype=np.float64).reshape(len(rows),len(cols),3)
 wx=ORIGIN[0]-xy[:,:,0];wz=xy[:,:,1]-ORIGIN[1]
 mesh=[];stats=collections.Counter();used=set()
 xx,yy=np.meshgrid(np.arange(5),np.arange(5));tri_masks=[xx+yy<=4,xx+yy>=4]
 for j,y in enumerate(rows[:-1]):
  if y+4>=a.shape[0]:continue
  for i,x in enumerate(cols[:-1]):
   if x+4>=a.shape[1]:continue
   corners=[(i,j),(i+1,j),(i+1,j+1),(i,j+1)]
   east=[xy[k[1],k[0],0] for k in corners];north=[xy[k[1],k[0],1] for k in corners]
   if min(east)<=PHOTO[0] or max(east)>=PHOTO[2] or min(north)<=PHOTO[1] or max(north)>=PHOTO[3]:continue
   xs=[wx[k[1],k[0]] for k in corners];zs=[wz[k[1],k[0]] for k in corners]
   if max(xs)>=EXCLUDED[0] and min(xs)<=EXCLUDED[2] and max(zs)>=EXCLUDED[1] and min(zs)<=EXCLUDED[3]:
    stats['excluded_2022_buffer_cells']+=1;continue
   block=valid[y:y+5,x:x+5]
   for tri,mask in zip([[(i,j),(i+1,j),(i,j+1)],[(i+1,j),(i+1,j+1),(i,j+1)]],tri_masks):
    if not block[mask].all():stats['excluded_source_void_triangles']+=1;continue
    for ii,jj in tri:
     ox,oz=cols[ii],rows[jj];h=float(a[oz,ox]);assert valid[oz,ox]
     mesh.extend([wx[jj,ii],h-700.,wz[jj,ii]]);used.add((ii,jj))
    stats['mesh_triangles']+=1
 raw=struct.pack("<%df"%len(mesh),*mesh);assert len(raw)==stats['mesh_triangles']*36
 packed=zlib.compress(raw,9)
 out=args.output_dir;out.mkdir(parents=True,exist_ok=True)
 chunks=[]
 for i,start in enumerate(range(0,len(photo),450000)):
  block=photo[start:start+450000];name=f"island_pre2021_pnoa_{i:02d}.bin";(out/name).write_bytes(block);chunks.append({"file":name,"length":len(block),"sha256":sha(block)})
 proof=args.overlap_proof.read_bytes();proof_json=json.loads(proof);proof_deflate=zlib.compress(proof,9)
 (out/"island_pre2021_overlap_proof.bin").write_bytes(proof_deflate)
 manifest={
  "identity":"La Palma pre-eruption historical MDT25 exterior only, never eruption or present-day geometry",
  "provider":"Cartográfica de Canarias S.A. (GRAFCAN), Gobierno de Canarias / SITCAN Open Data",
  "dataset":"MDT 25x25 metros de la isla de La Palma",
  "dataset_resource":"https://opendata.sitcan.es/dataset/modelo-digital-de-terreno-mdt-de-25x25-metros/resource/90d97840-9bc9-4e31-a470-3cb631806fd5",
  "source_url":SOURCE_URL,"source_zip_sha256":"331915203d2d120c4a9cc83a64fad4a736b3f9636c79a582e4420a2b49437350","source_tiff_sha256":SOURCE_SHA,
  "license":"CC BY 3.0 under public SITCAN terms, Fuente: Gobierno de Canarias / GRAFCAN",
  "license_url":"https://opendata.sitcan.es/notice",
  "source_survey_date":"not established; published/file March 2018; resource last updated 2021-02-04 before eruption",
  "source_crs":"EPSG:32628 WGS84 / UTM28N","registered_crs":"EPSG:4083 REGCAN95 / UTM28N using PROJ via GDAL",
  "vertical_datum":"not documented by resource or TIFF; source heights unchanged, distant scenic only, no guessed correction",
  "source_shape":[1185,1883],"source_spacing_m":25.0,"source_valid_posts":1492197,"source_void_posts":739158,
  "mesh_sample_spacing_m":100.0,"world_origin_easting_northing":list(ORIGIN),"world_height_origin_m":700.0,
  "excluded_2022_rectangle_plus_200m_world_xz":list(EXCLUDED),
  "sampling_policy":"Actual 25m pixel-center posts every fourth sample, actual coordinate transformation. Every 25m original source post under each rendered coarse triangle is checked valid. Entire Jan 2022 source bounding rectangle plus ≥200m buffer omitted; no replacement/filling of eruption surface or unknown coverage. No vertical correction or seam extrapolation.",
  "mesh_triangles":stats['mesh_triangles'],"used_source_vertices":len(used),"mesh_raw_bytes":len(raw),"mesh_raw_sha256":sha(raw),"mesh_deflate_sha256":sha(packed),"stats":dict(stats),
  "photo":{"source_url":PHOTO_URL,"sha256":PHOTO_SHA,"provider":"IGN España / PNOA annual 2024 / Sistema Cartográfico Nacional","license":"CC BY 4.0","year":2024,"exact_capture_day":"not established","bbox_epsg4083":list(PHOTO),"size":[3072,3072],"approx_gsd_m":18500/3072,"chunks":chunks},
  "overlap_proof":{"raw_sha256":sha(proof),"deflate_sha256":sha(proof_deflate),"raw_bytes":len(proof),"all":proof_json["all"],"outer_geographic_band":proof_json["outer_geographic_band"],"no_vertical_correction":True},
  "view_only":True,"collision":False,"no_current_hazard_claim":True
 }
 (out/"island_pre2021_mesh.bin").write_bytes(packed)
 (out/"island_pre2021_manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
 print(json.dumps({k:v for k,v in manifest.items() if k not in ("photo","sampling_policy")},indent=2));print("packed mesh bytes",len(packed),"photo bytes",len(photo))
if __name__=="__main__":main()
