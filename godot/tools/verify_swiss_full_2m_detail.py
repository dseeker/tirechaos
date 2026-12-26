#!/usr/bin/env python3
"""Verify complete native Swiss detail pack after transfer/extraction.
No network, no GDAL, no runtime scene, no binary writes.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zipfile
import zlib

ROOT=Path(__file__).resolve().parents[1]
FULL_PREFIX="godot/assets/elevation/swiss/detail_full/"
POSTS=321
SOURCE_SHA="047b07dcf11e3d859cc2843fbbfc9f0e69b4ea0aecbc72a8796c4572e008cdb8"
BASE_SHA="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"

def sha(raw):return hashlib.sha256(raw).hexdigest()

def edges(raw):
    width=POSTS*2
    west=b"".join(raw[z*width:z*width+2] for z in range(POSTS))
    east=b"".join(raw[z*width+width-2:z*width+width] for z in range(POSTS))
    return west,east,raw[:width],raw[-width:]

def verify(pilot_dir,read_full,expected_manifest_sha):
    manifest_bytes=read_full("manifest.json")
    if expected_manifest_sha:assert sha(manifest_bytes)==expected_manifest_sha
    m=json.loads(manifest_bytes)
    assert m["complete"] is True and m["chunk_count"]==256 and m["pilot_chunk_count"]==42 and m["full_chunk_count"]==214
    assert m["source_manifest_sha256"]==SOURCE_SHA and m["base_10m_raw_sha256"]==BASE_SHA
    assert m["source_tile_count"]==144 and m["unique_source_aligned_posts"]==5121*5121
    assert m["shared_boundaries_verified"]==480 and m["shared_boundary_error_cm"]==0
    assert sha((pilot_dir/"manifest.json").read_bytes())==m["pilot_manifest_sha256"]
    expected_pilot={tuple(row["key"]):row for row in json.loads((pilot_dir/"manifest.json").read_text())["chunks"]}
    assert len(expected_pilot)==42
    data={tuple(row["key"]):row for row in m["chunks"]}
    assert len(data)==256 and set(data)=={(x,z) for z in range(16) for x in range(16)}
    all_edges={};seams=0;counts={"pilot":0,"full":0};sizes={"pilot":0,"full":0}
    for z in range(16):
        for x in range(16):
            row=data[x,z];file=f"detail_{x:02}_{z:02}.bin";assert row["file"]==file
            location=row["location"];assert location in counts
            if (x,z) in expected_pilot:
                assert location=="pilot"
                old=expected_pilot[x,z]
                assert row["packed_sha256"]==old["packed_sha256"] and row["raw_sha256"]==old["raw_sha256"]
                packed=(pilot_dir/file).read_bytes()
            else:
                assert location=="full";packed=read_full(file)
            assert sha(packed)==row["packed_sha256"] and len(packed)==row["packed_bytes"],file
            raw=zlib.decompress(packed);assert len(raw)==POSTS*POSTS*2 and sha(raw)==row["raw_sha256"],file
            edge=edges(raw)
            if x:
                assert all_edges[x-1,z][1]==edge[0],(x,z,"west")
                seams+=1
            if z:
                assert all_edges[x,z-1][3]==edge[2],(x,z,"north")
                seams+=1
            all_edges[x,z]=edge;counts[location]+=1;sizes[location]+=len(packed)
    assert counts=={"pilot":42,"full":214} and seams==480
    assert sizes["pilot"]==m["pilot_packed_bytes"] and sizes["full"]==m["additional_packed_bytes"]
    print("Verified exact native full manifest SHA256",sha(manifest_bytes))
    print("Verified original pilot packed/raw hashes",counts["pilot"],sizes["pilot"],"bytes")
    print("Verified additional packed/raw hashes",counts["full"],sizes["full"],"bytes")
    print("Verified all 256 source tiles and 480 shared packed centimetre boundaries exactly")
    print("No data fetched, no source changes, no runtime or visual claim.")

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--swiss-assets",type=Path,default=ROOT/"assets/elevation/swiss")
    parser.add_argument("--archive",type=Path)
    parser.add_argument("--expected-manifest-sha")
    args=parser.parse_args()
    if args.archive:
        with zipfile.ZipFile(args.archive) as z:
            names=z.namelist()
            assert len(names)==216 and len(set(names))==216
            assert all(name.startswith(FULL_PREFIX) and ".." not in name for name in names)
            assert sum(name.endswith(".bin") for name in names)==214
            verify(args.swiss_assets/"detail",lambda f:z.read(FULL_PREFIX+f),args.expected_manifest_sha)
    else:
        folder=args.swiss_assets/"detail_full"
        assert len(list(folder.glob("detail_*.bin")))==214
        verify(args.swiss_assets/"detail",lambda f:(folder/f).read_bytes(),args.expected_manifest_sha)
if __name__=="__main__":main()
