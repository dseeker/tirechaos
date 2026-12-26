#!/usr/bin/env python3
"""Derive local exact polygon coordinates from official provincial CC0 WFS.
Only footprint geometry is surveyed; elevations from existing exact DTM,
facades/roof heights are explicitly authored. Requires NumPy and Python3.
"""
import hashlib,json,pathlib,zlib,numpy as np
ROOT=pathlib.Path(__file__).resolve().parents[1]/'assets/elevation';S=ROOT/'dolomite_survey_settlement';D=ROOT/'dolomite_survey';m=json.loads((D/'manifest.json').read_text());raw=zlib.decompress((D/'schlern_lossless.bin').read_bytes());w=m['width'];n=w*w;a=np.frombuffer(raw[:n*4],'<i4').reshape(w,w);v=(a.cumsum(0,dtype=np.int32).cumsum(1,dtype=np.int32)/100.).astype('<f4');e=np.frombuffer(raw[n*4:],dtype=[('i','<u4'),('f','<f4')]);v.ravel()[e['i']]=e['f'];del raw,a,e
assert hashlib.sha256(v.tobytes()).hexdigest()==m['original_float32_le_sha256']
E,N=697527.5000009,5154144.9998786;X,Z=-12.,0.;ox,oz=m['source_world_origin_xz'];
def h(p):
 x,z=p;u=(x-ox)/2.5;vv=(z-oz)/2.5;ix=int(u);iz=int(vv);f=u-ix;g=vv-iz;return float((v[iz,ix]*(1-f)+v[iz,ix+1]*f)*(1-g)+(v[iz+1,ix]*(1-f)+v[iz+1,ix+1]*f)*g)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
b=json.loads((S/'buildings.geojson').read_text());parts=json.loads((S/'parts.geojson').read_text());part_by_id={f['properties']['BUILDING_ID']:f for f in parts['features']};assert b['numberMatched']==b['numberReturned']==len(b['features'])==55 and parts['numberMatched']==len(parts['features'])==55
buildings=[]
for f in b['features']:
 ident=f['properties']['ID'];g=f['geometry'];assert g['type']=='Polygon' and len(g['coordinates'])==1
 assert part_by_id[ident]['geometry']==g
 p=np.array(g['coordinates'][0]);assert np.array_equal(p[0],p[-1]);q=np.stack([p[:,0]-E+X,N-p[:,1]+Z],axis=1);area=.5*abs(np.dot(q[:-1,0],q[1:,1])-np.dot(q[1:,0],q[:-1,1]));c=q[:-1].mean(0);heights=[h(x) for x in q[:-1]]
 # Longest original boundary segment defines an authored generic ridge axis.
 edge=np.diff(q,axis=0);u=edge[np.argmax(np.linalg.norm(edge,axis=1))];u=u/np.linalg.norm(u);u=u if u[0]>=0 else -u
 # Exact original footprint coordinates preserved to millimetre.
 buildings.append(dict(id=ident,source_feature=f['id'],source_part=part_by_id[ident]['id'],use=f['properties']['CURRENT_USE'],world_xz=np.around(q[:-1],6).tolist(),center_xz=np.around(c,6).tolist(),area_m2=round(float(area),4),ridge_axis=np.around(u,7).tolist(),vertex_absolute_elevation_m=[round(x,5) for x in heights],elevation_range_m=[round(min(heights),5),round(max(heights),5)],plateau_landmark=ident in (1015228,1014318,1014958)))
meta={'schema':1,'source':'Autonomous Province of Bolzano, INSPIRE Buildings and BuildingParts official WFS; CC0 1.0','license':'CC0 1.0','license_url':'https://creativecommons.org/publicdomain/zero/1.0/','building_metadata':'https://data.civis.bz.it/dataset/inspire-edifici-buildings','parts_metadata':'https://data.civis.bz.it/dataset/inspire-parti-di-un-edificio-building-parts','source_query_bbox_epsg25832':[694979.5000009,5151584.9998786,700099.5000009,5156704.9998786],'crs':'EPSG:25832','anchor_utm':[E,N],'anchor_world_xz':[X,Z],'sources':[{'file':k+'.geojson','sha256':sha(S/(k+'.geojson')),'url':(S/(k+'.url')).read_text(),'feature_count':55} for k in ['buildings','parts']],'source_footprint_count':55,'datum_m':900.0,'original_dtm_sha256':m['original_float32_le_sha256'],'height_note':'Original measured ground DTM interpolated, no building elevations supplied or inferred from aerial photographs. Art facade/roof heights authored; source polygon footprint exact.','landmark_reference':'https://www.alpenverein.at/huetten/1921.php ; UTM32 E697520,N5153637; https://www.schlernhaus.it/en reference facts, no website photograph texture reused.','buildings':sorted(buildings,key=lambda x:x['id'])}
(S/'schlern_buildings.json').write_text(json.dumps(meta,indent=2)+'\n');print('actual footprints',len(buildings),'matching building parts',len(part_by_id),'hut area',next(x['area_m2'] for x in buildings if x['id']==1015228))
