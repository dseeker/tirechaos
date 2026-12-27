#!/usr/bin/env python3
"""Build a 2m geo-registered, confidence-premultiplied observed chroma atlas.
Source is the exact previously pinned OPW 1m GDAL average orthophoto, not the
raw 10cm RGB or a direct ground albedo. No source luminance enters the shader.
"""
import argparse, hashlib, json
from pathlib import Path
from osgeo import gdal
import numpy as np
from PIL import Image
BASE="https://s3.eu-west-1.amazonaws.com/catalogue.floodinfo.opw/coastal_aerial_lidar_survey_2021_sw_coast/"
PHOTOS={"430000_598000":"9def76ca88ac44d8887ae4737ec5c963f091c37b4973fd70758d9ea061db7a36","431000_597000":"f9d6e4aad1d71aeaf093e11148cada8e62fc713406078385d3ec85de7559fd33","431000_598000":"908520704d0bc71b5f0258c762c513e6327bb12da66b1ca87e6f421703101682","431000_599000":"69a8b8bf54222f6ea91c5940323950737e83fa0e5d17d6a87b0bd211b405c263"}
DTMS={"430000_598000":"8eb3d845e538036f63ff380c361e9688dd0fdc366d2e38b508f21e9cdf0d3d65","431000_597000":"8f39b021822a760766ab153331482c2be73268cfa0f7d345a1d7459de9c4e852","431000_598000":"f11b3efd48965445dc3ff9f5817bdd5af836d14abf3c41eb3b592f55fc0bde7e","431000_599000":"edc12fc416658c959be7ca4881ca7ad63a8b1ea967916c541c0ef412f274264f"}
Y=np.array([.2126,.7152,.0722],dtype=np.float64)
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def smoothstep(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def srgb(a):
 x=a.astype(np.float64)/255
 return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def build(ortho,dtm,out):
 out.mkdir(parents=True,exist_ok=True)
 atlas=np.zeros((1500,1000,4),np.uint8)
 report={"license":"Contains Irish Public Sector Data (Office of Public Works) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence.","source_capture":"2021-08-27 to 2021-11-24","crs":"EPSG:2157","origin_en":[430000,600000],"bounds_en":[430000,597000,432000,600000],"m_per_texel":2,"size":[1000,1500],"runtime_world_xz_origin":[-1230,-1470],"runtime_world_size_m":[2000,3000],"actual_raw_source_base":BASE,"scope":"exact previously verified 1m average official source RGB, linear area-average to 2m; premultiplied confidence chroma only, source luminance never applied to PBR or direct RGB as albedo; no terrain/geometry/physics or UV remap beyond verified actual same coordinate placement","tiles":{}}
 for key in PHOTOS:
  pp=ortho/(key+".tif");dd=dtm/(key+".tif");ds=gdal.Open(str(pp));zd=gdal.Open(str(dd));arr=ds.ReadAsArray();z=zd.ReadAsArray()
  assert arr.shape==(3,1000,1000) and z.shape==(2000,2000)
  assert hashlib.sha256(arr.tobytes()).hexdigest()==PHOTOS[key] and sha(dd)==DTMS[key]
  e,n=map(int,key.split("_"));assert list(ds.GetGeoTransform())==[float(e),1.,0.,float(n+1000),0.,-1.]
  assert list(zd.GetGeoTransform())==[float(e),.5,0.,float(n+1000),0.,-.5]
  raw=arr.transpose(1,2,0);lin=srgb(raw);luma=lin@Y
  # Only photo pixels with complete overlapping actual 0.5m terrain
  # support and nonzero source image. Suppress dark/shadow confidence.
  valid=(z.reshape(1000,2,1000,2)>-9999).all(axis=(1,3))&np.any(raw>0,axis=2)
  conf=smoothstep(.04,.10,luma)*valid
  c=conf.reshape(500,2,500,2).mean(axis=(1,3))
  weighted=(lin*conf[:,:,None]).reshape(500,2,500,2,3).sum(axis=(1,3))
  ratio=weighted/np.maximum((weighted@Y)[:,:,None],1e-10)
  ratio=np.clip(ratio,.0,2.)
  ratio=ratio/np.maximum((ratio@Y)[:,:,None],1e-10)
  ratio=np.clip(ratio,0.,2.)
  enc=np.concatenate(((ratio*c[:,:,None])/2.,c[:,:,None]),axis=2)
  enc=np.uint8(np.rint(enc.clip(0,1)*255))
  x=(e-430000)//2;y=(600000-n-1000)//2
  atlas[y:y+500,x:x+500]=enc
  # Runtime decode uses same weights, clamps and normalizes again to preserve
  # actual physically evaluated base-material luminance after interpolation.
  conf8=enc[:,:,3]/255.; rr=enc[:,:,:3]/255.*2./np.maximum(conf8[:,:,None],.001); rr=rr/np.maximum((rr@Y)[:,:,None],1e-10)
  ok=conf8>.25
  base=lin[valid]
  report["tiles"][key]={"actual_gdal_average_rgb_decoded_sha256":PHOTOS[key],"actual_original_05m_dtm_sha256":DTMS[key],"actual_photo_average_file_sha256":sha(pp),"actual_positive_supported_source_1m_cells":int(valid.sum()),"actual_source_luma_p10_p50_p90":np.quantile(luma[valid],[.1,.5,.9]).tolist(),"actual_2m_confidence_gt_025_cells":int(ok.sum()),"actual_source_decoded_luma_conservation_max_abs":float(np.max(np.abs((rr@Y)[ok]-1.))),"actual_observed_supported_median_linear_rgb":np.median(base,axis=0).tolist(),"actual_tile_derivative_rgba_sha256":hashlib.sha256(enc.tobytes()).hexdigest()}
 img=out/"observed_macro_chroma.png";Image.fromarray(atlas).save(img,optimize=True)
 report["derived_png_sha256"]=sha(img);report["derived_raw_rgba_sha256"]=hashlib.sha256(atlas.tobytes()).hexdigest()
 report["actual_supported_1m_source_area_m2"]=sum(t["actual_positive_supported_source_1m_cells"] for t in report["tiles"].values())
 report["actual_atlas_confidence_gt_025_area_m2"]=int(np.count_nonzero(atlas[:,:,3]>64)*4)
 report["actual_direct_source_luminance_sampled_by_shader"]=False
 report["actual_codec"]="RGBA8 linear data; RGB = 0.5 * (source_chroma/luma) * A, A is confidence; zero unsupported. Normalize sampled RGB to luma1 then blend against base-albedo luminance."
 (out/"observed-macro-manifest.json").write_text(json.dumps(report,indent=2)+"\n")
 print(json.dumps(report,indent=2))
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--ortho",type=Path,required=True);p.add_argument("--dtm",type=Path,required=True);p.add_argument("--out",type=Path,required=True);args=p.parse_args();build(args.ortho,args.dtm,args.out)
