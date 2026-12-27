#!/usr/bin/env python3
"""Materialize the verified optional native Irish source pack offline.

The committed pack contains exact licensed derivative bytes, not a network
fetch or ephemeral Actions artifact. Never overwrite conflicting local art.
Raw companions survive Godot imported-resource remapping in desktop PCKs.
"""
from __future__ import annotations
import argparse, hashlib, io, json, tarfile
from pathlib import Path

PACK_SHA256 = '45eb92b5c9700fa0b0553706516db191ec7fdf7dccb7548f568eacaaac2f8e83'
RUNTIME = Path('assets/elevation/irish_dingle_native')
PREFIX = RUNTIME.as_posix() + '/'

def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()

def piece(pack: Path, name: str) -> bytes:
    if Path(name).name != name or name in ('.','..'):
        raise ValueError(f'Unsafe source pack component: {name}')
    return (pack / name).read_bytes()

def verify(data: bytes, expected: str, label: str, size: int | None = None):
    if (size is not None and len(data) != size) or sha(data) != expected:
        raise ValueError(f'Source pack checksum/size mismatch: {label}')
    return data

def assemble(pack: Path):
    manifest_bytes = verify(piece(pack,'PACK.json'), PACK_SHA256, 'PACK.json')
    m = json.loads(manifest_bytes)
    base = m['source_archive']
    blob = verify(b''.join(piece(pack,n) for n in base['parts']), base['sha256'], 'base archive', base['bytes'])
    files = {}
    with tarfile.open(fileobj=io.BytesIO(blob), mode='r:gz') as archive:
        for member in archive:
            if member.isdir() and member.name.rstrip('/') == PREFIX.rstrip('/'):
                continue
            if not member.isfile() or not member.name.startswith(PREFIX):
                raise ValueError(f'Unexpected source archive member: {member.name}')
            name = member.name[len(PREFIX):]
            if Path(name).name != name or name not in base['files'] or name in files:
                raise ValueError(f'Unexpected or duplicate source archive file: {name}')
            files[name] = verify(archive.extractfile(member).read(), base['files'][name], name)
    if set(files) != set(base['files']):
        raise ValueError('Missing original source archive members')
    for spec in m['packed_assets']:
        name = spec['file']
        if Path(name).name != name or name in files:
            raise ValueError(f'Invalid packed asset: {name}')
        files[name] = verify(b''.join(piece(pack,n) for n in spec['parts']), spec['sha256'], name, spec['bytes'])
    for name in m['metadata_files']:
        if name in files:
            raise ValueError(f'Duplicate source metadata: {name}')
        files[name] = verify(piece(pack,name),m['runtime_sha256'][name],name)
    if set(files) != set(m['runtime_sha256']):
        raise ValueError('Runtime source file inventory mismatch')
    for name,expected in m['runtime_sha256'].items():
        verify(files[name],expected,name)
    for name in m['raw_companions']:
        if name not in files or Path(name).suffix.lower() not in ('.png','.hdr','.glb'):
            raise ValueError(f'Unexpected raw companion: {name}')
        files[name+'.source-bytes'] = files[name]
    files['source-pack-manifest.json'] = manifest_bytes
    files['NOTICE.md'] = piece(pack,'NOTICE.md')
    return files,m

def stage(project: Path, check_only: bool = False):
    project = project.resolve(); pack = project / 'source-packs/irish_dingle_v1'
    files,m = assemble(pack)
    destination = project / RUNTIME
    for name,data in files.items():
        target = destination / name
        if target.is_symlink():
            raise ValueError(f'Refusing source asset symlink: {target}')
        if target.exists() and (not target.is_file() or sha(target.read_bytes()) != sha(data)):
            raise ValueError(f'Refusing to overwrite modified source asset: {target}; move it out before restaging')
        if check_only and not target.exists():
            raise ValueError(f'Missing staged source asset: {target}')
    if not check_only:
        destination.mkdir(parents=True,exist_ok=True)
        for name,data in files.items():
            target = destination / name
            if not target.exists():
                temp = destination / (name+'.tmp')
                temp.write_bytes(data);temp.replace(target)
    print(json.dumps({'status':'verified optional Irish native source pack','manifest_sha256':PACK_SHA256,'runtime_source_files':len(m['runtime_sha256']),'raw_companions':len(m['raw_companions']),'actual_staged_files':len(files),'total_exact_bytes':sum(len(v) for v in files.values()),'external_fetch':False,'native_forward_plus_only':True},indent=2))

if __name__ == '__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--project',type=Path,default=Path(__file__).resolve().parents[1])
    ap.add_argument('--check',action='store_true',help='Verify exact existing materialized files without writing')
    args=ap.parse_args();stage(args.project,args.check)
