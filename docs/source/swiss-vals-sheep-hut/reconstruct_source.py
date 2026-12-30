#!/usr/bin/env python3
"""Reassemble the exact independently archived openly licensed source GLB."""
import hashlib,json,pathlib,os,argparse
p=pathlib.Path(__file__).resolve().parent
a=argparse.ArgumentParser();a.add_argument("out",type=pathlib.Path);q=a.parse_args()
assert not q.out.exists(),q.out
m=json.loads((p/"source-parts-manifest.json").read_text())
raw=bytearray()
for row in m["parts"]:
    assert row["offset"]==len(raw)
    b=(p/"source-parts"/row["part"]).read_bytes()
    assert len(b)==row["bytes"] and hashlib.sha256(b).hexdigest()==row["sha256"]
    assert hashlib.sha1(b"blob "+str(len(b)).encode()+b"\x00"+b).hexdigest()==row["git_sha1"]
    raw.extend(b)
assert len(raw)==m["actual_source_archive_bytes"] and hashlib.sha256(raw).hexdigest()==m["actual_source_archive_sha256"]
with q.out.open("xb") as f:f.write(raw)
print(len(raw),hashlib.sha256(raw).hexdigest(),q.out)
