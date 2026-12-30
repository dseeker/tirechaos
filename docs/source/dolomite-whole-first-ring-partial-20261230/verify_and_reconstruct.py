#!/usr/bin/env python3
"""Verify exact Git segments and reconstruct only the 14 complete original official TIFFs."""
import argparse, hashlib, json, pathlib, zlib
p=argparse.ArgumentParser()
p.add_argument("output", type=pathlib.Path)
a=p.parse_args()
root=pathlib.Path(__file__).resolve().parent
manifest=json.loads((root/"source-parts-manifest.json").read_text())
assert len(manifest["rows"])==14 and manifest["actual_each_exact"]
assert hashlib.sha256((root/"whole-first-ring-actual-proven512/actual-partial-valid-source-coverage-proof.json").read_bytes()).hexdigest()==manifest["actual_source_coverage_proof_sha256"]
a.output.mkdir(parents=True,exist_ok=True)
original_total=packed_total=count=0
for row in manifest["rows"]:
    packed=bytearray()
    for part in row["parts"]:
        assert pathlib.Path(part["part"]).name==part["part"]
        data=(root/"source-parts"/part["part"]).read_bytes()
        assert len(data)==part["bytes"] and len(packed)==part["offset"]
        assert hashlib.sha256(data).hexdigest()==part["sha256"]
        assert hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()==part["git_sha1"]
        packed.extend(data)
        count+=1
    assert len(packed)==row["packed_bytes"] and hashlib.sha256(packed).hexdigest()==row["packed_sha256"]
    d=zlib.decompressobj()
    raw=d.decompress(packed,row["original_tiff_bytes"]+1)
    assert d.eof and not d.unused_data and not d.unconsumed_tail
    assert len(raw)==row["original_tiff_bytes"] and hashlib.sha256(raw).hexdigest()==row["original_tiff_sha256"]
    path=a.output/(row["name"]+".tif")
    assert not path.exists() or path.read_bytes()==raw
    path.write_bytes(raw)
    original_total+=len(raw);packed_total+=len(packed)
    print(row["name"],len(raw),row["original_tiff_sha256"])
assert count==53 and original_total==manifest["actual_total_original_bytes"] and packed_total==manifest["actual_total_packed_bytes"]
print("VERIFIED_EXACT_COMPLETE_SOURCE",count,original_total,packed_total)
