#!/usr/bin/env python3
"""Bounded official data downloads; verify exact historical source bytes.
After running, use prepare_dolomite_geographic_horizon.py --source-dir DIR.
If a source revision changes a checksum, stop and audit; no stealth update.
"""
import argparse,hashlib,pathlib,urllib.request,urllib.parse
p=argparse.ArgumentParser();p.add_argument('source_dir',type=pathlib.Path);a=p.parse_args();r=a.source_dir/'raw';r.mkdir(parents=True,exist_ok=True)
entries=[]
for lon,sha,size in [(11,'eaf59e0a1c97c8be53ff38c7ebca4ed1cfd3ba491c4c6dea3302ffe2a5ccb5bb',42921831),(12,'46b61212f5850f75b5878ea1e14daaa53d3f734820adcb73f2f4f345c1130f33',43246901)]:
 n=f'Copernicus_DSM_COG_10_N46_00_E{lon:03d}_00_DEM';entries.append((n+'.tif',f'https://copernicus-dem-30m.s3.amazonaws.com/{n}/{n}.tif',sha,size))
for name,extent,step,sha in [('far',40000,80,'aa1c2ea72db573e1f7997b414a5299f1c5c6ebe9762cef6842518aef78e62490'),('near',6400,20,'4f6be6c670767f25b671480cf16f0dd89c2eb311e6ef606e511d619835cb005a')]:
 e,n=697539.5000008999,5154144.999878633;b=(e-extent-step/2,n-extent-step/2,e+extent+step/2,n+extent+step/2);size=2*extent//step+1
 params=[('service','WCS'),('version','2.0.1'),('request','GetCoverage'),('coverageId','TINItaly_1_1__tinitaly_dem'),('subset',f'E({b[0]},{b[2]})'),('subset',f'N({b[1]},{b[3]})'),('scaleSize',f'i({size}),j({size})'),('format','image/tiff')]
 url='https://tinitaly.pi.ingv.it/TINItaly_1_1/wcs?'+urllib.parse.urlencode(params);filename=f'tinitaly_{name}_{step}m_wcs.tif';entries.append((filename,url,sha,4194740));(r/pathlib.Path(filename).with_suffix('.url')).write_text(url)
for name,url,expected,size in entries:
 dst=r/name
 if dst.exists():assert hashlib.sha256(dst.read_bytes()).hexdigest()==expected;continue
 t=r/(name+'.partial');h=hashlib.sha256();count=0
 try:
  with urllib.request.urlopen(url,timeout=60) as response,t.open('wb') as f:
   assert response.status==200
   while True:
    data=response.read(1024*1024)
    if not data:break
    count+=len(data);assert count<=size,'source exceeded bounded size';h.update(data);f.write(data)
  assert count==size and h.hexdigest()==expected,(name,count,h.hexdigest());t.rename(dst)
 except BaseException:t.unlink(missing_ok=True);raise
 print(name,count,expected)
