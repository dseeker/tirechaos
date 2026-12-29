from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import json,re,hashlib,sys
import numpy as np
from scipy.ndimage import map_coordinates
D=Path(sys.argv[1] if len(sys.argv)>1 else 'research/everest-sentinel-geographic-source-20251117')
M=json.loads((D/'SOURCE-MANIFEST.json').read_text());q=np.load(D/'ACTUAL-EVEREST-WORLD-SOURCE-SAMPLES.npz',allow_pickle=False)
P=Path(sys.argv[2] if len(sys.argv)>2 else 'godot/assets/elevation/everest/everest_dem_30m.tres');raw=P.read_bytes();assert hashlib.sha256(raw).hexdigest()==M['game_DEM_sha256']
a=np.fromstring(re.search(rb'elevation_m\s*=\s*PackedFloat32Array\(([^)]*)\)',raw).group(1).decode(),sep=',').reshape(257,257)
dz,dx=np.gradient(a,30,30);n=np.stack((-dx,np.ones_like(dx),-dz),axis=-1);n/=np.linalg.norm(n,axis=2,keepdims=True)
az,el=np.radians([M['source_sun_azimuth_deg'],M['source_sun_elevation_deg']]);sun=np.array([np.sin(az)*np.cos(el),np.sin(el),-np.cos(az)*np.cos(el)])
incident=n@sun;grid=np.arange(769)/3.;v,u=np.meshgrid(grid,grid,indexing='ij')
dot=map_coordinates(incident,[v,u],order=1,mode='nearest',prefilter=False)
scl=q['SCL'];facts={'actual_existing_DEM_source_sha256':M['game_DEM_sha256'],'source_photo_sun_direction_world_xyz':sun.tolist(),'actual_source_DEM_local_normal_dot_source_sun_proxy_not_ray_shadow':{str(k):{'count':int((scl==k).sum()),'dot_median':float(np.median(dot[scl==k])),'fraction_dot_below_0':float((dot[scl==k]<0).mean())} for k in np.unique(scl)}}
(D/'GEOGRAPHIC-DEM-SOURCE-ALIGNMENT.json').write_text(json.dumps(facts,indent=2)+'\n')
# Exact existing DEM sampled 30m relief; diagnostic Lambert local normal
# not direct source shadow map, not game screenshot.
height=map_coordinates(a,[v,u],order=1,mode='nearest',prefilter=False)
h=(height-a.min())/(a.max()-a.min());lum=np.clip(.22+.68*np.maximum(dot,0),0,1);terrain=(np.stack([.69+.21*h,.73+.18*h,.77+.15*h],axis=-1)*lum[:,:,None]*255).astype(np.uint8)
classes={2:(68,58,87),5:(169,126,75),6:(35,121,161),8:(235,133,220),9:(255,107,194),11:(197,222,239)}
scl_img=np.zeros((*scl.shape,3),np.uint8)
for k,c in classes.items():scl_img[scl==k]=c
confidence=np.zeros((*scl.shape,3),np.uint8)
for name,c in [('source_confirm_snow_ice',(196,225,249)),('source_confirm_nonvegetated_bare_ground',(194,140,80)),('source_other_landcover',(35,142,154)),('source_unknown_mask',(79,68,99))]:confidence[q[name]]=c
photo=Image.open(D/'actual-sentinel-BOA-rgb-display-not-albedo.png').convert('RGB');assert photo.size==(769,769)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';f=ImageFont.truetype(font,21);small=ImageFont.truetype(font,18);title=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',31)
board=Image.new('RGB',(1580,1740),(19,25,32));draw=ImageDraw.Draw(board)
draw.text((18,10),'Actual Everest geographic source • 7.68 × 7.68 km existing game domain',font=title,fill=(245,244,238));draw.text((18,51),'Contains modified Copernicus Sentinel data (2025) • 17 Nov 2025 • 45RVL • no change to 30 m DEM',font=f,fill=(193,209,221))
views=[(photo,'1 Actual Sentinel 10m BOA RGB • display only; not albedo'),(Image.fromarray(scl_img),'2 Actual 20m source scene classification (nearest to game posts)'),(Image.fromarray(confidence),'3 Independent confirmed snow / bare / other / unknown mask'),(Image.fromarray(terrain),'4 Existing game GLO-30 DEM • source sun local-normal diagnostic')]
for i,(im,label) in enumerate(views):
 x=(i%2)*790+10;y=(i//2)*810+90;board.paste(im,(x,y))
 draw.text((x+4,y+775),label,font=f,fill=(245,241,231))
 # summit source geographic point, marker only in display board.
 sx=x+390;sy=y+180;draw.ellipse((sx-8,sy-8,sx+8,sy+8),outline=(255,220,72),width=3);draw.line((sx-14,sy,sx+14,sy),fill=(255,220,72),width=2);draw.line((sx,sy-14,sx,sy+14),fill=(255,220,72),width=2)
draw.text((18,1704),'Yellow mark: current geographic summit reference • Pale blue snow • Ochre bare • Teal water/other • Purple dark or unknown',font=small,fill=(188,205,221))
out=D/'actual-everest-geographic-source-comparison-board.jpg';board.save(out,quality=92);print(out,hashlib.sha256(out.read_bytes()).hexdigest());print(json.dumps(facts,indent=2))

