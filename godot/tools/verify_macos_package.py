#!/usr/bin/env python3
"""Verify the Apple Silicon-only product bundle, without executing it on Linux."""
import argparse
import hashlib
import json
import plistlib
import stat
import struct
import zipfile
from pathlib import Path, PurePosixPath

CPU_TYPE_ARM64 = 0x0100000C
LC_CODE_SIGNATURE = 0x1D
MH_MAGIC_64 = 0xFEEDFACF
MH_EXECUTE = 2


def check_mach_o(data):
    magic, cpu, subtype, kind, ncmds, cmdsize, flags, reserved = struct.unpack_from("<8I", data)
    assert magic == MH_MAGIC_64 and cpu == CPU_TYPE_ARM64 and kind == MH_EXECUTE, "expected thin arm64 executable"
    assert 32 + cmdsize <= len(data)
    cursor = 32
    signature = None
    for _ in range(ncmds):
        cmd, size = struct.unpack_from("<2I", data, cursor)
        assert size >= 8 and cursor + size <= 32 + cmdsize
        if cmd == LC_CODE_SIGNATURE:
            off, length = struct.unpack_from("<2I", data, cursor + 8)
            assert length > 0 and off + length <= len(data)
            signature = data[off:off+length]
        cursor += size
    assert cursor == 32 + cmdsize and signature, "missing embedded signature"
    magic, length, count = struct.unpack_from(">3I", signature)
    assert magic == 0xFADE0CC0 and length <= len(signature) and count > 0, "missing signature superblob"
    adhoc = False
    for i in range(count):
        kind, offset = struct.unpack_from(">2I", signature, 12 + i*8)
        if kind == 0 or 0x1000 <= kind <= 0x1005:
            cd_magic, cd_len, cd_version, cd_flags = struct.unpack_from(">4I", signature, offset)
            assert cd_magic == 0xFADE0C02 and offset + cd_len <= length
            adhoc |= bool(cd_flags & 0x2)
    assert adhoc, "expected built-in ad-hoc signature"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--version", required=True)
    parser.add_argument("--source", required=True)
    args = parser.parse_args()
    with zipfile.ZipFile(args.archive) as z:
        assert z.testzip() is None, "corrupt archive"
        entries = z.namelist()
        assert len(entries) == len(set(entries)), "duplicate archive paths"
        for name in entries:
            path = PurePosixPath(name)
            assert not path.is_absolute() and ".." not in path.parts
        info = "TireChaos.app/Contents/Info.plist"
        plist = plistlib.loads(z.read(info))
        executable = "TireChaos.app/Contents/MacOS/" + plist["CFBundleExecutable"]
        assert plist["CFBundleIdentifier"] == "io.github.dseeker.tirechaos"
        assert plist["CFBundleShortVersionString"] == args.version
        assert plist["CFBundleVersion"] == args.version
        assert stat.S_IMODE(z.getinfo(executable).external_attr >> 16) & 0o111
        check_mach_o(z.read(executable))
        resources = [n for n in entries if n.startswith("TireChaos.app/Contents/Resources/") and n.endswith(".pck")]
        assert len(resources) == 1, "expected bundled project pack"
        pck = resources[0]
        assert z.getinfo(pck).file_size > 1_000_000
        with z.open(pck) as pack:
            assert pack.read(4) == b"GDPC", "invalid PCK header"
        assert z.getinfo("TireChaos.app/Contents/_CodeSignature/CodeResources").file_size > 0
        for notice in ("LICENSE", "ASSET-SOURCES.md", "FONT-OFL.txt", "ELEVATION-NOTICES.txt", "EVEREST-ELEVATION-NOTICES.txt", "AUDIO-SOURCES.md", "MACOS-README.md", "GPU-PLAYTEST.md", "BUILD-INFO.txt"):
            assert z.getinfo(notice).file_size > 0
        assert args.source in z.read("BUILD-INFO.txt").decode()
        evidence = {
            "architecture": "arm64", "macho": "thin MH_EXECUTE", "signature": "embedded ad-hoc (structure checked, not macOS trust/notarization)",
            "version": args.version, "source": args.source, "min_macos": plist.get("LSMinimumSystemVersion"),
            "app_executable": executable, "executable_bytes": z.getinfo(executable).file_size,
            "project_pack": pck, "pck_bytes": z.getinfo(pck).file_size,
            "archive_bytes": args.archive.stat().st_size, "runtime_test": "not performed",
        }
    with args.archive.open("rb") as f:
        evidence["sha256"] = hashlib.file_digest(f, "sha256").hexdigest()
    print(json.dumps(evidence, indent=2))


if __name__ == "__main__":
    main()
