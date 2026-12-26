import hashlib,json
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'assets/industrial'
manifest=json.loads((root/'SOURCES.json').read_text())
count=0
for asset in manifest:
    assert asset['license']=='CC0' and asset['source'].startswith('https://polyhaven.com/a/')
    for name,map in asset['maps'].items():
        data=(root/name).read_bytes()
        assert len(data)==map['bytes'] and hashlib.md5(data).hexdigest()==map['md5'],name
        assert map['url'].startswith('https://dl.polyhaven.org/file/ph-assets/')
        settings=(root/(name+'.import')).read_text()
        assert 'mipmaps/generate=true' in settings
        if name.endswith('_normal.jpg'): assert 'compress/normal_map=1' in settings
        count+=1
print(f'Verified {count} original CC0 provider maps, exact MD5/bytes and mipmap import settings')
