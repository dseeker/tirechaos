#!/usr/bin/env python3
"""Prepare separately licensed ODbL mapped footpath geometry. GDAL OSR.
Run /usr/bin/python3 on Debian; source attribution preserved. Only source
polyline locations, not physical trail width/ground elevations, are mapped.
"""
import hashlib,json,math,pathlib
from osgeo import osr
S=pathlib.Path(__file__).resolve().parents[1]/'assets/elevation/dolomite_survey_trails_osm';raw=(S/'osm-trails.json').read_bytes();j=json.loads(raw);s=osr.SpatialReference();s.ImportFromEPSG(4326);s.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER);t=osr.SpatialReference();t.ImportFromEPSG(25832);t.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER);tr=osr.CoordinateTransformation(s,t);E,N=697527.5000009,5154144.9998786;X,Z=-12.,0.;L=2560.
def world(p):
 e,n,_=tr.TransformPoint(p['lon'],p['lat']);return (e-E+X,N-n+Z)
def clip(a,b):
 dx=b[0]-a[0];dy=b[1]-a[1];lo=0.;hi=1.
 for p,q in [(-dx,a[0]+L),(dx,L-a[0]),(-dy,a[1]+L),(dy,L-a[1])]:
  if abs(p)<1e-12:
   if q<0:return None
  elif p<0:lo=max(lo,q/p)
  else:hi=min(hi,q/p)
 if lo>hi:return None
 return ((a[0]+dx*lo,a[1]+dy*lo),(a[0]+dx*hi,a[1]+dy*hi))
rows=[];length=0.;segments=0;types={}
for way in j['elements']:
 if way.get('type')!='way' or not way.get('geometry'):continue
 tags=way.get('tags',{});kind=tags.get('highway','path');p=[world(q) for q in way['geometry']];pieces=[];part=[]
 for a,b in zip(p,p[1:]):
  c=clip(a,b)
  if c is None:
   if len(part)>1:pieces.append(part)
   part=[];continue
  aa,bb=c
  if math.dist(aa,bb)<.05:continue
  if not part or math.dist(part[-1],aa)>.003:
   if len(part)>1:pieces.append(part)
   part=[aa]
  part.append(bb)
 if len(part)>1:pieces.append(part)
 if not pieces:continue
 try:width=float(tags.get('width',''));mapped_width=0.35<=width<=3.5
 except (ValueError,TypeError):mapped_width=False;width=0.
 if not mapped_width:width={'path':1.05,'footway':1.15,'steps':1.05,'track':2.2,'pedestrian':1.6}.get(kind,1.05)
 for i,part in enumerate(pieces):
  d=sum(math.dist(a,b) for a,b in zip(part,part[1:]));length+=d;segments+=len(part)-1;types[kind]=types.get(kind,0)+1
  rows.append(dict(osm_way=way['id'],piece=i,highway=kind,width_m=width,width_is_mapped=mapped_width,world_xz=[[round(x,4),round(y,4)] for x,y in part],length_m=round(d,3)))
meta={'schema':1,'license':'ODbL 1.0','license_url':'https://opendatacommons.org/licenses/odbl/1-0/','attribution':'© OpenStreetMap contributors — https://www.openstreetmap.org/copyright','source_url':(S/'osm-trails.url').read_text(),'source_raw_sha256':hashlib.sha256(raw).hexdigest(),'raw_osm_way_count':len(j['elements']),'source_timestamp':j.get('osm3s',{}).get('timestamp_osm_base'),'crs':'EPSG:25832 / ETRS89 UTM32N','world_anchor_utm':[E,N],'world_anchor_xz':[X,Z],'world_bounds':[[-L,-L],[L,L]],'note':'Source actual OSM centerlines transformed via GDAL and linearly clipped to playable bounds; width authored unless valid source width tag, no terrain height/physical friction changes. ODbL data kept separate from CC0 building database.','piece_count':len(rows),'segment_count':segments,'mapped_length_m':round(length,3),'highway_piece_counts':types,'trails':sorted(rows,key=lambda a:(a['osm_way'],a['piece']))}
(S/'schlern_trails.json').write_text(json.dumps(meta,indent=2)+'\n');print('actual OSM ways',meta['raw_osm_way_count'],'clipped pieces',len(rows),'segments',segments,'km',length/1000.,'types',types)
