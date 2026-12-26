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
    import math
    from PIL import ImageOps,ImageDraw
    from osgeo import osr
    p=argparse.ArgumentParser();p.add_argument("--prior",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);a=p.parse_args()
    prior=a.prior;out=a.out;out.mkdir(parents=True,exist_ok=True)
    (out/"originals").mkdir(exist_ok=True)
    previous=prior/"SOURCES.json";assert sha(previous.read_bytes())=="c40e40fc139256305a69fb7f448ccf669ff2a68185ef96dd959892ce41400807"
    old=json.loads(previous.read_text())["area"];old_raw=(prior/"height.f32").read_bytes()
    assert sha(old_raw)==old["height_raw_sha256"]
    h_old=np.frombuffer(old_raw,dtype="<f4").reshape(2048,2048)
    # 512m eastward extension (512m genuine overlap) includes actual
    # geotagged eastern observation platform. Acquisition single original
    # 2048-square 0.5m LiDAR raster. Registration-only, no gameplay edits.
    bbox=[366286,7649630,367310,7650654]
    b,h,meta=get(MNT,bbox,2048,"dem")
    assert np.array_equal(h_old[:,1024:],h[:,:1024]),"independent source overlap mismatch"
    raw=np.ascontiguousarray(h,dtype="<f4").tobytes()
    (out/"height-east.f32").write_bytes(raw)
    (out/"originals/east-MNT.tif").write_bytes(b)
    photos=[
       ("01","https://upload.wikimedia.org/wikipedia/commons/3/31/Krater_Dolomieu_2024_01.jpg","2686df898a03a62ddaef5e0e8bd8975a124704ff",4032,3024,-21.245072,55.719586,2483.846,236.35177595628),
       ("02","https://upload.wikimedia.org/wikipedia/commons/e/e9/Krater_Dolomieu_2024_02.jpg","32f1286ac68cd96c124afd3382e29c73400ee1f8",3890,2918,-21.245139,55.719586,2483.916,242.81033310673),
       ("06","https://upload.wikimedia.org/wikipedia/commons/c/c9/Krater_Dolomieu_2024_06.jpg","02fbd4762b99fc80231833d9ae3e6ad986a0012a",4032,3024,-21.245072,55.719606,2492.248,253.80523672884),
    ]
    geo=osr.SpatialReference();geo.ImportFromEPSG(4326);geo.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    dst=osr.SpatialReference();dst.ImportFromEPSG(2975);dst.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    transform=osr.CoordinateTransformation(geo,dst)
    def degree(q):return float(q[0])+float(q[1])/60+float(q[2])/3600
    data=[]
    board=Image.new("RGB",(1536,428),(20,23,26));draw=ImageDraw.Draw(board)
    for i,(ident,url,expected,w,ht,lat,lon,alt,heading) in enumerate(photos):
        by=subprocess.check_output(["curl","-A","TireChaosSourceReview/1.0 (Wikimedia Commons CC BY-SA4 photo registration research)","-fsSL","--retry","2","--max-time","120",url])
        assert hashlib.sha1(by).hexdigest()==expected,(ident,hashlib.sha1(by).hexdigest(),expected)
        image=Image.open(io.BytesIO(by));assert image.size==(w,ht)
        exif=image.getexif();gps=exif.get_ifd(34853);camera=exif.get_ifd(34665)
        la=degree(gps[2])*(-1 if gps[1]=="S" else 1);lo=degree(gps[4])*(-1 if gps[3]=="W" else 1);al=float(gps[6]);hd=float(gps[17])
        assert abs(la-lat)<.000003 and abs(lo-lon)<.000003 and abs(al-alt)<.02 and abs(hd-heading)<.02
        assert gps[16]=="T" and int(camera[41989])==24
        assert abs(float(camera[37386])-6.86)<.015
        E,N,_=transform.TransformPoint(lo,la)
        x=int((E-bbox[0])*2);y=int((bbox[3]-N)*2)
        assert 0<=x<2048 and 0<=y<2048
        source_ground=float(h[y,x])
        data.append({"id":ident,"original_page":"https://commons.wikimedia.org/wiki/File:Krater_Dolomieu_2024_"+ident+".jpg","author":"Olaf2 (Olaf Meister), Wikimedia Commons","license":"CC BY-SA 4.0 https://creativecommons.org/licenses/by-sa/4.0/","url":url,"sha1":expected,"sha256":sha(by),"bytes":len(by),"original_size":[w,ht],"exif_orientation":int(exif.get(274,1)),"date_taken":str(camera.get(36867,"")),"camera_gps_lat_lon":[la,lo],"gps_altitude_m":al,"reported_true_heading_deg":hd,"physical_focal_mm":float(camera[37386]),"equiv_35mm_focal_mm":int(camera[41989]),"camera_E_N_EPSG2975":[E,N],"actual_current_source_ground_m":source_ground,"gps_alt_minus_source_ground_m":al-source_ground,"accuracy_note":"Consumer phone location, heading and altitude are initial priors, not surveyed camera or same epoch."})
        (out/"originals"/("olaf2_"+ident+".jpg")).write_bytes(by)
        im=ImageOps.exif_transpose(image);im.thumbnail((512,384))
        draw.text((i*512+6,3),"Olaf2 CC BY-SA4 / real crater 2024 / "+ident,fill="white")
        draw.text((i*512+6,19),"EXIF heading %.1f / source ground %.1f"%(hd,source_ground),fill="white")
        board.paste(im,(i*512,44))
    board.save(out/"verified-originals.jpg",quality=92)
    manifest={"source_dem":META,"source_existing_contiguous_manifest_sha256":sha(previous.read_bytes()),"east_extension":{"bbox":bbox,"source":meta,"height_sha256":sha(raw),"overlap_posts":int(h[:,:1024].size),"overlap_max_abs_error_m":float(np.max(np.abs(h_old[:,1024:]-h[:,:1024]))),"overlap_exact":True},"original_photographs":data,"source_only":True,"license_note":"IGN elevation Open Licence 2.0 separately preserved; all Olaf2 photographs CC BY-SA4.0; any derived photographic assets must retain attribution/license, indicate modifications. Consumer photo EXIF does not establish exact survey camera."}
    (out/"SOURCES.json").write_text(json.dumps(manifest,indent=2))
    (out/"NOTICE.md").write_text("Original Piton crater photos by Olaf2 (Olaf Meister), Wikimedia Commons, 18 July 2024, CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/); original URLs and byte hashes in SOURCES.json. Original measured eastern extension IGN LiDAR HD MNT, Licence Ouverte 2.0. No geographic registration of photos beyond original geotags yet; source-only proof.\n")
    print("PITON REAL OBLIQUE ACQUIRED",json.dumps(manifest),flush=True)
if __name__=="__main__":main()
