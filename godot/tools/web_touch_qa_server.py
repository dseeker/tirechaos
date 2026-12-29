"""QA-only pacing of original sealed binary HTTP responses.

No extra request, no body/header/cache transformation, no runtime/game pacing.
The real browser response SHA is independently mandatory.
"""
import hashlib, math, time
PROTECTED_LARGE=("index.pck","index.wasm")
CHUNK_BYTES=64*1024
INTER_CHUNK_DELAY_SECONDS=.002

def copy_paced_large(source,writer,name,expected,records,*,sleep=time.sleep,clock=time.monotonic):
    assert name in PROTECTED_LARGE and expected["bytes"]>0
    start=clock();h=hashlib.sha256();count=0;chunks=0;delays=0;complete=False
    try:
        while True:
            data=source.read(CHUNK_BYTES)
            if not data:break
            assert len(data)<=CHUNK_BYTES and count+len(data)<=expected["bytes"],("invalid sealed response length",name,count,len(data))
            written=writer.write(data)
            assert written==len(data),("short original HTTP write",name,written,len(data))
            writer.flush()
            h.update(data);count+=len(data);chunks+=1
            if count<expected["bytes"]:
                sleep(INTER_CHUNK_DELAY_SECONDS);delays+=1
        assert count==expected["bytes"] and h.hexdigest()==expected["sha256"],("original sealed server bytes changed",name,count,h.hexdigest(),expected)
        complete=True
    finally:
        records.append({"path":name,"actual_bytes_written":count,"actual_sha256_written":h.hexdigest(),
                        "chunk_bytes":CHUNK_BYTES,"requested_inter_chunk_delay_seconds":INTER_CHUNK_DELAY_SECONDS,
                        "chunks":chunks,"delay_calls":delays,"complete":complete,"elapsed_seconds":clock()-start,
                        "qa_transport_pace_only":True,"not_real_load_or_gpu_performance":True})

def verify_initial_large_pace(records,inventory):
    # Fresh initial page must have exactly the two protected binary response
    # copies completed. Later same-origin reload response copies are recorded
    # independently, not confused with this original witness.
    assert len(records)==len(PROTECTED_LARGE) and {r["path"] for r in records}==set(PROTECTED_LARGE),("missing or duplicate actual initial large HTTP pace record",records)
    for r in records:
        name=r["path"];expected=inventory[name];n=expected["bytes"];chunks=math.ceil(n/CHUNK_BYTES)
        assert r["complete"] is True and r["actual_bytes_written"]==n and r["actual_sha256_written"]==expected["sha256"],r
        assert r["chunk_bytes"]==CHUNK_BYTES and r["requested_inter_chunk_delay_seconds"]==INTER_CHUNK_DELAY_SECONDS and r["chunks"]==chunks and r["delay_calls"]==chunks-1,r
        assert r["qa_transport_pace_only"] and r["not_real_load_or_gpu_performance"]
    return [dict(r) for r in records]
