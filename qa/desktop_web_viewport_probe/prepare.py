#!/usr/bin/env python3
"""Verify prior official engine package, stage only exact original shell/engine + tiny PCK."""
import argparse,hashlib,json,pathlib,shutil,re
p=argparse.ArgumentParser();p.add_argument("--prior",type=pathlib.Path,required=True);p.add_argument("--pck",type=pathlib.Path,required=True);p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--raw",type=pathlib.Path,required=True);a=p.parse_args()
identity=json.loads((a.prior/"identity.json").read_text())
assert identity["identity"]=={"source":"853b4f51efe146571b64ec5890115cfc6889922b","tree":"8dac8addbfbd9d82753f46a58d3cd6894b81107b","run_id":"52817617036","run_attempt":"1"}
assert identity["ordinary_public_package"] is True
pins={"index.html":(5959,"7294c9bf3901e88d4ff9f0cb6bc72e9fd8bd9dadaf9b70af7b29b8975ef451fb"),"index.js":(282807,"c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16"),"index.wasm":(32012415,"ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0"),"index.audio.worklet.js":(7298,"5b476a9c9ce642c0ee4256436d1bc31d9c38f868aca0f9a8e2a57c18d2dec2a3"),"index.audio.position.worklet.js":(2968,"9563a71ccf01e408b2ca37f5a0c9945a49f03c24971c3c7b88bc0c8f047a74a9"),"index.pck":(132189476,"ebea4e6373beb5fe0a92364a3a44b5d7f54c2b3d89b5df67c105050b183e6282"),"build-manifest.json":(1937,"3911583f8d447d74af9533fa47bcae0b07cf6776e9fd90111e52eeb82c1854e7")}
def receipt(f):
    h=hashlib.sha256()
    with f.open("rb") as stream:
        for b in iter(lambda:stream.read(1024*1024),b""):h.update(b)
    return {"bytes":f.stat().st_size,"sha256":h.hexdigest()}
src=a.prior/"dist"
actual={f.relative_to(src).as_posix():receipt(f) for f in src.rglob("*") if f.is_file() and not f.is_symlink()}
assert actual==identity["files"] and len(actual)==16
for k,(n,d) in pins.items():assert actual[k]=={"bytes":n,"sha256":d}
assert json.loads((src/"build-manifest.json").read_text())=={k:v for k,v in actual.items() if k!="build-manifest.json"}
tiny=receipt(a.pck);assert 1000<tiny["bytes"]<2*1024*1024 and tiny["sha256"]!=actual["index.pck"]["sha256"]
a.dist.mkdir(parents=True,exist_ok=False)
for f in ("index.js","index.wasm","index.audio.worklet.js","index.audio.position.worklet.js","index.png","index.icon.png","index.apple-touch-icon.png"):
    shutil.copyfile(src/f,a.dist/f);assert receipt(a.dist/f)==actual[f]
html=(src/"index.html").read_text()
assert html.count("const WORLD_PREVIEW_EXPORT = true;")==1 and "__tireChaosIpadFullQualityProfile" not in html and "__tireChaosTouchProfileRequested" not in html
# Preserve original shipped HTML/loader/resize policy; only substitute tiny pack byte size.
assert re.search(r'"canvasResizePolicy"\s*:\s*2',html), "actual ordinary canvas resize policy2"
assert html.count(str(actual["index.pck"]["bytes"]))==1,"one exact generated prior PCK size"
(a.dist/"index.html").write_text(html.replace(str(actual["index.pck"]["bytes"]),str(tiny["bytes"])))
shutil.copyfile(a.pck,a.dist/"index.pck");assert receipt(a.dist/"index.pck")==tiny
a.raw.mkdir(parents=True,exist_ok=True)
(a.raw/"package-identity.json").write_text(json.dumps({"prior":identity,"tiny":tiny,"served":{f.name:receipt(f) for f in a.dist.iterdir()},"only_html_change":"declared PCK byte length","actual_original_game_loaded":False},indent=2)+"\n")
