#!/usr/bin/env python3
"""Offline-bake workflow; downloads only pinned CC0 source bytes, if not already present.

Run: python tools/prepare_photogrammetry_detail.py --work-dir /tmp/tc-scan-rebuild
Original project assets are not overwritten. Compare optimized output checksums and
manually review new derivatives before copying into the project.
"""
from pathlib import Path
import argparse, concurrent.futures, hashlib, json, subprocess, sys
HERE=Path(__file__).resolve().parent
PIN=HERE.parent/'assets/models/photogrammetry_detail/SOURCE-MANIFEST.json'
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--work-dir',type=Path,required=True)
p.add_argument('--blender',default='blender')
args=p.parse_args()
work=args.work_dir.resolve();work.mkdir(parents=True,exist_ok=True)
m=json.loads(PIN.read_text())
entries=m['assets']
jobs=[]
for a in entries:
    for info in a['files']:
        target=work/'raw'/a['asset_id']/info['file']
        if not target.is_relative_to(work):raise ValueError('Unsafe source path')
        target.parent.mkdir(parents=True,exist_ok=True)
        jobs.append((target,info))
def acquire(pair):
    target,d=pair
    if target.exists():
        data=target.read_bytes()
    else:
        data=subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','90',
            '-A','TireChaosAssetPipeline/1.0',d['url']])
    if len(data)!=d['size'] or hashlib.md5(data).hexdigest()!=d['md5']:
        raise ValueError(f'Source does not match pinned bytes: {target}')
    if not target.exists():target.write_bytes(data)
    print(f'PASS provider MD5 {d["md5"]} {target.name}',flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as ex:
    list(ex.map(acquire,jobs))
# Keep the original file pin and authors; only output geometry changes.
(work/'source_manifest.json').write_text(json.dumps(entries,indent=2)+'\n')
subprocess.run([args.blender,'-b','--threads','2','--python',str(HERE/'optimize_photogrammetry_scans.py'),'--',str(work)],check=True)
subprocess.run([sys.executable,str(HERE/'pack_photogrammetry_scans.py'),str(work)],check=True)
out=json.loads((work/'optimized/SOURCE-MANIFEST.json').read_text())
for old,new in zip(entries,out['assets']):
    print(new['asset_id'],new['derived']['sha256'],'same output' if old['derived']['sha256']==new['derived']['sha256'] else 'DERIVATIVE CHANGED — inspect before use')
