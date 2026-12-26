#!/usr/bin/env python3
"""Derive survey-aligned terrain color and habitat masks from official open data.
Requires system Python GDAL, numpy, Pillow; inputs are exact official source
8 WMS quadrant JPEGs and CC0 WFS geology + potential forest polygons.
The atlas is a gameplay art classification, not a scientific vegetation survey.
"""
import argparse,hashlib,json,zlib
from pathlib import Path
import numpy as np
from osgeo import gdal,ogr,osr
from PIL import Image,ImageFilter
N=2048; BBOX=(693326.25,5149943.75,701728.75,5158346.25); M=(BBOX[2]-BBOX[0])/N
SRC='https://geoservices.buergernetz.bz.it/mapproxy/service'
FURL='https://geoservices6.civis.bz.it/geoserver/p_bz-Forestry/ows'
GURL='https://geoservices8.civis.bz.it/geoserver/p_bz-Inspire/ows'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def grid(path,key,values):
 src=ogr.Open(str(path)); lyr=src.GetLayer(); drv=ogr.GetDriverByName('Memory'); mem=drv.CreateDataSource('mem'); srs=osr.SpatialReference();srs.ImportFromEPSG(25832); dst=mem.CreateLayer('class',srs,ogr.wkbUnknown);dst.CreateField(ogr.FieldDefn('class',ogr.OFTInteger))
 for feature in lyr:
  val=values.get(feature.GetField(key),0)
  if not val:continue
  f=ogr.Feature(dst.GetLayerDefn());f.SetField('class',val);f.SetGeometry(feature.GetGeometryRef());dst.CreateFeature(f)
 ds=gdal.GetDriverByName('MEM').Create('',N,N,1,gdal.GDT_Byte);ds.SetGeoTransform((BBOX[0],M,0,BBOX[3],0,-M));ds.SetProjection(srs.ExportToWkt());gdal.RasterizeLayer(ds,[1],dst,options=['ATTRIBUTE=class']);return ds.ReadAsArray()
def smoothstep(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def blur(v,r):return np.asarray(Image.fromarray(np.uint8(np.clip(v,0,1)*255)).filter(ImageFilter.GaussianBlur(r)),dtype=np.float32)/255

def main():
 ap=argparse.ArgumentParser();ap.add_argument('raw',type=Path);ap.add_argument('survey',type=Path);ap.add_argument('out',type=Path);a=ap.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 imgs={};sources={}
 for band in ['RGB','CIR']:
  im=Image.new('RGB',(N,N))
  for y in range(2):
   for x in range(2):
    p=a.raw/f'schlern-ortho-{band}-{x}-{y}.jpg';tile=Image.open(p);tile.load();assert tile.size==(1024,1024);im.paste(tile,(1024*x,1024*y));sources[p.name]=sha(p)
  imgs[band]=np.asarray(im,dtype=np.float32)/255
 c=imgs['CIR'];rgb=imgs['RGB'];lum=rgb@np.array([.2126,.7152,.0722],dtype=np.float32)
 geo=a.raw/'schlern-GE.GeologicUnit.geojson';forest=a.raw/'schlern-ForestTypes.geojson';sources[geo.name]=sha(geo);sources[forest.name]=sha(forest)
 lith=grid(geo,'LITHOLOGY_VALUE',{'carbonateSedimentaryRock':1,'porphyry':2,'andesite':3})
 groups=grid(forest,'WGRU_BEZ_I',{'Piceo-abieteti':1,'Peccete subalpine':2,'Peccete montane':1,'Larici-cembrete':3,'Mughete e bassofusti di ontano verde':4,'Pinete':5,'Piceo-abieti-faggete':1,'Lariceti':3,'Faggete':6,'Querceti':6,'Querco-pinete':5,'Boschi ripariali':6,'Boschi di latifoglie':6,'Orno-ostrieti':6})
 raw=zlib.decompress((a.survey/'schlern_lossless.bin').read_bytes());w=3361;pred=np.frombuffer(raw[:w*w*4],'<i4').reshape(w,w);dtm=(np.cumsum(np.cumsum(pred,axis=0,dtype=np.int64),axis=1,dtype=np.int64)*.01).astype(np.float32);ex=np.frombuffer(raw[w*w*4:],'<u4').reshape(-1,2);dtm.view('<u4').ravel()[ex[:,0]]=ex[:,1];ix=np.clip(np.rint(((np.arange(N)+.5)*M)/2.5-.5).astype(int),0,w-1);h=dtm[np.ix_(ix,ix)];gy,gx=np.gradient(h,M);slope=np.hypot(gx,gy)
 # CIR red excess is a vegetation indicator, not a calibrated NDVI. Do not
 # mistake naturally dark photographic shadow for dense forest; require
 # vegetation signal and mapped potential forest, actual elevation/slope.
 red=(c[:,:,0]-c[:,:,1])/(c[:,:,0]+c[:,:,1]+.08)
 vegetation=blur(smoothstep(.04,.31,red)*smoothstep(.07,.20,c[:,:,0]),1.4)
 # Dense conifer crowns in the RGB image are darker than light open alpine
 # grass; vegetated red CIR and mapped forest types gate candidate canopy.
 dark=1-smoothstep(.27,.53,lum); forestpotential=(groups>0)&(groups!=4)
 canopy=blur(vegetation*dark*forestpotential*smoothstep(0,.3,c[:,:,0])*(1-smoothstep(2090,2350,h))*(1-smoothstep(.72,1.3,slope)),1.6)
 scrub=blur(vegetation*(groups==4)*(1-smoothstep(2290,2510,h)),1.0)
 # Chroma and material average preserve mapped geographic boundaries but
 # deliberately suppress baked sun/shade. Near real PBR still supplies
 # albedo/roughness/normal and physical lighting.
 grass=np.array([.38,.40,.22],np.float32);wood=np.array([.15,.22,.15],np.float32)
 porph=blur((lith==2).astype(np.float32),7);andes=blur((lith==3).astype(np.float32),7)
 stone=np.array([.65,.63,.57])*(1-porph[...,None]-andes[...,None])+np.array([.54,.42,.37])*porph[...,None]+np.array([.52,.49,.43])*andes[...,None]
 chroma=rgb/(lum[:,:,None]+.12);chromatic=np.clip(chroma*.72+.25,.65,1.23)
 macro=stone*(1-vegetation[...,None])+grass*vegetation[...,None];macro=macro*(1-canopy[...,None])+wood*canopy[...,None];macro=macro*(.81+.19*chromatic);macro*=np.clip(.93+.17*(lum-.43),.86,1.08)[...,None]
 macro=np.clip(macro,0,1);Image.fromarray(np.uint8(macro*255)).save(a.out/'schlern_macro.jpg',quality=93,subsampling=0)
 masks=np.stack([canopy,vegetation,lith.astype(np.float32)/4,np.clip(groups.astype(np.float32)/8+scrub*.06,0,1)],axis=-1)
 Image.fromarray(np.uint8(np.clip(masks,0,1)*255),'RGBA').save(a.out/'schlern_habitat.png')
 playable=(np.abs(np.arange(N)[None,:]*M-4200)<2560)&(np.abs(np.arange(N)[:,None]*M-4200)<2560)
 manifest={'schema':1,'source_bbox_epsg25832':BBOX,'width':N,'height':N,'pixel_width_m':M,'source_world_min_xz':[-4213.25,-4201.25],'map_width_m':BBOX[2]-BBOX[0],'source_url':SRC,'source_layers':['p_bz-Orthoimagery:Aerial-2023-RGB','p_bz-Orthoimagery:Aerial-2023-CIR'],'source_metadata':['https://data.civis.bz.it/it/dataset/ortofoto-2023','https://data.civis.bz.it/it/dataset/ortofoto-2023-cir'],'license':'CC BY 4.0 (orthophotos, stricter explicit dataset license); CC0 1.0 (WFS classifications)','attribution':'Provincia Autonoma di Bolzano — Ufficio Pianificazione territoriale e cartografia, Orthophoto 2023 / CIR; Ufficio Geologia e Prove Materiali, Geologic Unit; Ufficio Pianificazione forestale, ForestTypes. Modified survey-aligned gameplay material/habitat classification.','license_url':'https://creativecommons.org/licenses/by/4.0/','classification_metadata':['https://data.civis.bz.it/dataset/inspire-unita-geologiche-geologic-unit','https://data.civis.bz.it/dataset/foreste-tipi-forestali-tipologie-forestali'],'wfs_sources':[GURL,FURL],'source_sha256':sources,'mask_channels':'R=canopy likelihood, G=vegetation indicator, B=official lithology class/4, A=potential forest group/8 + small shrub signal; use nearest B/A class','limits':'RGB/CIR WMS JPEG 4.103m pixels, not original 20cm; canopy is a bounded visual classification from imagery, not mapped trunk positions or scientific NDVI; WFS ForestTypes is potential not actual forest; real DTM geometry unchanged; baked shadow is deliberately suppressed, not calibrated reflectance.','rock_classes':{'1':'carbonate sedimentary','2':'porphyry','3':'andesite'},'forest_groups':{'1':'spruce/fir','2':'subalpine spruce','3':'larch/stone pine','4':'dwarf pine/green alder','5':'pine','6':'broadleaf/mixed'},'playable_stats':{'canopy_gt_0p3_fraction':float(np.mean(canopy[playable]>.3)),'vegetation_gt_0p4_fraction':float(np.mean(vegetation[playable]>.4)),'lithology_counts':{str(k):int(np.sum((lith==k)&playable)) for k in range(4)},'forest_type_counts':{str(k):int(np.sum((groups==k)&playable)) for k in range(7)}}}
 (a.out/'art_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print(json.dumps(manifest['playable_stats'],indent=2))
if __name__=='__main__':main()
