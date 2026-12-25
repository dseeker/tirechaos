#!/usr/bin/env python3
import concurrent.futures,hashlib,io,json,pathlib,time,urllib.request,urllib.parse
from PIL import Image
R=pathlib.Path(__file__).parent; RAW=R/'raw';OUT=R/'assets';RAW.mkdir(exist_ok=True);OUT.mkdir(exist_ok=True)
E,N=697527.5000009,5154144.9998786; WX,WZ=-12.,0.
X0,Z0=-2560.,-2560.; X1,Z1=2560.,2560.
B=(E+X0-WX,N-(Z1-WZ),E+X1-WX,N-(Z0-WZ));PIX=1.25;S=1024;G=4;L=S*PIX
ENDPOINT='https://geoservices.buergernetz.bz.it/mapproxy/service'; LAYER='p_bz-Orthoimagery:Aerial-2023-RGB'
def sha(b):return hashlib.sha256(b).hexdigest()
def fetch(rc):
 r,c=rc;bbox=(B[0]+c*L,B[3]-(r+1)*L,B[0]+(c+1)*L,B[3]-r*L)
 p=dict(service='WMS',version='1.3.0',request='GetMap',layers=LAYER,styles='',format='image/jpeg',transparent='false',crs='EPSG:25832',bbox=','.join(f'{v:.7f}' for v in bbox),width=S,height=S)
 u=ENDPOINT+'?'+urllib.parse.urlencode(p); path=RAW/f'r{r}_c{c}.jpg'
 for i in range(2):
  try:
   if path.exists(): data=path.read_bytes()
   else:
    with urllib.request.urlopen(u,timeout=40) as res:
     assert res.status==200; data=res.read(3000000)
   assert data[:2]==b'\xff\xd8',str(data[:100]); img=Image.open(io.BytesIO(data));assert img.mode=='RGB' and img.size==(S,S);img.load()
   if not path.exists():path.write_bytes(data)
   print(r,c,len(data),flush=True)
   return rc,dict(row=r,col=c,source_url=u,bbox_epsg25832_outer=bbox,pixel_center_top_left=[bbox[0]+PIX/2,bbox[3]-PIX/2],file=path.name,bytes=len(data),sha256=sha(data),type='JPEG')
  except Exception:
   if i:raise
   time.sleep(2)
with concurrent.futures.ThreadPoolExecutor(4) as pool: sources=dict(pool.map(fetch,[(r,c) for r in range(G) for c in range(G)]))
im=Image.new('RGB',(S*G,S*G))
for (r,c),v in sources.items():im.paste(Image.open(RAW/v['file']).convert('RGB'),(c*S,r*S))
for (r,c),v in sources.items():assert im.crop((c*S,r*S,(c+1)*S,(r+1)*S)).tobytes()==Image.open(RAW/v['file']).convert('RGB').tobytes()
# Raw source bytes archived; runtime RGB high-quality JPEG, avoids giant lossless atlas.
p=OUT/'schlern_playable_ortho_125cm.jpg';im.save(p,quality=95,subsampling=0,optimize=True)
m={'source':'Autonomous Province of Bolzano – South Tyrol; Ufficio Pianificazione territoriale e cartografia, Orthophoto 2023 RGB','source_metadata':'https://data.civis.bz.it/it/dataset/ortofoto-2023','license':'CC BY 4.0 (explicit dataset description, stricter than catalog CC0 heading)','license_url':'https://creativecommons.org/licenses/by/4.0/','attribution':'Provincia Autonoma di Bolzano — Ufficio Pianificazione territoriale e cartografia, Ortofoto 2023. Modified by WMS resampling, mosaicking and gameplay contrast derivation.','source_native_resolution_m':.2,'actual_rendered_wms_output_resolution_m':PIX,'output_note':'Georeferenced official WMS rendered output at 1.25m/pixel, not original native 20cm; aerial imagery, not rock heights; source includes photographic lighting/cast shadows. Runtime JPEG re-encoded at quality95 4:4:4; exact raw JPEGs retained.','source_layer':LAYER,'crs':'EPSG:25832 / ETRS89 UTM32N','bbox_epsg25832_outer':B,'geotransform':[B[0],PIX,0,B[3],0,-PIX],'pixel_center_top_left':[B[0]+PIX/2,B[3]-PIX/2], 'pixel_center_bottom_right':[B[2]-PIX/2,B[1]+PIX/2], 'image_size':[4096,4096],'coverage_m2':(X1-X0)*(Z1-Z0),'game_anchor_utm':[E,N],'game_anchor_xz':[WX,WZ],'game_xz_bounds':[[X0,Z0],[X1,Z1]],'uv_equation':'u=(world_x+2560)/5120; v=(world_z+2560)/5120; valid 0..1, first center=0.5/4096. Use original 4.103m macro terrain exterior fallback outside playable edge, with inward feather.','source_count':len(sources),'source_raw_bytes':sum(v['bytes'] for v in sources.values()),'source_tiles':list(sources.values()),'decoded_source_mosaic_exact_pixel_check':True,'runtime_rgb':{'file':p.name,'bytes':p.stat().st_size,'sha256':sha(p.read_bytes())}}
(OUT/'schlern_playable_ortho_125cm.json').write_text(json.dumps(m,indent=2)+'\n');print('runtime',p.stat().st_size,m['runtime_rgb']['sha256'])
