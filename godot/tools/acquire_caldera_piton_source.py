#!/usr/bin/env python3
"""Actual IGN Piton de la Fournaise measured-source analogue, no game edit.
Bounded WMS normal-style numeric LiDAR HD + aligned BD ORTHO GeoTIFF.
The game caldera is fictional. This independent source kit records real
survey coordinates, elevations, source photocolor and every response hash.
"""
import argparse, datetime, hashlib, io, json, pathlib, subprocess, urllib.parse
from osgeo import gdal
import numpy as np
from PIL import Image
gdal.UseExceptions()
URL="https://data.geopf.fr/wms-r?"
MNT="IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.RGR92UTM40S"
ORTHO="ORTHOIMAGERY.ORTHOPHOTOS"
CRS="EPSG:2975"
AREAS=[
    {"id":"overview-4480m","bbox":[363696,7648060,368176,7652540],"dem_n":560,"photo_n":2240,"verified_dem_response":"abe2e5b2fcbc575f910dc6a0171d5681d341e3fe07a0ddfa0728d6511f3ddd94","role":"real full 4.48km massif envelope, same extent as fictional Caldera, no geography correspondence"},
    {"id":"summit-rim-256m","bbox":[365900,7650000,366156,7650256],"dem_n":512,"photo_n":1024,"verified_dem_response":"2295d0572f1c202f61d5285294a8898c4096ee7320301bcce317516fdede38d2","verified_photo_response":"e56c6b37af59756caf026297cbc57849f273d203bdad5c3b9c628a7e00dcc64d","role":"actual crater wall and rim near summit"},
    {"id":"south-cones-256m","bbox":[365350,7649000,365606,7649256],"dem_n":512,"photo_n":1024,"role":"actual southern secondary volcanic cones and rugged flow field"},
    {"id":"east-flow-256m","bbox":[367300,7649380,367556,7649636],"dem_n":512,"photo_n":1024,"role":"actual east flank cooled volcanic flow surface"},
]
META={
 "analogue":"Piton de la Fournaise, La Réunion, France (real basaltic shield volcano). Existing Tire Chaos Caldera is a separate fictional landscape with no geographical coordinates.",
 "geology_reference":"https://volcano.si.edu/volcano.cfm?vn=233020",
 "license":"IGN / Licence Ouverte v2.0, commercial reuse permitted with attribution, link and modification notice. https://www.etalab.gouv.fr/licence-ouverte-open-licence/",
 "terrain_dataset":"https://www.data.gouv.fr/datasets/mnt-lidar-hd",
 "terrain_spec":"https://geoservices.ign.fr/sites/default/files/2025-03/DC_LiDAR_HD_1-0.pdf",
 "terrain_source":"IGN LiDAR HD MNT raw numeric height, bare earth 0.5m published product, RGR92 / UTM zone 40S EPSG:2975; vertical datum IGN 1989 La Réunion per specification",
 "ortho_dataset":"https://www.data.gouv.fr/datasets/bd-ortho-r",
 "ortho_spec":"https://geoservices.ign.fr/sites/default/files/2025-04/DC_BDORTHO_2-0.pdf",
 "ortho_source":"IGN BD ORTHO RGB actual aerial orthophotography current service. D974 edition 2025 announced in IGN July 2026 update; underlying LiDAR and RGB survey epochs may differ; no same-flight or current-active-hazard claim.",
 "ortho_update":"https://cartes.gouv.fr/aide/fr/partenaires/ign/generalites-ign/actualites/2026-07-mises-a-jour/",
 "service_docs":"https://ignf.github.io/cartes.gouv.fr-documentation/fr/guides-utilisateur/utiliser-les-services-de-la-geoplateforme/diffusion/wms-raster/",
 "capabilities_url":URL+"SERVICE=WMS&VERSION=1.3.0&REQUEST=GetCapabilities",
 "source_photo_limit":"Original source RGB photocolor includes real photographed illumination/shadow. Not laboratory-calibrated albedo, no measured subpixel PBR roughness. Neutral geometry normals from measured heights only. No fictional lava emission added to actual source.",
}
def sha(b):return hashlib.sha256(b).hexdigest()
def get(layer,bbox,n,kind):
    q={"SERVICE":"WMS","VERSION":"1.3.0","REQUEST":"GetMap","LAYERS":layer,"STYLES":"normal","CRS":CRS,"BBOX":",".join(map(str,bbox)),"WIDTH":n,"HEIGHT":n,"FORMAT":"image/geotiff"}
    u=URL+urllib.parse.urlencode(q)
    b=subprocess.check_output(["curl","-A","TireChaosAssetReview/1.0 (IGN volcanic source analogue)","--retry","2","--max-time","120","-fsSL",u])
    assert b[:4] in [b"II*\x00",b"MM\x00*"],(kind,b[:120])
    mem="/vsimem/piton_"+kind+str(n);gdal.FileFromMemBuffer(mem,b);d=gdal.Open(mem)
    x0,y0,x1,y1=bbox;step=(x1-x0)/n
    expected=[x0,step,0,y1,0,-step]
    assert list(d.GetGeoTransform())==expected,(kind,d.GetGeoTransform(),expected)
    assert d.RasterXSize==n==d.RasterYSize and CRS in d.GetProjection(),(kind,d.GetProjection())
    a=d.ReadAsArray();nodata=d.GetRasterBand(1).GetNoDataValue()
    result={"url":u,"source_response_sha256":sha(b),"source_response_bytes":len(b),"geotransform":expected,"projection_declared":d.GetProjection(),"size":[n,n],"raster_count":d.RasterCount,"dtype":str(a.dtype),"nodata":nodata,"source_step_m":step}
    if kind=="dem":
        assert a.shape==(n,n) and a.dtype==np.float32 and np.isfinite(a).all() and (a!=nodata).all()
        assert 1200<float(a.min())<2700 and 1500<float(a.max())<2800,(a.min(),a.max())
    else:
        assert a.shape==(3,n,n) and a.dtype==np.uint8
        assert [d.GetRasterBand(j+1).GetColorInterpretation() for j in range(3)]==[3,4,5]
        assert np.std(a)>10 and np.mean(a)>15,(np.std(a),np.mean(a))
    d=None;gdal.Unlink(mem)
    return b,a,result
def main():
    ap=argparse.ArgumentParser();ap.add_argument("--out",type=pathlib.Path,required=True);ap.add_argument("--originals",type=pathlib.Path,required=True);a=ap.parse_args()
    out=a.out.resolve();orig=a.originals.resolve();out.mkdir(parents=True,exist_ok=True);orig.mkdir(parents=True,exist_ok=True)
    records=[]
    for spec in AREAS:
        name=spec["id"];bbox=spec["bbox"];folder=out/name;folder.mkdir(parents=True,exist_ok=True)
        dem,z,md=get(MNT,bbox,spec["dem_n"],"dem");photo,rgb,mp=get(ORTHO,bbox,spec["photo_n"],"ortho")
        if "verified_dem_response" in spec:assert md["source_response_sha256"]==spec["verified_dem_response"],("Changed independent source observation",name,md["source_response_sha256"])
        if "verified_photo_response" in spec:assert mp["source_response_sha256"]==spec["verified_photo_response"],("Changed independent source observation",name,mp["source_response_sha256"])
        (orig/(name+"-MNT.tif")).write_bytes(dem);(orig/(name+"-BDORTHO.tif")).write_bytes(photo)
        raw=np.ascontiguousarray(z,dtype="<f4").tobytes();(folder/"height.f32").write_bytes(raw)
        img=Image.fromarray(np.moveaxis(rgb,0,-1),"RGB");img.save(folder/"orthophoto.png",compress_level=6)
        image_bytes=(folder/"orthophoto.png").read_bytes()
        # GeoTIFF response to runtime direct RGB PNG, no color transform,
        # exact source BBOX and sample centres on overlapping raster domains.
        assert np.array_equal(np.asarray(Image.open(folder/"orthophoto.png")),np.moveaxis(rgb,0,-1))
        step=md["source_step_m"];gy,gx=np.gradient(z,step);s=np.hypot(gx,gy)
        mn=np.unravel_index(np.argmin(z),z.shape);mx=np.unravel_index(np.argmax(z),z.shape)
        def local(ij):
            j,i=ij;w=bbox[2]-bbox[0];return [(i+.5)*step-w/2.,float(z[j,i]),(j+.5)*step-w/2.]
        record={**spec,"dem":md,"photo":mp,"height_raw_sha256":sha(raw),"photo_png_sha256":sha(image_bytes),"height_bytes":len(raw),"photo_png_bytes":len(image_bytes),"extent_m":bbox[2]-bbox[0],"actual_height_min_m":float(z.min()),"actual_height_max_m":float(z.max()),"actual_relief_m":float(z.max()-z.min()),"datum_m":float(np.floor(z.min())),"min_local":local(mn),"max_local":local(mx),"slope_m_per_m_p50":float(np.percentile(s,50)),"slope_m_per_m_p95":float(np.percentile(s,95)),"slope_m_per_m_p99":float(np.percentile(s,99)),"slope_m_per_m_max":float(s.max()),"source_posts":int(z.size),"actual_mesh_tris":2*(spec["dem_n"]-1)**2}
        records.append(record)
        print("PITON REAL SOURCE",json.dumps(record),flush=True)
    manifest={"source":META,"acquired_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"areas":records}
    (out/"SOURCES.json").write_text(json.dumps(manifest,indent=2))
    print("PITON SOURCE ACQUISITION OK",json.dumps({"areas":len(records),"overview_relief_m":records[0]["actual_relief_m"],"asset_bytes":sum(p.stat().st_size for p in out.rglob("*") if p.is_file()),"original_bytes":sum(p.stat().st_size for p in orig.glob("*"))}),flush=True)
if __name__=="__main__":main()
