#!/usr/bin/env python3
"""Georegister original Sentinel-2 L2A native source windows to existing map.
No alterations to elevation; all derived roles/detail are optical evidence cues,
not exact land-cover or observed crevasse geometry.
"""
import argparse,json,hashlib,math,re,pathlib,zlib
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter, minimum_filter
from osgeo import gdal,osr
from PIL import Image,ImageDraw,ImageFont
parser=argparse.ArgumentParser();parser.add_argument('source',type=pathlib.Path);parser.add_argument('output',type=pathlib.Path);a=parser.parse_args()
r=a.source;o=a.output;o.mkdir(parents=True,exist_ok=True)
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
raw=json.loads((r/'spectral-native-crops.json').read_text());assert len(raw['crops'])==18 and not raw['failures']
for f in raw['crops']:assert sha(r/f['crop_file'])==f['crop_sha256']
dem_path=pathlib.Path(__file__).resolve().parents[1]/'assets/elevation/everest/everest_dem_30m.tres'
manifest=json.loads(dem_path.with_name('everest_manifest.json').read_text());assert sha(dem_path)==manifest['derived_resource_sha256']
h=np.fromstring(re.search(r'elevation_m = PackedFloat32Array\((.*?)\)',dem_path.read_text(),re.S).group(1),sep=',').reshape(257,257)
# True existing map coordinates. Output 768x768 10m area cells, sample centers.
N=768;step=10.; xs=-3840+(np.arange(N)+.5)*step;zs=-1920+(np.arange(N)+.5)*step
X,Z=np.meshgrid(xs,zs);lon=86.925+X/98372.76223844873;lat=27.988-Z/110819.25720041711
src=osr.SpatialReference();src.ImportFromEPSG(4326);src.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
dst=osr.SpatialReference();dst.ImportFromEPSG(32645);dst.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
transform=osr.CoordinateTransformation(src,dst);points=np.array(transform.TransformPoints(np.column_stack((lon.ravel(),lat.ravel())).tolist())).reshape(N,N,3);E,NORTH=points[:,:,0],points[:,:,1]
coords=np.array([(Z+1920)/30,(X+3840)/30]);alt=map_coordinates(h,coords,order=1,mode='nearest')
dz,dx=np.gradient(h,30,30);gx=map_coordinates(dx,coords,order=1,mode='nearest');gz=map_coordinates(dz,coords,order=1,mode='nearest')
norm=np.stack([-gx,np.ones_like(gx),-gz],axis=2);norm/=np.linalg.norm(norm,axis=2,keepdims=True)
slope=np.degrees(np.arccos(norm[:,:,1]))
def smooth(a,b,x):t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def source_band(id,name):
 d=np.full((N,N),np.nan,np.float32)
 for tile in [id,id.replace('T45RVM','T45RVL')]:
  f=next(x for x in raw['crops'] if x['id']==tile and x['band']==name)
  g=gdal.Open(str(r/f['crop_file']));gt=g.GetGeoTransform();v=g.ReadAsArray().astype(np.float32)
  xx=(E-gt[0])/gt[1]-.5;yy=(NORTH-gt[3])/gt[5]-.5
  m=(xx>=0)&(yy>=0)&(xx<=g.RasterXSize-1)&(yy<=g.RasterYSize-1)&~np.isfinite(d)
  vals=map_coordinates(v,[yy[m],xx[m]],order=1,mode='nearest')
  valid=vals>0;index=np.flatnonzero(m);d.flat[index[valid]]=np.maximum(0,vals[valid]*f['scale']+f['offset'])
 return d
def date(id,hasblue):
 bands={n:source_band(id,n) for n in ['red','green','nir','swir16']+(['blue'] if hasblue else [])}
 scl=np.load(r/(id+'-registered-scl.npy'));assert scl.shape==(384,384)
 scl=np.repeat(np.repeat(scl,2,axis=0),2,axis=1)
 prop=json.loads((r/(id+'-stac.json')).read_text())['properties'];az=math.radians(prop['view:sun_azimuth']);el=math.radians(prop['view:sun_elevation'])
 sun=np.array([math.sin(az)*math.cos(el),math.sin(el),-math.cos(az)*math.cos(el)])
 incidence=np.clip(norm@sun,0,1)
 clear=np.isin(scl,[4,5,6,11])&np.logical_and.reduce([np.isfinite(x) for x in bands.values()])
 # Correct only broad illumination cue from DEM; mountain cast shadows are
 # not proven. Strong shaded/edge uncertainty is explicitly downweighted.
 # Use NIR+visible brightness and actual NDSI/SWIR to avoid SCL overclaim.
 g=bands['green'];red=bands['red'];blue=bands.get('blue',g*1.04);nir=bands['nir'];swir=bands['swir16']
 vis=.2126*red+.7152*g+.0722*blue
 ndsi=(g-swir)/np.maximum(g+swir,.001)
 # Relative illumination correction with bounded gain, not absolute reflectance.
 reference=vis*np.clip(math.sin(el)/np.maximum(incidence,.30),.75,1.8)
 confidence=clear.astype(np.float32)*(.25+.75*smooth(.16,.53,incidence))
 confidence*=.35+.65*minimum_filter(clear.astype(np.float32),size=3)
 nondis=(1.-smooth(.18,.56,ndsi))
 mineral=np.maximum(nondis*.87,smooth(.40,.16,reference)*(.44+.56*smooth(18.,50.,slope)))
 mineral=np.maximum(mineral,(scl==5)*.86)
 mineral=np.clip(mineral,0,1)
 snow=np.clip(smooth(.19,.62,ndsi)*smooth(.16,.43,reference),0,1)
 # Spectral hints not certified land cover; discordant material cues mix.
 rock=mineral/(mineral+snow+.15)
 q=np.stack([red,g,blue],axis=2)
 return {"id":id,"clear":clear,"incidence":incidence,"confidence":confidence,"rock":np.nan_to_num(rock),"lum":np.nan_to_num(reference),"rgb":np.nan_to_num(q),"scl":scl,"ndsi":np.nan_to_num(ndsi),"alt":alt,"solar":[float(math.degrees(az)),float(math.degrees(el))]}
p=date('S2A_T45RVM_20240421T045031_L2A',True);f=date('S2A_T45RVM_20241008T045601_L2A',False)
# Primary remains actual; October fills only invalid pixels or provides
# supporting spectral evidence for deeply shaded primary pixels.
wp=p['confidence'];wf=f['confidence']*.76
support=np.maximum(wp,wf)
primary_weight=np.where(wp>0,wp,0);fallback_weight=np.where(wp>0,wf*.35,wf)
weights=primary_weight+fallback_weight
rock=(primary_weight*p['rock']+fallback_weight*f['rock'])/np.maximum(weights,.0001)
confidence=np.clip(support*(.72+.28*(1.-abs(p['rock']-f['rock']))),0,1)
# Actual registered broad RGB evidence: primary April only. Use bounded
# local contrast in valid snow/ice. Never use cloud, fallbacks or fabricated
# line coordinates to claim an observed crevasse.
valid=p['clear'];lum=p['lum'];local=np.maximum(gaussian_filter(lum*valid,3)/np.maximum(gaussian_filter(valid.astype(float),3),.02),.04)
relative=np.log(np.maximum(lum,.03)/local)
relative=np.clip(relative,-.65,.45)*valid*minimum_filter(valid.astype(float),size=5)
# Structure tensor on real 10m high-frequency optical contrast; line cue
# only where ice-compatible region and cross-band evidence are present.
blur=gaussian_filter(relative,0.65);dy,dx=np.gradient(blur);jxx=gaussian_filter(dx*dx,1.4);jzz=gaussian_filter(dy*dy,1.4);jxz=gaussian_filter(dx*dy,1.4)
coherence=np.sqrt((jxx-jzz)**2+4*jxz*jxz)/np.maximum(jxx+jzz,1e-8)
theta=.5*np.arctan2(2*jxz,jxx-jzz)
# Likely glacier field, optical morphology only. Dark coherent bands are
# cues, not measured fracture widths/depths nor mapped hazard positions.
ice_zone=smooth(5200,5600,alt)*(1.-smooth(6900,7700,alt))*(1.-smooth(18,43,slope))*(1.-rock)
band=np.clip(smooth(.025,.20,-relative)*smooth(.22,.72,coherence)*ice_zone*(.3+.7*wp),0,1)
# Broad source relief contrast preserved at correct position: observed
# optical texture can include shadow or snow variation, bounded in shader.
optical=relative*.60
role=np.stack([rock,confidence,ice_zone,np.clip(band,0,1)],axis=2)
detail=np.stack([optical+.5,np.cos(theta*2)*.5+.5,np.sin(theta*2)*.5+.5,coherence*ice_zone*valid],axis=2)
def out(name,arr):
 dst=o/name;Image.fromarray(np.uint8(np.clip(arr,0,1)*255+.5)).save(dst,optimize=True);return sha(dst)
files={'everest-sentinel-roles.png':out('everest-sentinel-roles.png',role),'everest-sentinel-detail.png':out('everest-sentinel-detail.png',detail)}
encoded={}
for name,arr in [('everest-sentinel-roles',role),('everest-sentinel-detail',detail)]:
 raw_rgba=np.uint8(np.clip(arr,0,1)*255+.5).tobytes()
 path=o/(name+'.bin');path.write_bytes(zlib.compress(raw_rgba,9))
 encoded[name]={'file':path.name,'encoded_sha256':sha(path),'rgba8_sha256':hashlib.sha256(raw_rgba).hexdigest(),'encoded_bytes':path.stat().st_size}

# Registered optical contrast visualization from genuine observations.
rgb=np.clip(np.power(np.maximum(p['rgb'],0),.55),0,1);extract=(valid&(wp>.15))[:,:,None];rgb=np.where(extract,rgb,.15)
ref=Image.fromarray(np.uint8(rgb*255));vis=np.zeros_like(rgb);vis[:]=[.74,.81,.87];vis=vis*(1-rock[:,:,None])+np.array([.34,.27,.20])*rock[:,:,None];vis=vis*(confidence[:,:,None])+.19*(1-confidence[:,:,None]);ice_vis=np.array([.26,.68,.85]);vis=vis*(1-band[:,:,None])+ice_vis*band[:,:,None]
board=Image.new('RGB',(N*2,N+64),'#12222f');board.paste(ref,(0,32));board.paste(Image.fromarray(np.uint8(np.clip(vis,0,1)*255)),(N,32))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',16)
d=ImageDraw.Draw(board);d.text((8,7),'Actual clear-valid 2024-04-21 Sentinel-2 surface reflectance',font=font,fill='white');d.text((N+8,7),'Conservative source-guided rock / snow / optical ice bands',font=font,fill='white');d.text((8,N+37),'Contains modified Copernicus Sentinel data 2024. Registered 10m cells; SWIR and SCL source 20m. No measured crevasse height.',font=font,fill='white');board.save(o/'everest-sentinel-art-source-review.jpg',quality=93)
m={'schema':1,'region_grid_origin_m':[-3840,-1920],'extent_m':[7680,7680],'registration':'existing true-scale tangent approximation, area cells 10m center, EPSG32645 source native band pixel centers, SWIR and SCL 20m evidence','width':768,'source_post_sha256':sha(dem_path),'source_archive_sha256':'74e0bcb21ce36befadfb69d4777832bee1511f48af00f0bbafec1a67a5a47e3b','source_native_crops':raw['crops'],'dates':[{'id':x['id'],'solar_az_el_deg':x['solar'],'clear_fraction':float(x['clear'].mean())} for x in [p,f]],'source_clear_union':float((p['clear']|f['clear']).mean()),'source_unknown_fraction':float((confidence<.1).mean()),'rock_hint_over_0_5_fraction':float((rock>.5).mean()),'rock_hint_mean':float(rock.mean()),'confidence_mean':float(confidence.mean()),'ice_band_hint_over_0_15_fraction':float((band>.15).mean()),'ice_band_hint_max':float(band.max()),'output_sha256':files,'encoded_rgba8':encoded,'limitations':'Optical cues are nonvalidated material evidence not measured land cover, glacier fractures, observed vertical heights or surveyed cracks. Primary cloud/low incidence suppressed. Artistic source registered near/far material only; original DEM and collision unchanged.','license':'Contains modified Copernicus Sentinel data 2024; https://ewds.climate.copernicus.eu/licences/ec-sentinel'}
(o/'everest-sentinel-art.json').write_text(json.dumps(m,indent=2)+'\n')
print(json.dumps({k:v for k,v in m.items() if k!='source_native_crops'},indent=2))
