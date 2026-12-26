"""Download exact CC0 original 4K PBR surfaces from official Poly Haven.
No color/noise synthesis, cropping, blending or invented heightmap.
Source dimensions are confirmed on the official asset pages (2m wide each).
"""
import argparse, hashlib, json, pathlib, urllib.request
from PIL import Image
import numpy as np

AP = argparse.ArgumentParser()
AP.add_argument('--out',type=pathlib.Path,required=True)
AP.add_argument('--source-chroma',type=pathlib.Path,required=True)
AP.add_argument('--pin',type=pathlib.Path,required=True)
args=AP.parse_args();out=args.out;out.mkdir(parents=True,exist_ok=True)
ua={'User-Agent':'Tire Chaos open source Godot CC0 material source verification / https://github.com/dseeker/tirechaos'}
def get(url):
    with urllib.request.urlopen(urllib.request.Request(url,headers=ua),timeout=120) as r:return r.read()
pin=json.loads(args.pin.read_text())
manifest={'license':'CC0 1.0','license_url':'https://polyhaven.com/license','resolution':'4k','width_m':2.0,'assets':{}}
for asset in ('gravel_road','forrest_ground_03','leafy_grass'):
    info=json.loads(get('https://api.polyhaven.com/info/'+asset)); meta=json.loads(get('https://api.polyhaven.com/files/'+asset)); rows={}
    assert info['dimensions']==pin['assets'][asset]['api_info']['dimensions']==[2000,2000],(asset,info['dimensions'])
    print(asset,'official API map keys:', sorted(meta),flush=True)
    for key,fmt,choices in [('diff','jpg',('Diffuse','diff')),('nor_gl','jpg',('nor_gl',)),('arm','jpg',('arm','ARM')),('disp','png',('Displacement','disp'))]:
        api_key=next((k for k in choices if k in meta),None)
        assert api_key is not None, (asset,key,sorted(meta))
        print(asset,key,'official API field',api_key,'formats',sorted(meta[api_key]['4k']),flush=True)
        data=meta[api_key]['4k'][fmt]; url=data['url']; raw=get(url); assert hashlib.md5(raw).hexdigest()==data['md5'] and len(raw)==data['size'],(asset,key)
        path=out/asset/(key+'.'+fmt); path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
        expected=pin['assets'][asset]['maps'][key]
        assert len(raw)==expected['bytes'] and hashlib.sha256(raw).hexdigest()==expected['sha256'] and data['md5']==expected['md5'],(asset,key,'pinned original bytes mismatch')
        rows[key]={'provider_api_field':api_key,'file':str(path.relative_to(out)),'url':url,'bytes':len(raw),'md5':data['md5'],'sha256':hashlib.sha256(raw).hexdigest()}
        print(asset,key,len(raw),rows[key]['sha256'],flush=True)
    manifest['assets'][asset]={'asset_url':'https://polyhaven.com/a/'+asset,'api_info':info,'maps':rows}
# Derive actual green-role chromaticity from the original source imagery,
# preserving the genuine PBR source texel luminance and spatial variation.
# Full 4K provider color is measured directly, not assumed from old 2K map.
ref=json.loads(args.source_chroma.read_text());assert ref['source_samples']==59498
assert ref['tiff_sha256']=='ba3aa0a209c2a137123bcf55a548c0359cdd771acdff16a40b889566e75a3a03'
source=np.asarray(Image.open(out/'leafy_grass/diff.jpg').convert('RGB')).astype(np.float64)/255
lin=np.where(source<=.04045,source/12.92,((source+.055)/1.055)**2.4)
median=np.median(lin,axis=(0,1));target=np.asarray(ref['median_linear_srgb']);gain=target/median;gain/=gain[1]
assert np.allclose(gain,pin['grass_chromaticity']['channel_gain_normalized_green'],atol=1e-10,rtol=0)
assert np.all(np.isfinite(gain)) and np.all(gain>.2) and np.all(gain<2.)
manifest['grass_chromaticity']={'source_reference':ref,'provider_diffuse_rgb_median_linear':median.tolist(),'channel_gain_normalized_green':gain.tolist(),'source_diffuse_luminance_preserved':True,'applies_only_to_grass_role':True}
(out/'SOURCE-MATERIALS.json').write_text(json.dumps(manifest,indent=2,sort_keys=True)+'\n')
