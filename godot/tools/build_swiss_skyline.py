#!/usr/bin/env python3
"""Build a compact actual swisstopo separated wall/roof TIN skyline tile.
Requires system GDAL Python, exact public source source metadata.
No synthetic roof/footprint or terrain; only coordinate conversion.
"""
import json,struct,hashlib,sys
from pathlib import Path
from osgeo import ogr
from collections import defaultdict
source=Path(sys.argv[1]);out=Path(sys.argv[2]);meta=Path(sys.argv[3])
dataset=ogr.Open(str(source));assert dataset is not None
records=defaultdict(dict)
anchor_e,anchor_n=2780960.,1190720.
def triangles(geom):
 for i in range(geom.GetGeometryCount()):
  t=geom.GetGeometryRef(i)
  assert t.GetGeometryName() in ["TRIANGLE","POLYGON"],t.GetGeometryName()
  r=t.GetGeometryRef(0);pts=r.GetPoints();assert len(pts)==4
  yield tuple((p[0]-anchor_e,p[2]-1000.,anchor_n-p[1]) for p in pts[:3])
for layer in ['Floor','Wall','Roof']:
 for f in dataset.GetLayerByName(layer):
  uuid=f.GetField('UUID');geom=f.GetGeometryRef()
  records[uuid][layer]=list(v for tri in triangles(geom) for v in tri)
  if layer=='Floor':records[uuid]['type']=f.GetField('OBJEKTART')
data=bytearray(b'SBLD'+struct.pack('<II',1,0));count=tris=0;types={}
for uuid,parts in sorted(records.items()):
 if not all(parts.get(k) for k in ['Floor','Wall','Roof']):continue
 floor=list(dict.fromkeys(parts['Floor']));wall=parts['Wall'];roof=parts['Roof']
 allp=floor+wall+roof
 if min(p[2] for p in allp)<=4960.0:continue # no inside-playfield geometry
 seed=int(hashlib.sha256(uuid.encode()).hexdigest()[:8],16)
 types[parts['type']]=types.get(parts['type'],0)+1
 data.extend(struct.pack('<IIII',seed,len(floor),len(wall),len(roof)))
 for v in allp:data.extend(struct.pack('<fff',*v))
 count+=1;tris+=(len(wall)+len(roof))//3
struct.pack_into('<I',data,8,count)
out.write_bytes(data)
provenance=json.loads(meta.read_text());provenance.update({'license':'swisstopo free official geodata OGD; source attribution mandatory','credit':'Federal Office of Topography swisstopo, swissBUILDINGS3D 3.0 Beta, 2022 tile1197-33','actual_triangle_count':tris,'source_building_count':count,'source_object_types':types,'local_anchor_lv95':[anchor_e,anchor_n],'vertical_datum_m':1000,'derivative_sha256':hashlib.sha256(data).hexdigest(),'derivative_bytes':len(data),'geometry':'exact separated WALL+ROOF source triangles, original FLOOR samples, source surveyed roof forms, no added buildings or geometry; only exterior south of physical map'})
out.with_suffix('.json').write_text(json.dumps(provenance,indent=2)+'\n')
print('actual exterior buildings',count,'triangles',tris,'bytes',len(data),'type',types)
