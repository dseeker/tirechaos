#!/usr/bin/env python3
"""Check real Windows PE32+ x86_64 executable and exported DLL headers."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

def pe(path):
    with path.open('rb') as f:
        hdr=f.read(64);assert hdr[:2]==b'MZ',path
        offset=struct.unpack_from('<I',hdr,60)[0];assert 0<offset<path.stat().st_size
        f.seek(offset);h=f.read(26);assert h[:4]==b'PE\x00\x00',path
        machine=struct.unpack_from('<H',h,4)[0];magic=struct.unpack_from('<H',h,24)[0]
        assert machine==0x8664 and magic==0x20b,(path,machine,magic)
        characteristics=struct.unpack_from('<H',h,22)[0]
        assert characteristics&2,path
    with path.open('rb') as f:sha=hashlib.file_digest(f,'sha256').hexdigest()
    return {'path':path.name,'machine':'0x8664','format':'PE32+','bytes':path.stat().st_size,'sha256':sha,'dll':bool(characteristics&0x2000)}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('package',type=Path);args=p.parse_args()
    root=args.package;exe=pe(root/'TireChaos.exe');assert not exe['dll']
    plugin=[]
    for name in ('libvoxel.windows.template_release.x86_64.dll','libterrain.windows.release.x86_64.dll'):
        matches=list(root.rglob(name));assert len(matches)==1,name
        datum=pe(matches[0]);assert datum['dll'];plugin.append(datum)
    print(json.dumps({'architecture':'x86_64','executable':exe,'native_plugins':plugin,'runtime_test':'not performed'},indent=2))
if __name__=='__main__':main()
