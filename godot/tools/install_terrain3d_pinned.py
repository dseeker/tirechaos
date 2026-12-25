#!/usr/bin/env python3
"""Install pinned upstream Terrain3D into optional desktop development checkout.
No automatic dependency download or activation in the game/browser. Existing
unmanaged addon is never overwritten. Pass verified local archive optionally.
"""
from pathlib import Path
import hashlib,json,sys,urllib.request,zipfile,tempfile,shutil
ROOT=Path(__file__).resolve().parents[1];pin=json.loads((ROOT/'vendor/terrain3d/PIN.json').read_text());target=ROOT/'addons/terrain_3d';stamp=target/'TIRE_CHAOS_PIN.txt'
if target.exists():
 if stamp.exists() and stamp.read_text().strip()==pin['archive_sha256']:print('Pinned official Terrain3D already installed');sys.exit(0)
 raise SystemExit('Existing unmanaged addon; use an isolated development checkout instead of overwriting.')
with tempfile.TemporaryDirectory() as tmp:
 archive=Path(sys.argv[1]) if len(sys.argv)>1 else Path(tmp)/'terrain3d.zip'
 if len(sys.argv)==1:urllib.request.urlretrieve(pin['archive_url'],archive)
 assert archive.stat().st_size==pin['archive_bytes'] and hashlib.sha256(archive.read_bytes()).hexdigest()==pin['archive_sha256'],'Unverified archive'
 with zipfile.ZipFile(archive) as z:
  for info in z.infolist():
   p=Path(info.filename)
   if not info.filename.startswith('addons/terrain_3d/') or info.is_dir():continue
   if '..' in p.parts or p.is_absolute():raise ValueError('Unsafe archive path')
   out=ROOT/p;out.parent.mkdir(parents=True,exist_ok=True);out.write_bytes(z.read(info.filename))
 stamp.write_text(pin['archive_sha256']+'\n');print('Installed verified official Terrain3D runtime addon. Development checkout only; Web uses deterministic mesh fallback.')
