#!/usr/bin/env python3
"""Read Godot 4.8 standalone unencrypted PCK directory; preserve actual helper bytes.
Pinned format reference: Godot 6b1d9928d core/io/file_access_pack.cpp.
"""
import hashlib,json,pathlib,struct,sys
pack,stage,out=map(pathlib.Path,sys.argv[1:4]);out.mkdir(parents=True,exist_ok=True)
EXPECTED={"controller_menu_review":("3807edb403039d8bfc6cf63df43f3961bb93b799","e6b906c4445258d637c1a0ec48066fd3c3bd37ed0ecd0492808e58be9df4dc67"),"garage_detail_view_review":("bf5849e14442706c3d3fadcb0f75c220904e010d","2c3f57793a8c03cfa330b37584e98194236327a194baad570f7ddb69b2885146")}
def need(ok,msg):
    if not ok:raise AssertionError(msg)
def get(f,n):
    b=f.read(n);need(len(b)==n,"truncated actual PCK");return b
def digest_file(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
    return h.hexdigest()
with pack.open("rb") as f:
    need(get(f,4)==b"GDPC","actual standalone PCK magic")
    version,major,minor,patch,flags,base,directory=struct.unpack("<5I2Q",get(f,36))
    need((version,major,minor,patch,flags)==(4,4,8,0,2),"actual Godot4.8 V4 unencrypted relative-base PCK")
    need(0<base<directory<pack.stat().st_size,"actual directory bounds");f.seek(directory)
    count=struct.unpack("<I",get(f,4))[0];need(0<count<100000,"actual file count")
    entries={}
    for _ in range(count):
        length=struct.unpack("<I",get(f,4))[0];need(0<length<4096,"actual path length")
        path=get(f,length).rstrip(b"\0").decode("utf-8").removeprefix("res://")
        off,size=struct.unpack("<2Q",get(f,16));md5=get(f,16);bits=struct.unpack("<I",get(f,4))[0]
        need(path not in entries,"duplicate actual PCK path");entries[path]=(base+off,size,md5,bits)
    result={"actual_pack_sha256":digest_file(pack),"pack_bytes":pack.stat().st_size,"pack_file_count":count,"pack_header":[version,major,minor,patch,flags,base,directory],"helpers":{}}
    for helper,(source_sha,token_sha) in EXPECTED.items():
        raw=(stage/"scripts"/(helper+".gd")).read_bytes();actual_source=hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest();need(actual_source==source_sha,"staged source different")
        result["helpers"][helper]={"staged_source_git_blob":actual_source}
        for ext in (".gdc",".gd.remap"):
            path="scripts/"+helper+ext;need(path in entries,"actual packed helper missing "+path)
            off,size,md5,bits=entries[path];need(bits==0 and base<=off and off+size<=directory,"actual helper bounds or flags")
            f.seek(off);data=get(f,size);need(hashlib.md5(data).digest()==md5,"actual packed content MD5")
            h=hashlib.sha256(data).hexdigest()
            if ext==".gdc":need(data[:4]==b"GDSC" and h==token_sha,"actual packed token bytes differ from corrected tiny Web release pack")
            else:need(data.decode("utf-8")=='[remap]\n\npath="res://scripts/'+helper+'.gdc"\n',"actual remap target")
            (out/(helper+ext)).write_bytes(data);result["helpers"][helper][ext]={"bytes":size,"sha256":h,"pack_md5":md5.hex()}
(out/"packed-helper-identity.json").write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
print("ACTUAL PACKED SOURCE/TOKEN/REMAP IDENTITIES VERIFIED",json.dumps(result,sort_keys=True))
