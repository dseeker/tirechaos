#!/usr/bin/env python3
"""Fail-closed structural verification for an unsigned iPhoneOS device build.
Not a signature, App Store, installability, device run, or Metal runtime verifier.
"""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import struct
import sys

ARM64=0x0100000C
MH_MAGIC_64=0xFEEDFACF
MH_EXECUTE=2
MH_DYLIB=6
LC_BUILD_VERSION=0x32
PLATFORM_IOS=2

def readat(f,offset,length):
    f.seek(offset)
    data=f.read(length)
    if len(data)!=length:raise ValueError("truncated Mach-O")
    return data

def version(v):
    return f"{v>>16}.{(v>>8)&255}.{v&255}"

def mach_slices(path):
    size=path.stat().st_size
    with path.open("rb") as f:
        magic=readat(f,0,4)
        offsets=[]
        if magic in (b"\xca\xfe\xba\xbe",b"\xca\xfe\xba\xbf"):
            is64=magic==b"\xca\xfe\xba\xbf"
            n=struct.unpack(">I",readat(f,4,4))[0]
            if not 1<=n<=16:raise ValueError(f"{path}: invalid fat architecture count")
            width=32 if is64 else 20
            for i in range(n):
                b=readat(f,8+i*width,width)
                if is64:cpu,sub,off,sz,align,res=struct.unpack(">IIQQII",b)
                else:cpu,sub,off,sz,align=struct.unpack(">IIIII",b)
                if sz<32 or off<8+n*width or off+sz>size:
                    raise ValueError(f"{path}: bad fat slice")
                offsets.append((off,sz,cpu))
        elif magic==b"\xcf\xfa\xed\xfe":
            offsets.append((0,size,None))
        else:
            raise ValueError(f"{path}: not a supported 64-bit Mach-O")
        out=[]
        for off,sz,expected_cpu in offsets:
            hdr=struct.unpack("<8I",readat(f,off,32))
            magic,cpu,sub,kind,ncmds,cmdsize,flags,res=hdr
            if magic!=MH_MAGIC_64 or (expected_cpu is not None and cpu!=expected_cpu):
                raise ValueError(f"{path}: invalid slice header")
            if ncmds>10000 or cmdsize+32>sz:
                raise ValueError(f"{path}: invalid commands")
            pos=off+32;end=pos+cmdsize;build=[]
            for _ in range(ncmds):
                cmd,csize=struct.unpack("<2I",readat(f,pos,8))
                if csize<8 or pos+csize>end:
                    raise ValueError(f"{path}: invalid command size")
                if cmd==LC_BUILD_VERSION:
                    if csize<24:raise ValueError(f"{path}: short build version")
                    plat,minimum,sdk,tools=struct.unpack("<4I",readat(f,pos+8,16))
                    build.append({"platform":plat,"min_os":version(minimum),"sdk":version(sdk)})
                pos+=csize
            if pos!=end or len(build)!=1:
                raise ValueError(f"{path}: exact LC_BUILD_VERSION missing")
            out.append({"cpu":cpu,"subtype":sub&0xffffff,"kind":kind,
                        "slice_bytes":sz,**build[0]})
    return out

def hashfile(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()

def verify_device(path,kind,*,final=False):
    slices=mach_slices(path)
    arm=[s for s in slices if s["cpu"]==ARM64 and s["subtype"] in (0,1)]
    if len(arm)!=1 or arm[0]["platform"]!=PLATFORM_IOS or arm[0]["kind"]!=kind:
        raise ValueError(f"{path}: no regular arm64 iPhoneOS device slice: {slices}")
    if final and any(s["cpu"]!=ARM64 or s["platform"]!=PLATFORM_IOS or s["kind"]!=kind for s in slices):
        raise ValueError(f"{path}: final bundle includes non-device/non-arm64 slice: {slices}")
    return {"bytes":path.stat().st_size,"sha256":hashfile(path),"slices":slices}

def sole(paths,description):
    paths=list(paths)
    if len(paths)!=1:raise ValueError(f"expected exactly one {description}, got {paths}")
    return paths[0]

def app_verify(app,bundle,version_number,build,source):
    app=app.resolve()
    plist=plistlib.loads((app/"Info.plist").read_bytes())
    for k,v in {"CFBundleIdentifier":bundle,"CFBundleShortVersionString":version_number,
                "CFBundleVersion":build,"CFBundlePackageType":"APPL",
                "UIDeviceFamily":[2]}.items():
        if plist.get(k)!=v:raise ValueError(f"unexpected plist {k}: {plist.get(k)!r}")
    minimum=plist.get("MinimumOSVersion","")
    if tuple(map(int,minimum.split(".")))[:2] < (16,0):
        raise ValueError(f"invalid iPad Metal deployment target {minimum}")
    if plist.get("DTPlatformName")!="iphoneos":
        raise ValueError("not a built iPhoneOS app")
    exe=plist["CFBundleExecutable"]
    if Path(exe).name!=exe:raise ValueError("unsafe executable basename")
    binary=verify_device(app/exe,MH_EXECUTE,final=True)
    pack=sole(app.rglob("*.pck"),"bundled project pack")
    with pack.open("rb") as f:
        if f.read(4)!=b"GDPC" or pack.stat().st_size<1_000_000:
            raise ValueError("missing/invalid actual bundled game pack")
    frameworks=app/"Frameworks"
    voxel=sole((p for p in frameworks.rglob("*") if p.is_file() and not p.is_symlink() and p.name in ("libvoxel.ios.template_release.arm64","libvoxel.ios.template_release.arm64.dylib")),"native Voxel executable")
    terrain=sole((p for p in frameworks.rglob("*") if p.is_file() and not p.is_symlink() and p.name in ("libterrain.ios.release.universal","libterrain.ios.release.universal.dylib")),"native Terrain3D executable")
    manifests=list(app.rglob("PrivacyInfo.xcprivacy"))
    if not manifests:raise ValueError("generated privacy manifest not found")
    for p in manifests:plistlib.loads(p.read_bytes())
    return {"source":source,"architecture":"arm64 iPhoneOS","device_family":"iPad only",
            "version":version_number,"build_number":build,"minimum_ios":minimum,
            "actual_device_binary":binary,
            "pck":{"path":str(pack.relative_to(app)),"bytes":pack.stat().st_size,"sha256":hashfile(pack)},
            "voxel":{"path":str(voxel.relative_to(app)),**verify_device(voxel,MH_DYLIB,final=True)},
            "terrain3d":{"path":str(terrain.relative_to(app)),**verify_device(terrain,MH_DYLIB,final=True)},
            "privacy_manifest_paths":[str(x.relative_to(app)) for x in manifests],
            "launch_storyboard":plist.get("UILaunchStoryboardName"),
            "xcode_unsigned_device_compile":True,"signed_distributable_ipa":False,
            "actual_ipad_launch":False,"actual_renderer":None,
            "limitation":"Structural arm64 device compile only. No signing/provisioning, IPA, App Store validation, actual Metal render, Jolt/GDExtension runtime or touch proof."}

def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--voxel",type=Path)
    p.add_argument("--terrain",type=Path)
    p.add_argument("--app",type=Path)
    p.add_argument("--bundle")
    p.add_argument("--version")
    p.add_argument("--build")
    p.add_argument("--source")
    a=p.parse_args(argv)
    if a.app:
        if not all((a.bundle,a.version,a.build,a.source)):
            raise ValueError("app mode requires exact identity/version/build/source")
        result=app_verify(a.app,a.bundle,a.version,a.build,a.source)
    else:
        if not a.voxel or not a.terrain:raise ValueError("two exact pinned library paths required")
        result={"pre_export_device_slice_voxel":verify_device(a.voxel,MH_DYLIB),
                "pre_export_device_slice_terrain3d":verify_device(a.terrain,MH_DYLIB),
                "runtime":False}
    print(json.dumps(result,indent=2,sort_keys=True))

if __name__=="__main__":
    try:main()
    except (ValueError,OSError,KeyError,struct.error) as exc:raise SystemExit(str(exc))
