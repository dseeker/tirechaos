"""Pack reduced geometry and untouched provider JPEG PBR maps into valid GLB2."""
import hashlib, json, pathlib, struct, sys
base=pathlib.Path(sys.argv[1]).resolve()
out=base/'optimized';out.mkdir(exist_ok=True)
manifest=json.loads((base/'source_manifest.json').read_text())
metrics=json.loads((base/'geometry/optimize_manifest.json').read_text())
for item in manifest:
    asset=item['asset_id']
    g=json.loads((base/'geometry'/f'{asset}.gltf').read_text())
    source=json.loads((base/'raw'/asset/f'{asset}_1k.gltf').read_text())
    b=bytearray((base/'geometry'/g['buffers'][0]['uri']).read_bytes())
    # All original mesh primitives use one single authentic provider PBR material.
    for m in g['meshes']:
        for p in m['primitives']: p['material']=0
    g['materials']=source['materials']
    g['textures']=source['textures']
    if 'samplers' in source:g['samplers']=source['samplers']
    else:g.pop('samplers',None)
    g['images']=[]
    for im in source['images']:
        src_path=base/'raw'/asset/im['uri']
        raw=src_path.read_bytes()
        assert raw[:2]==b'\xff\xd8',f'Unexpected image {src_path}'
        while len(b)%4:b.append(0)
        idx=len(g['bufferViews'])
        g['bufferViews'].append({'buffer':0,'byteOffset':len(b),'byteLength':len(raw)})
        b.extend(raw)
        g['images'].append({'name':src_path.stem,'mimeType':'image/jpeg','bufferView':idx})
    mat=g['materials'][0]
    mr=mat['pbrMetallicRoughness'].get('metallicRoughnessTexture')
    if mr and '_arm_' in g['images'][g['textures'][mr['index']]['source']]['name']:
        # Provider documents R=AO, G=roughness, B=metal. Restore its
        # authored AO through standard glTF sampling without baking it into albedo.
        mat['occlusionTexture']={'index':mr['index']}
    g['buffers']=[{'byteLength':len(b)}]
    g['asset']['generator']='Tire Chaos / measured source mesh simplification / exact Poly Haven PBR bytes'
    js=json.dumps(g,separators=(',',':'),ensure_ascii=True).encode()
    js+=b' '*((-len(js))%4); b+=bytes((-len(b))%4)
    content=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(b))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(b),b'BIN\0')+b
    target=out/f'{asset}.glb';target.write_bytes(content)
    item['derived']={'filename':target.name,'size_bytes':len(content),'sha256':hashlib.sha256(content).hexdigest(),'variants':metrics[asset],'exact_source_jpeg_pbr':True,'source_ao_restored':mat.get('occlusionTexture') is not None}
    print('PACKED',target.name,len(content), item['derived']['sha256'])
(out/'SOURCE-MANIFEST.json').write_text(json.dumps({'license':'CC0-1.0','license_url':'https://polyhaven.com/license','method':'Poly Haven 1K source downloads verified against provider size & MD5; Blender 4.3.2 actual world-space meshes normalized to bottom center, native UVs preserved, explicit near/far decimation and exact bbox re-fit; original JPEG bytes used without re-encoding; optional source ARM red AO restored in glTF standard texture binding','assets':manifest},indent=2)+'\n')
