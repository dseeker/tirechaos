import json,struct,numpy as np,pathlib,hashlib,io
from PIL import Image
p=pathlib.Path('.').resolve();src=p/'source';o=p/'derived'; rows=json.loads((o/'geometry-manifest.json').read_text()); orig=json.loads((p/'polyhaven-source-hashes.json').read_text()); orig_hash={x['source_relative']:x for x in orig}
# Do not include connected source boulder group as individual wall stone. Keep 10 genuinely individual variants.
rows=[r for r in rows if r['source']!='namaqualand_boulder_02']; used=sorted(set(r['source'] for r in rows)); blob=bytearray(); views=[]; access=[]; images=[]; textures=[]; mats=[]; meshes=[];nodes=[]; deriv_tex=[]
def bv(b,target=None):
 while len(blob)%4:blob.append(0)
 offset=len(blob);blob.extend(b); v={'buffer':0,'byteOffset':offset,'byteLength':len(b)}
 if target:v['target']=target
 views.append(v);return len(views)-1
def acc(arr,typ,component,target):
 i=bv(arr.tobytes(),target); a={'bufferView':i,'componentType':component,'count':arr.shape[0],'type':typ}
 if typ=='VEC3' and target==34962:a.update(min=arr.min(0).astype(float).tolist(),max=arr.max(0).astype(float).tolist())
 access.append(a);return len(access)-1
def texture_from(asset,role):
 path=src/asset/'textures'/f'{asset}_{role}_2k.jpg'; data=path.read_bytes();assert hashlib.sha256(data).hexdigest()==orig_hash[str(path.relative_to(src))]['sha256']; original=Image.open(io.BytesIO(data)).convert('RGB');assert original.size==(2048,2048)
 # Keep 2K source texel count. Conservative format encoding only, no tint/grade/procedural maps. Original source SHA separately recorded.
 output=io.BytesIO();original.save(output,'JPEG',quality=93 if role=='diff' else 91,subsampling=0,optimize=True); new=output.getvalue(); decoded=Image.open(io.BytesIO(new)).convert('RGB'); a=np.asarray(original,dtype=np.float32);b=np.asarray(decoded,dtype=np.float32); rmse=float(np.sqrt(np.mean((a-b)**2)));maxerr=float(np.max(np.abs(a-b))); deriv_tex.append({'asset':asset,'role':role,'original_sha256':hashlib.sha256(data).hexdigest(),'derivative_sha256':hashlib.sha256(new).hexdigest(),'pixels':[2048,2048],'actual_rgb_rmse_0to255':rmse,'actual_max_abs_channel_error':maxerr,'original_bytes':len(data),'derivative_bytes':len(new),'note':'source 2K JPEG decoded and re-encoded only, no changed color grade or invented material'});i=bv(new);images.append({'bufferView':i,'mimeType':'image/jpeg','name':f'{asset}_{role}_2k'});textures.append({'source':len(images)-1,'sampler':0});return len(textures)-1
for asset in used:
 diff=texture_from(asset,'diff');normal=texture_from(asset,'nor_gl');packed_role='rough' if asset=='rock_moss_set_02' else 'arm';packed=texture_from(asset,packed_role)
 m={'name':asset,'doubleSided':True,'normalTexture':{'index':normal,'scale':1.},'pbrMetallicRoughness':{'baseColorTexture':{'index':diff},'metallicFactor':0.,'roughnessFactor':1.,'metallicRoughnessTexture':{'index':packed}}}
 if packed_role=='arm':m['occlusionTexture']={'index':packed,'strength':0.65}
 mats.append(m)
for r in rows:
 x=np.load(o/(r['name']+'.npz')); pos=x['positions']; n=x['normals']; uv=x['uv']; idx=x['indices'];assert len(pos)==len(n)==len(uv) and len(idx)%3==0
 # Blender glTF coordinate transform right-handed: x,y,z = x,z,-y. Keep native normal and orientation; Godot generates tangent space from original UV.
 p0=acc(pos,'VEC3',5126,34962);n0=acc(n,'VEC3',5126,34962);u0=acc(uv,'VEC2',5126,34962);i0=acc(idx,'SCALAR',5125,34963)
 meshes.append({'name':r['name'],'primitives':[{'attributes':{'POSITION':p0,'NORMAL':n0,'TEXCOORD_0':u0},'indices':i0,'material':used.index(r['source'])}]});nodes.append({'mesh':len(meshes)-1,'name':r['name']})
while len(blob)%4:blob.append(0)
g={'asset':{'version':'2.0','generator':'Tire Chaos native source course review / actual Poly Haven CC0 original source variants plus documented source-mesh decimation and texture encoding'},'scene':0,'scenes':[{'nodes':list(range(len(nodes)))}],'nodes':nodes,'meshes':meshes,'materials':mats,'textures':textures,'images':images,'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497}],'buffers':[{'byteLength':len(blob)}],'bufferViews':views,'accessors':access}
js=json.dumps(g,separators=(',',':')).encode();js+=b' ' *((-len(js))%4); b=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(blob))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(blob),b'BIN\0')+blob
path=o/'actual-atlantic-wall-palette-v1.glb';path.write_bytes(b)
manifest={'scope':'Dingle-style authored wall using 10 genuinely individually photographed Poly Haven CC0 stone source variants, NOT scanned local wall; source assets native dimensional normalization and matched source PBR, actual source terrain-aligned wall topology. Declined unrelated source group boulder_02 and all limited-license assets. Runtime source collision equals actual render mesh.', 'license':'CC0 https://polyhaven.com/license', 'source_assets':used,'original_raw_source_files':orig,'used_geometry':rows,'used_texture_derivatives':deriv_tex,'derivative_glb_sha256':hashlib.sha256(b).hexdigest(),'derivative_glb_size':len(b)}
(o/'actual-atlantic-wall-palette-v1.json').write_text(json.dumps(manifest,indent=2));print('PACK',path,len(b),manifest['derivative_glb_sha256']);print('source textures RMSE',[(r['asset'],r['role'],round(r['actual_rgb_rmse_0to255'],2),r['derivative_bytes']) for r in deriv_tex])
