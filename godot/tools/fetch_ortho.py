#!/usr/bin/env python3
import urllib.request,urllib.parse,hashlib,concurrent.futures,json,io
from pathlib import Path
from PIL import Image
import numpy as np
r=Path(__file__).parent
base='https://irdat-ortofoto.regione.fvg.it/geoserver/ortofoto/ows'
items=[]
for j in range(2):
 for i in range(2):
  west=305000+i*1300;north=5141500-j*1300
  items.append((f'whole-{i}-{j}',(west,north-1300,west+1300,north),1300,1300))
items.append(('campanile-detail-20cm',(306160,5140834,306560,5141234),2000,2000))

def fetch(a):
 name,bbox,w,h=a;p={'service':'WMS','version':'1.1.1','request':'GetMap','layers':'trueorto_FVG_1720','styles':'raster','srs':'EPSG:3045','bbox':','.join(map(str,bbox)),'width':w,'height':h,'format':'image/png','transparent':'TRUE'};url=base+'?'+urllib.parse.urlencode(p)
 with urllib.request.urlopen(url,timeout=60) as f:raw=f.read(32*1024*1024);status=f.status;typ=f.headers.get('Content-Type')
 im=Image.open(io.BytesIO(raw)).convert('RGBA');assert im.size==(w,h)
 out=r/(name+'.png');out.write_bytes(raw);a=np.asarray(im);record={'name':name,'source_url':url,'request_bbox_epsg3045':bbox,'size_px':[w,h],'request_output_m_per_px':(bbox[2]-bbox[0])/w,'http':status,'content_type':typ,'sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw),'valid_alpha_fraction':float((a[:,:,3]>0).mean()),'source_note':'Rendered WMS at requested pixel spacing, not claimed native optical GSD.'}
 print(record,flush=True);return record
m=[]
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as p:
 for f in concurrent.futures.as_completed([p.submit(fetch,x) for x in items]):m.append(f.result());(r/'ortho-source-manifest.json').write_text(json.dumps(m,indent=2))
assert len(m)==5 and all(x['valid_alpha_fraction']==1 for x in m)
full=Image.new('RGB',(2600,2600))
for i in range(2):
 for j in range(2):full.paste(Image.open(r/f'whole-{i}-{j}.png').convert('RGB'),(i*1300,j*1300))
full.save(r/'montanaia-whole-1m.jpg',quality=95,subsampling=0)
print('PASS 5 actual source ortho crops, full 2.6x2.6km coverage',flush=True)
