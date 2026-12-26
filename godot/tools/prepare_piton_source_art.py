#!/usr/bin/env python3
"""Real IGN source photo illumination estimate and licensed original PBR maps.
Never alters source elevation, never identifies inferred sun as source metadata.
"""
import argparse,hashlib,io,json,pathlib,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import map_coordinates,gaussian_filter
SHA=lambda b:hashlib.sha256(b).hexdigest()
MD5=lambda b:hashlib.md5(b).hexdigest()
def get(url):
    return subprocess.check_output(["curl","-A","TireChaosAssetReview/1.0 (bounded original natural rock material)","-fsSL","--retry","2","--max-time","120",url])
def main():
    parser=argparse.ArgumentParser();parser.add_argument("--source",type=pathlib.Path,required=True);parser.add_argument("--out",type=pathlib.Path,required=True);parser.add_argument("--proof",type=pathlib.Path,required=True);a=parser.parse_args()
    p=a.source;out=a.out;out.mkdir(parents=True,exist_ok=True);a.proof.mkdir(parents=True,exist_ok=True)
    m=p/"SOURCES.json";assert SHA(m.read_bytes())=="c40e40fc139256305a69fb7f448ccf669ff2a68185ef96dd959892ce41400807"
    area=json.loads(m.read_text())["area"];raw=(p/"height.f32").read_bytes();rgb=(p/"orthophoto.png").read_bytes()
    assert SHA(raw)==area["height_raw_sha256"] and SHA(rgb)==area["photo_png_sha256"]
    h=np.frombuffer(raw,dtype="<f4").reshape(2048,2048)
    original=np.asarray(Image.open(io.BytesIO(rgb)),dtype=np.float32)/255
    linear=np.where(original<=.04045,original/12.92,((original+.055)/1.055)**2.4)
    h2=h.reshape(512,4,512,4).mean((1,3));yy,xx=np.indices(h2.shape,dtype=float);dy,dx=np.gradient(h2,2)
    # Independent prior 4m fit searched all azimuths 10deg / elevations 5deg,
    # then refined grid 44..66deg azimuth and 10..26deg elevation by 2deg,
    # ambient grid .04..35. Lowest log-luma residual at 56/18/.10.
    # This is inferred illumination, not camera/EXIF calibration.
    az,el,ambient=56.,18.,.10
    azr,elr=np.deg2rad([az,el]);sx=np.sin(azr);sy=-np.cos(azr)
    horizon=np.full(h2.shape,-1000.,dtype=np.float32)
    for d in np.arange(2,640,4):
        t=map_coordinates(h2,[yy+sy*d/2,xx+sx*d/2],order=1,mode="constant",cval=-10000.0)
        horizon=np.maximum(horizon,(t-h2)/d)
    visibility=horizon<np.tan(elr)
    norm=np.sqrt(1+dx*dx+dy*dy)
    cosine=np.maximum(0,(np.sin(elr)-dx*sx*np.cos(elr)-dy*sy*np.cos(elr))/norm)
    illumination=ambient+(1-ambient)*visibility*cosine
    lit_floor=visibility & (1/norm>.75)
    reference=float(np.median(illumination[lit_floor]))
    approx=gaussian_filter(illumination,.65)
    factor=np.clip(reference/np.maximum(approx,.001),.5,3.8)
    factor_full=np.asarray(Image.fromarray(factor.astype(np.float32),"F").resize((2048,2048),Image.Resampling.BICUBIC))
    # Exactly fade back to unchanged archival source at exterior 16m seam.
    edge=np.minimum(np.arange(2048)+.5,2048-np.arange(2048)-.5)*.5
    e=np.minimum(edge[:,None],edge[None,:])/16;w=np.clip(e,0,1);w=w*w*(3-2*w)
    factor_full=1+(np.clip(factor_full,.5,3.8)-1)*w
    corrected=np.clip(linear*factor_full[...,None],0,1)
    srgb=np.where(corrected<=.0031308,12.92*corrected,1.055*np.power(corrected,1/2.4)-.055)
    derived=np.uint8(np.round(np.clip(srgb,0,1)*255))
    Image.fromarray(derived,"RGB").save(out/"continuous_delit.png",compress_level=6)
    y1=linear@np.array([.2126,.7152,.0722]);y2=corrected@np.array([.2126,.7152,.0722])
    shadow_big=np.asarray(Image.fromarray(np.uint8(~visibility)*255).resize((2048,2048),Image.Resampling.NEAREST))>128
    interior=w>.99
    shadow_mask=shadow_big&interior
    lit_mask=~shadow_big&interior
    stats={"estimated_solar_azimuth_deg":az,"estimated_solar_elevation_deg":el,"ambient_fraction":ambient,"prior_fit_log_luminance_correlation":.816556277,"prior_fit_log_luminance_slope":.965176661,"prior_fit_log_residual_std":.486254919,"fit_note":"Approximate best residual fit on original 4m survey/photo; not known original lighting or radiometric albedo. Ray cast source DEM at 2m, 640m bounded horizon, diffuse cosine and ambient. Derived color only; no altered elevation.","reference_illumination":reference,"shadow_fraction":float(shadow_mask.mean()),"shadow_median_luminance_raw":float(np.median(y1[shadow_mask])),"shadow_median_luminance_corrected":float(np.median(y2[shadow_mask])),"lit_median_luminance_raw":float(np.median(y1[lit_mask])),"lit_median_luminance_corrected":float(np.median(y2[lit_mask])),"finite":bool(np.isfinite(corrected).all()),"correction_factor_percentiles":np.percentile(factor_full,[0,10,50,90,100]).tolist(),"edge_fade_m":16.0}
    assert stats["finite"] and stats["shadow_median_luminance_corrected"]>stats["shadow_median_luminance_raw"]*1.7
    assert .5<stats["lit_median_luminance_corrected"]/stats["lit_median_luminance_raw"]<1.6
    board=Image.new("RGB",(1536,1044),(20,23,26));d=ImageDraw.Draw(board)
    for i,(label,image) in enumerate([("ORIGINAL IGN aerial RGB / includes source shadows",Image.open(io.BytesIO(rgb))),("SOURCE DERIVED illumination-corrected RGB / not calibrated albedo",Image.fromarray(derived)),("Measured DEM ray-traced direct visibility / inferred sunlight",Image.fromarray(np.uint8(visibility)*255).convert("RGB")),("Measured illumination multiplier (0.5x..3.8x)",Image.fromarray(np.uint8(np.clip((factor-.5)/3.3,0,1)*255)).convert("RGB"))]):
        bx=(i%2)*768;by=(i//2)*522;d.text((bx+8,by+4),label,fill="white")
        board.paste(image.resize((768,496)),(bx,by+26))
    board.save(a.proof/"delighting-source-proof.jpg",quality=92)
    assets={}
    for asset,channels in [("dark_rock",["disp"]),("dark_rock_02",["diff","nor_gl","rough","ao","disp"])]:
        info=json.loads(get("https://api.polyhaven.com/info/"+asset));files=json.loads(get("https://api.polyhaven.com/files/"+asset))
        maps={};folder=out/asset;folder.mkdir(exist_ok=True)
        for channel in channels:
            names={"disp":["displacement","disp"],"diff":["diffuse","diff","albedo"],"nor_gl":["nor_gl","normal_gl"],"rough":["rough","roughness"],"ao":["ao","ambient_occlusion","ambient occlusion"]}
            key=next((k for k in files if k.lower() in names[channel]),None)
            assert key is not None,(asset,channel,list(files))
            entry=files[key]["2k"];ext="png" if channel=="disp" and "png" in entry else "jpg" if "jpg" in entry else "png"
            spec=entry[ext];b=get(spec["url"])
            assert MD5(b)==spec["md5"],(asset,channel,MD5(b),spec["md5"])
            name=channel+"."+ext;(folder/name).write_bytes(b)
            proof_image=Image.open(io.BytesIO(b));assert proof_image.size==(2048,2048)
            maps[channel]={"file":name,"source_url":spec["url"],"provider_md5":spec["md5"],"sha256":SHA(b),"bytes":len(b),"size":list(proof_image.size),"mode":proof_image.mode}
        assets[asset]={"official_page":"https://polyhaven.com/a/"+asset,"license":"CC0 https://creativecommons.org/publicdomain/zero/1.0/","source_metadata":info,"files":maps,"geology_limit":"Natural photographed rock analogue only; no claim exact basalt or actual volcanic site."}
    manifest={"source_IGN_manifest_sha256":SHA(m.read_bytes()),"original_height_sha256":SHA(raw),"original_photo_sha256":SHA(rgb),"derived_delit_sha256":SHA((out/"continuous_delit.png").read_bytes()),"illumination_estimate":stats,"source_rock_materials":assets}
    (out/"SOURCES.json").write_text(json.dumps(manifest,indent=2))
    (out/"NOTICE.md").write_text("Piton source imagery IGN BD ORTHO RGB / IGN LiDAR HD MNT, Licence Ouverte 2.0; source-derived approximate illumination correction only, not calibrated albedo. Original Dark Rock and Dark Rock 02 Poly Haven CC0 natural photographed rock analogue materials, not verified volcanic basalt. All source URLs and byte hashes in SOURCES.json. No terrain alteration or actual eruption claim.\n")
    print("PITON ART SOURCE OK",json.dumps(manifest),flush=True)
if __name__=="__main__":main()
