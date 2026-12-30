#!/usr/bin/env python3
"""Independent real CPU Vulkan isolated copied-environment phase diagnosis."""
import argparse,hashlib,json,pathlib
from PIL import Image,ImageChops
def sha(data):return hashlib.sha256(data).hexdigest()
def main():
    p=argparse.ArgumentParser()
    p.add_argument("actual_fog_witness",type=pathlib.Path);p.add_argument("out",type=pathlib.Path)
    a=p.parse_args();raw=a.actual_fog_witness.read_bytes();w=json.loads(raw);failures=[];metrics={}
    def expect(cond,label):
        if not cond:failures.append(label)
    expect(w.get("source_record_sha256")=="c2f77345a8ceb2d601ff541a2463847106ad6dfcca180f88a044163680345214" and w.get("source_optical_sha256")=="5b055ff699fc1f4ad74993206d11abfdb289c4b3c766a5350bb5f3e2741bba22","actual source hashes")
    expect(w.get("diagnostic_only") is True and all(w.get(k) is False for k in ("original_native_raster_gate_qualified","original_cinematic_gate_qualified","full_terrain_qualified","physical_gpu_qualified")),"scope no original raster acceptance")
    expect(w["source_guard"]==w["source_after"] and w["source_disposed"] is True and w["save_before"]==w["save_after"]=="missing","actual source READY disposed read only")
    original=w["original_environment"]
    expect(original["volumetric_fog"] is True and original["fog_history"] is True,"actual source copied fog history precondition")
    for profile in ("stock","history-off","restored-negative"):
        arm=w["arms"][profile];state=dict(original);state["fog_history"]=profile!="history-off"
        expect(arm["env"]==state,profile+": actual only copied history setting differs")
        phase=arm["phase"];captures=phase["captures"];images=[];digests=[];frames=[]
        expect(len(captures)==16 and phase["ok"] is True,profile+": actual phase evidence")
        for i,cap in enumerate(captures):
            file=cap["path"].removeprefix("user://");path=a.actual_fog_witness.parent/file
            expect(pathlib.Path(file).name==file and cap["phase_index"]==i and path.is_file(),profile+": actual exact PNG path")
            if not path.is_file():continue
            data=path.read_bytes()
            with Image.open(path) as im:rgba=im.convert("RGBA")
            digest=sha(rgba.tobytes())
            expect(digest==cap["rgba_sha256"] and sha(data)==cap["png_sha256"] and rgba.size==(1280,720) and cap["objects"]>0 and cap["draw_calls"]>0,profile+": independently decoded native PNG")
            images.append(rgba);digests.append(digest);frames.append(cap["actual_draw_frame"])
        expect(len(frames)==16 and frames==list(range(frames[0],frames[0]+16)),profile+": consecutive actual drawn frames")
        unique=len(set(digests));expect(unique==phase["unique"] and bool(unique==1)==phase["exact"],profile+": exact pixel phase predicate")
        if len(images)==16:
            counts=[];max_delta=0
            for x,y in zip(images,images[1:]):
                diff=ImageChops.difference(x.convert("RGB"),y.convert("RGB"))
                counts.append(sum(px!=(0,0,0) for px in diff.getdata()))
                max_delta=max(max_delta,max(mx for _,mx in diff.getextrema()))
            metrics[profile]={"unique":unique,"max_changed_pixels":max(counts),"min_changed_pixels":min(counts),"max_rgb_delta":max_delta}
    expect(w.get("failures")==0 and w.get("causal_discrimination") is True and metrics.get("stock",{}).get("unique",0)>1 and metrics.get("restored-negative",{}).get("unique",0)>1 and metrics.get("history-off",{}).get("unique")==1,"actual copied history-only causal discrimination")
    result={"actual_witness_sha256":sha(raw),"passed":not failures,"failures":failures,"metrics":metrics,"diagnostic_only":True,"original_native_raster_gate_qualified":False,"original_cinematic_gate_qualified":False}
    a.out.write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print(json.dumps(result,sort_keys=True));raise SystemExit(1 if failures else 0)
if __name__=="__main__":main()
