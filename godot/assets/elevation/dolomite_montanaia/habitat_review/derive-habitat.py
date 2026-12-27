# Derived coarse environmental role map; no tree positions, heights or individual geometry.
import json,pathlib,collections,hashlib
from osgeo import ogr,osr,gdal
import numpy as np
p=pathlib.Path(__file__).parent
raw=p/'habitat-original.geojson';j=json.loads(raw.read_text())
xmin,ymin,xmax,ymax=305000,5138900,307600,5141500
res=2;nx=ny=1300
bounds=ogr.CreateGeometryFromWkt(f'POLYGON (({xmin} {ymin},{xmax} {ymin},{xmax} {ymax},{xmin} {ymax},{xmin} {ymin}))')
srs=osr.SpatialReference();srs.ImportFromEPSG(6708);srs.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
mem=ogr.GetDriverByName('Memory').CreateDataSource('mem');layer=mem.CreateLayer('habitat',srs,ogr.wkbUnknown)
layer.CreateField(ogr.FieldDefn('class_id',ogr.OFTInteger))
codes=sorted({f['properties']['CODH_FVG'] for f in j['features'] if f['properties']['CODH_FVG']!='0'})
rows={k:{'id':i+1,'role':{'RU':'limestone_cliff','RG':'scree','GC':'dwarf_pine_scrub','BC':'conifer_forest','BL':'beech_mixed_forest','PS':'alpine_grass','PM':'meadow','AA':'stream_gravel'}[k[:2]],'area_m2':0,'polygons':0} for i,k in enumerate(codes)}
rows['0']={'id':0,'role':'unassigned','area_m2':0,'polygons':0}
union=None
for f in j['features']:
 g=ogr.CreateGeometryFromJson(json.dumps(f['geometry']));assert g.IsValid()
 c=g.Intersection(bounds);key=f['properties']['CODH_FVG'];r=rows[key];r['area_m2']+=c.GetArea();r['polygons']+=1;r['label']=f['properties']['DENH_FVG'];union=c.Clone() if union is None else union.Union(c)
 x=ogr.Feature(layer.GetLayerDefn());x.SetGeometry(c);x.SetField('class_id',r['id']);layer.CreateFeature(x)
out=p/'habitat-classes-2m.tif'
ds=gdal.GetDriverByName('GTiff').Create(str(out),nx,ny,1,gdal.GDT_Byte,options=['COMPRESS=DEFLATE']);ds.SetGeoTransform((xmin,res,0,ymax,0,-res));ds.SetProjection(srs.ExportToWkt());band=ds.GetRasterBand(1);band.SetNoDataValue(0);band.Fill(0);gdal.RasterizeLayer(ds,[1],layer,options=['ATTRIBUTE=class_id'])
counts=collections.Counter(band.ReadAsArray().ravel());ds=None
for r in rows.values():r['cells']=int(counts[r['id']])
assert abs(union.GetArea()-sum(x['area_m2'] for x in rows.values()))<1e-3
m={'license':{'regional_reuse_policy':'IODL 2.0 default, layer-specific overrides not observed in WFS capabilities; preserve credit Regione Autonoma Friuli Venezia Giulia','policy_url':'https://www.regione.fvg.it/rafvg/cms/RAFVG/ambiente-territorio/conoscere-ambiente-territorio/FOGLIA4/'},'source':{'query':(p/'query.txt').read_text().strip(),'sha256':hashlib.sha256(raw.read_bytes()).hexdigest(),'original_features':len(j['features']),'site':'IT3310001 Dolomiti Friulane','survey_date_field':'Aug-2012','mapping_scale':'1:10000'},'raster':{'bounds':[xmin,ymin,xmax,ymax],'epsg':6708,'cell_spacing_m':2,'rows':ny,'columns':nx,'nodata':0,'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'note':'2m is derived sampling interval, not 2m native source accuracy; polygons are interpreted environmental zones only.'},'source_area_m2':union.GetArea(),'bounds_area_m2':bounds.GetArea(),'classes':rows}
(p/'HABITAT-MANIFEST.json').write_text(json.dumps(m,indent=2,sort_keys=True)+'\n')
print(json.dumps(m,indent=2)[:1500])
