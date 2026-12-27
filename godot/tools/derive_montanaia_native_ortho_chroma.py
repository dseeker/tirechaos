#!/usr/bin/env python3
"""Verify exact original RAFVG 10cm WCS source cells and derive bounded chroma data.
This is source appearance evidence, never displacement/vertical cliff geometry or raw albedo.
Requires numpy and Pillow; archive contains 36 original WCS GeoTIFFs, manifest/QA evidence.
"""
import argparse, hashlib, io, json, pathlib, zipfile
import numpy as np
from PIL import Image

SOURCE_MANIFEST_SHA = "e5465a7d74465d86180c3ff9d9f530372e6866703e9590acaefb2327c6e5d7b6"
PIXEL_SHA = "8feeeb593044d6916d1eb97aa115c784d50ec38aa34ed16a4335b8ce301e7980"
PNG_SHA = "7240251b7c46e9602c388508fc73f2bc81058c013016b1e290ce121798b1fb71"
def sha(b):
    return hashlib.sha256(b).hexdigest()

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("archive",type=pathlib.Path)
    ap.add_argument("output",type=pathlib.Path)
    args=ap.parse_args()
    rgb=np.zeros((2400,2400,3),np.float32)
    valid=np.zeros((2400,2400),np.uint8)
    lut=np.where(np.arange(256)/255<=.04045,np.arange(256)/255/12.92,((np.arange(256)/255+.055)/1.055)**2.4)
    with zipfile.ZipFile(args.archive) as z:
        manifest=z.read("NATIVE-ORTHO-MANIFEST.json")
        assert sha(manifest)==SOURCE_MANIFEST_SHA
        m=json.loads(manifest)
        assert m["bounds_EN"]==[305800,5140300,307000,5141500] and m["tile_count"]==36
        seen=set()
        for row in m["files"]:
            i,j=row["i"],row["j"]
            assert 0<=i<6 and 0<=j<6 and (i,j) not in seen; seen.add((i,j))
            d=z.read(row["name"])
            assert len(d)==row["bytes"] and sha(d)==row["sha256"]
            im=Image.open(io.BytesIO(d));a=np.asarray(im)
            assert im.mode=="RGB" and im.size==(2000,2000)
            assert sha(a.tobytes())==row["decoded_rgb_sha256"]
            assert np.allclose(im.tag_v2[34264],row["geo_matrix"],atol=1e-8,rtol=0) and 3045 in im.tag_v2[34735]
            v=np.any(a!=0,axis=2).reshape(400,5,400,5)
            assert int(v.sum())==row["valid_rgb_any_nonzero"]
            lin=lut[a].reshape(400,5,400,5,3);denom=v.sum((1,3))
            mean=(lin*v[...,None]).sum((1,3))/np.maximum(denom[...,None],1)
            s=(slice(j*400,j*400+400),slice(i*400,i*400+400))
            rgb[s]=mean.astype(np.float32);valid[s]=denom.astype(np.uint8)
        assert len(seen)==36 and int(valid.astype(np.uint64).sum())==141370177
    L=np.array([.2126,.7152,.0722],np.float32)
    lum=rgb@L
    ratio=np.clip(rgb/np.maximum(lum[...,None],.0001),.35,1.8)
    t=np.clip((lum-.025)/(.10-.025),0,1)
    ratio=1.+(ratio-1.)*(t*t*(3-2*t))[...,None]
    ratio=np.where(valid[...,None]>0,ratio,1.)
    alpha=np.rint(valid.astype(np.float32)/25*255).astype(np.uint8)
    encoded=np.concatenate([np.rint(ratio*.5*255).clip(0,255).astype(np.uint8),alpha[...,None]],axis=-1)
    assert sha(encoded.tobytes())==PIXEL_SHA,"derived pixels disagree with independently archived exact source"
    args.output.parent.mkdir(exist_ok=True,parents=True)
    Image.fromarray(encoded,"RGBA").save(args.output,compress_level=6)
    actual=sha(args.output.read_bytes())
    print(json.dumps({"decoded_rgba_sha256":PIXEL_SHA,"png_sha256":actual,"matches_original_png_encoding":actual==PNG_SHA,"native_source_tiles":len(seen),"valid_source_pixels":141370177}))
if __name__=="__main__":main()
