"""Held, explicit mobile-only ETC2 review staging. No public defaults."""
import hashlib
import json
from pathlib import Path
import re

# Exact reviewed opaque JPG physical-art colors, two additional ordinary
# cosmetic texture channels from the Caldera Web shader. Never glob-expand.
TEXTURE_SHA256 = {
    "assets/terrain/short_grass_albedo.jpg": "5fd8edc1a04e2b9b093229dd0ec41f29668dda9fc698f6610b12cdd83b7690cb",
    "assets/terrain/leafy_grass_albedo.jpg": "8e1c6d21365d4b89bc5a35ab664da98a78dbc3ab9ba6100474881c8619a5b113",
    "assets/irish_surface/sparse_grass_albedo.jpg": "3b655de96161164bf2324e136b3409ad8417c9f94750bc008e9c93ee507c2fac",
    "assets/irish_surface/grass_path_3_albedo.jpg": "5b2cdd95e744e90981c9a2d0e172d72495aeb9a00bfe0cfcfdd53c244c487b26",
    "assets/terrain/regional_aerial_15m_albedo.jpg": "57b8041bfe0d0f01430e4dbaad45e7ddddf0a9fc97317f90dbc51f7b0d9e1b5d",
    "assets/terrain/regional_aerial_90m_albedo.jpg": "9b042fe0618ffbc3650592456d7d8d265ba9a1cb5ce802f5f1d86b7ee79508a1",
    "assets/terrain/rock_ground_02_albedo.jpg": "c8d35e03a2d2b2dfb39d686e44e45b9ceff3bdc5e9ed9e82393997b1d2a48880",
    "assets/terrain/rock_ground_02_normal.jpg": "661b107c1abcd82c7447f8c49238b504f02e8d12aa0406c029410f8073f12ba5",
    "assets/terrain/rock_ground_02_roughness.jpg": "c664d5b3f0050609fb8e0947853abad250dced99a15cd27beb15e074d102912f",
}
IMPORT_PARAMS = {
    "compress/mode": "2",
    "compress/high_quality": "false",  # ETC2 (not ASTC) on mobile import
    "compress/normal_map": "2",  # preserve XYZ: custom shader samples blue
    "compress/channel_pack": "0",
    "detect_3d/compress_to": "0",
    "process/size_limit": "1024",  # identical existing Web cap
    "mipmaps/generate": "true",
}
MARKER = "const MOBILE_VRAM_COMPRESSION_REVIEW = true;"
PREVIEW_FALLBACK = "https://dseeker.github.io/tirechaos/"

def enabled(positive=False, negative=False):
    return bool(positive and not negative)

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def replace_param(text, key, value):
    out, count = re.subn(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", text)
    if count != 1:
        raise RuntimeError(f"Missing/ambiguous mobile texture import parameter: {key}")
    return out

def review_sidecar(text):
    if 'importer="texture"' not in text:
        raise RuntimeError("Not a texture importer")
    result = text
    for key, value in IMPORT_PARAMS.items():
        result = replace_param(result, key, value)
    return result

def stage_review(stage, exact_data=(), exact_alpha=(), pins=TEXTURE_SHA256):
    if set(pins) & (set(exact_data) | set(exact_alpha)):
        raise RuntimeError("Protected exact shader data / alpha sprite overlap")
    # Validate all sources and staged import sidecars before any mutation.
    changes = []
    for name, digest in sorted(pins.items()):
        asset = stage / name
        sidecar = stage / (name + ".import")
        if asset.suffix != ".jpg" or not asset.is_file() or asset.is_symlink() or not sidecar.is_file() or sidecar.is_symlink() or sha(asset) != digest:
            raise RuntimeError(f"Unverified exact opaque JPG source: {name}")
        changes.append((sidecar, review_sidecar(sidecar.read_text())))
    for sidecar, text in changes:
        sidecar.write_text(text)
    # Separate mobile-only export, never override ordinary Web fallback.
    presets = stage / "export_presets.cfg"
    text = presets.read_text()
    old = "vram_texture_compression/for_desktop=true"
    if text.count(old) != 1 or text.count("vram_texture_compression/for_mobile=true") != 1:
        raise RuntimeError("Unexpected ordinary Web import platform presets")
    presets.write_text(text.replace(old, "vram_texture_compression/for_desktop=false"))
    shell = stage / "web/shell.html"
    text = shell.read_text()
    anchor = "    const engine = new Engine(GODOT_CONFIG);"
    if text.count(anchor) != 1 or MARKER in text:
        raise RuntimeError("Unexpected explicit review shell")
    text = text.replace(anchor, SHELL_PROBE + "\n" + anchor)
    play_anchor = "          await engine.startGame({...previewArgs, onProgress(current,total) {"
    if text.count(play_anchor) != 1:
        raise RuntimeError("Unexpected public Web start hook")
    text = text.replace(play_anchor, "          requireMobileETC2();\n" + play_anchor)
    fail_anchor = '      notice.textContent = error instanceof Error ? error.message : String(error);'
    if text.count(fail_anchor) != 1:
        raise RuntimeError("Unexpected candidate error fallback")
    shell.write_text(text.replace(fail_anchor, fail_anchor + '\n      const fallback=document.createElement("a");fallback.href="https://dseeker.github.io/tirechaos/";fallback.textContent=" Open regular Web edition";notice.appendChild(fallback);'))

# Small independent throwaway capability/upload probe only in candidate
# shell. Actual engine renderer and compressed uploads still require
# independent Safari/WebGL capture. No user-agent/model detection.
SHELL_PROBE = r'''
    const MOBILE_VRAM_COMPRESSION_REVIEW = true;
    function requireMobileETC2() {
      const probe = document.createElement("canvas");
      probe.width = probe.height = 4;
      const gl = probe.getContext("webgl2", {antialias:false, depth:false, stencil:false});
      if (!gl) throw new Error("ETC2 review requires WebGL 2. Use the regular edition: https://dseeker.github.io/tirechaos/");
      const formats = [
        ["COMPRESSED_RGB8_ETC2",8],["COMPRESSED_SRGB8_ETC2",8],
        ["COMPRESSED_RGBA8_ETC2_EAC",16],["COMPRESSED_SRGB8_ALPHA8_ETC2_EAC",16],
        ["COMPRESSED_R11_EAC",8],["COMPRESSED_RG11_EAC",16]
      ];
      let result = {actual_webgl2:true, actual_etc2_extension:false, uploads:[]};
      try {
        const ext = gl.getExtension("WEBGL_compressed_texture_etc");
        if (!ext) throw new Error("ETC2 hardware formats unavailable. Use the regular edition: https://dseeker.github.io/tirechaos/");
        result.actual_etc2_extension = true;
        const supported = Array.from(gl.getParameter(gl.COMPRESSED_TEXTURE_FORMATS));
        for (const [name,bytes] of formats) {
          const value = ext[name];
          if (typeof value !== "number" || !supported.includes(value))
            throw new Error("Required ETC2 format unavailable: " + name + ". Use the regular edition: https://dseeker.github.io/tirechaos/");
          const texture = gl.createTexture();
          gl.bindTexture(gl.TEXTURE_2D,texture);
          gl.compressedTexImage2D(gl.TEXTURE_2D,0,value,4,4,0,new Uint8Array(bytes));
          const error = gl.getError();
          result.uploads.push({format:name,enum:value,block_bytes:bytes,error:error});
          gl.deleteTexture(texture);
          if (error !== gl.NO_ERROR)
            throw new Error("ETC2 upload failed: " + name + ". Use the regular edition: https://dseeker.github.io/tirechaos/");
        }
      } finally {
        window.__tireChaosMobileETC2Capability = result;
        const lose = gl.getExtension("WEBGL_lose_context");
        if (lose) lose.loseContext();
      }
    }
'''

def imported_witness(stage, pins=TEXTURE_SHA256):
    """Actual imported ETC2 remap + byte witness, not actual GPU proof."""
    rows = {}
    for name, digest in sorted(pins.items()):
        asset = stage / name
        sidecar = stage / (name + ".import")
        text = sidecar.read_text()
        if sha(asset) != digest or review_sidecar(text) != text:
            raise RuntimeError(f"Actual imported policy changed: {name}")
        path = re.findall(r'(?m)^path\.etc2="res://([^"]+\.etc2\.ctex)"$', text)
        if len(path) != 1 or not re.search(r'"vram_texture"\s*:\s*true', text):
            raise RuntimeError(f"Actual ETC2 remap unavailable: {name}")
        mapped = stage / path[0]
        if not mapped.is_file() or mapped.stat().st_size <= 16 or mapped.is_symlink():
            raise RuntimeError(f"Actual ETC2 imported file missing: {name}")
        rows[name] = {"asset_sha256":digest,"actual_imported_path":path[0],"actual_imported_ctex_bytes":mapped.stat().st_size,"actual_imported_ctex_sha256":sha(mapped)}
    return {"actual_import_remap_verified":True,"actual_gpu_upload_verified":False,"actual_device_performance_verified":False,"texture_count":len(rows),"textures":rows}

def pck_witness(pack, imported):
    """Independently verify the exact unencrypted Godot 4.8 V4 PCK members.
    Based on official 6b1d9928 core/io/file_access_pack.cpp/.h; fail closed
    on a different format, unsupported flags, or unexpected remaps.
    """
    import struct
    pack = Path(pack)
    total = pack.stat().st_size
    with pack.open("rb") as stream:
        def read(n):
            data = stream.read(n)
            if len(data) != n:
                raise RuntimeError("Truncated actual PCK")
            return data
        def u32(): return struct.unpack("<I", read(4))[0]
        def u64(): return struct.unpack("<Q", read(8))[0]
        if read(4) != b"GDPC" or u32() != 4 or (u32(),u32(),u32()) != (4,8,0):
            raise RuntimeError("Expected standalone Godot 4.8 V4 PCK")
        flags = u32()
        if flags & ~2:
            raise RuntimeError("Unsupported actual PCK flags")
        base, directory = u64(), u64()
        if not (32 <= base < total and 32 <= directory < total):
            raise RuntimeError("Actual PCK directory/file base bounds")
        stream.seek(directory)
        count = u32()
        if not 0 < count <= 20000:
            raise RuntimeError("Actual PCK file count bound")
        members = {}
        for _ in range(count):
            length = u32()
            if not 0 < length <= 4096:
                raise RuntimeError("Actual PCK filename length")
            path = read(length).rstrip(b"\0").decode("utf-8")
            if "\0" in path or not path:
                raise RuntimeError("Invalid actual PCK path")
            if path.startswith("res://"):path = path[6:]
            if path in members or ".." in Path(path).parts or Path(path).is_absolute():
                raise RuntimeError("Ambiguous actual PCK member")
            offset,size=u64(),u64()
            md5=read(16); member_flags=u32()
            if member_flags or offset+base+size>total:
                raise RuntimeError("Unsupported or truncated actual PCK member")
            members[path]=(base+offset,size,md5)
        def member_digest(path):
            if path not in members:
                raise RuntimeError(f"Actual PCK member missing: {path}")
            offset,size,md5=members[path];stream.seek(offset)
            h=hashlib.sha256();m=hashlib.md5(usedforsecurity=False);left=size
            while left:
                chunk=read(min(1<<20,left));left-=len(chunk);h.update(chunk);m.update(chunk)
            if m.digest()!=md5:
                raise RuntimeError(f"Actual PCK directory MD5 mismatch: {path}")
            return {"bytes":size,"sha256":h.hexdigest()}
        rows={}
        for name,row in imported["textures"].items():
            etc=row["actual_imported_path"]
            witness=member_digest(etc)
            if witness!={"bytes":row["actual_imported_ctex_bytes"],"sha256":row["actual_imported_ctex_sha256"]}:
                raise RuntimeError(f"Actual exported ETC2 bytes differ from staged import: {name}")
            if etc.replace(".etc2.ctex",".s3tc.ctex") in members or etc.replace(".etc2.ctex",".bptc.ctex") in members or etc.replace(".etc2.ctex",".ctex") in members:
                raise RuntimeError(f"Unexpected desktop/uncompressed texture variant in mobile-only pack: {name}")
            offset,size,_=members.get(name+".import",(0,0,b""))
            if not 0 < size <= 16384:
                raise RuntimeError(f"Actual exported texture remap missing: {name}")
            remap=member_digest(name+".import");stream.seek(offset)
            text=read(size).decode("utf-8")
            if f'path.etc2="res://{etc}"' not in text and f'path="res://{etc}"' not in text:
                raise RuntimeError(f"Actual exported remap does not select ETC2: {name}")
            rows[name]={"actual_pck_etc2":witness,"actual_pck_remap":remap}
    return {"actual_pck_etc2_verified":True,"actual_gpu_upload_verified":False,"actual_device_performance_verified":False,"textures":rows}
