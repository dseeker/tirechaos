#!/usr/bin/env python3
"""Package-only opt-in Irish native preview. Does not modify exported binaries."""
import argparse,hashlib,json,re,zipfile
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('export_dir',type=Path);p.add_argument('profile',type=Path);p.add_argument('source');p.add_argument('tree');a=p.parse_args()
assert re.fullmatch('[0-9a-f]{40}',a.source) and re.fullmatch('[0-9a-f]{40}',a.tree)
d=a.export_dir; declared=json.loads(a.profile.read_text());assert declared["source"]==a.source and declared["tree"]==a.tree and declared["registry_count"]==129 and not declared["public_release"]; flags=declared["flags"];assert isinstance(flags,list) and len(flags)==32 and len(set(flags))==len(flags)
assert all(isinstance(x,str) and re.fullmatch(r'--[a-z0-9-]+',x) for x in flags)
assert not any(x in flags for x in ('--headless','--low-quality','--capture-mode','--dev','--developer-sandbox','--trace'))
assert (d/'TireChaos.exe').stat().st_size>100_000 and (d/'TireChaos.pck').stat().st_size>10_000_000
assert any(d.rglob('libvoxel.windows.template_release.x86_64.dll'))
assert any(d.rglob('libterrain.windows.release.x86_64.dll'))
def sha(x):
    with x.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
original={str(x.relative_to(d)).replace('\\','/'):sha(x) for x in sorted(d.rglob('*')) if x.is_file()}
assert not any(k in original for k in ('override.cfg','Launch Dingle C Preview.cmd','Launch Stock Comparison.cmd'))
profile_name='TireChaos-Dingle-C-'+a.source[:12]
(d/'override.cfg').write_text('[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="'+profile_name+'"\n',encoding='utf-8')
def launcher(name,opts):
    content='@echo off\r\nsetlocal\r\nstart "" /D "%~dp0" "%~dp0TireChaos.exe" -- '+ ' '.join(opts)+'\r\n'
    (d/name).write_bytes(content.encode('ascii'))
launcher('Launch Dingle C Preview.cmd',flags)
comparison=['--v04-world-preview']+[x if x.startswith('--no-') else '--no-'+x[2:] for x in flags if x!='--v04-world-preview']
comparison=list(dict.fromkeys(comparison))
launcher('Launch Stock Comparison.cmd',comparison)
(d/'preview-profile.json').write_text(json.dumps({'source':a.source,'tree':a.tree,'user_data_dir':profile_name,'flags':flags,'comparison_flags':comparison,'quality':'existing ordinary native Forward+ with full native render settings','gpu_validation':'not performed by package creation','public_release':False},indent=2)+'\n')
(d/'READ ME FIRST.txt').write_text('TIRE CHAOS / PRIVATE DINGLE C PREVIEW\n\nDouble-click Launch Dingle C Preview.cmd for the opt-in surveyed Dingle C terrain, crest launch, actual source meadow material/vegetation and fixed-space cinematic camera. Launch Stock Comparison.cmd runs the same build with these optional features explicitly off. The stock script explicitly disables the opt-in features. Running TireChaos.exe directly uses ordinary default or saved preview settings; the override only isolates the package save folder. You can unzip this folder anywhere; do not copy it over your installed public game. Both use a separate preview save folder; your installed public game is not touched.\n\nF7 saves a local GPU screenshot and performance report in the preview profile gpu-captures subfolder under %APPDATA%. P pauses a running descent; F8 opens the mode selection menu; C changes camera. No automatic uploads. The known visual quality gaps remain: dense natural sward, field boundaries, scenery and long-route gameplay are still being improved. Authored ponds are disabled in this particular profile; mapped wet grassland is not a water surface. This is a private development comparison, not a public release or claimed GPU qualification.\n',encoding='utf-8')
assert all(sha(d/k)==v for k,v in original.items())
(d/'EXPORT-ORIGINALS.sha256').write_text(''.join(v+'  '+k+'\n' for k,v in sorted(original.items())))
(d/'PACKAGE-SHA256SUMS.txt').write_text(''.join(sha(x)+'  '+str(x.relative_to(d)).replace('\\','/')+'\n' for x in sorted(d.rglob('*')) if x.is_file() and x.name!='PACKAGE-SHA256SUMS.txt'))
print(json.dumps({'source':a.source,'profile_name':profile_name,'original_exports':original,'flags':flags,'launcher_normal_ux':True,'public_release':False},indent=2))

