#!/usr/bin/env python3
"""Build-time only original CC0 Poly Haven source acquisition; no runtime network."""
import argparse, concurrent.futures, hashlib, json, pathlib, subprocess
p=argparse.ArgumentParser();p.add_argument('--project',type=pathlib.Path,required=True);a=p.parse_args()
root=a.project/'assets/highland_source_scans';manifest=root/'SOURCES.json'
assert hashlib.sha256(manifest.read_bytes()).hexdigest()=='827253b500357e48a70ef8c87aaf27b3063c2b5dad2ab4a45586f83cf4e79516'
data=json.loads(manifest.read_bytes());assert data['license']=='CC0-1.0'
def stage(row):
 if row['role']=='macro_scree':return # rejected red layered source, archive only
 path=root/row['file'];assert path.parent==root and row['source_url'].startswith('https://dl.polyhaven.org/file/ph-assets/')
 def valid():return path.exists() and path.stat().st_size==row['bytes'] and hashlib.sha256(path.read_bytes()).hexdigest()==row['sha256']
 if not valid():subprocess.run(['curl','-fsSL','--retry','3','--max-time','180','-A','TireChaos Source Art Review (CC0 asset acquisition)',row['source_url'],'-o',str(path)],check=True)
 assert valid() and hashlib.md5(path.read_bytes()).hexdigest()==row['source_md5'],row['file'];print('actual source verified',row['file'],row['sha256'],flush=True)
with concurrent.futures.ThreadPoolExecutor(5) as pool:list(pool.map(stage,data['files']))
