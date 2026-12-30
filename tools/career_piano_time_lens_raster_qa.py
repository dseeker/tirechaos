#!/usr/bin/env python3
"""Independent actual isolated CPU Vulkan PNG and exact optical witness readback."""
import argparse,hashlib,json,pathlib
from PIL import Image,ImageChops
def sha(data):return hashlib.sha256(data).hexdigest()
def main():
    p=argparse.ArgumentParser()
    p.add_argument("actual_source_record",type=pathlib.Path)
    p.add_argument("actual_optical_record",type=pathlib.Path)
    p.add_argument("actual_raster_witness",type=pathlib.Path)
    p.add_argument("out",type=pathlib.Path);a=p.parse_args()
    src=a.actual_source_record.read_bytes();opt=a.actual_optical_record.read_bytes();raw=a.actual_raster_witness.read_bytes()
    source=json.loads(src);optics=json.loads(opt);w=json.loads(raw);failures=[];images={}
    def expect(cond,label):
        if not cond:failures.append(label)
    expect(sha(src)==w.get("source_record_sha256")=="c2f77345a8ceb2d601ff541a2463847106ad6dfcca180f88a044163680345214","actual source sealed")
    expect(sha(opt)==w.get("source_optical_sha256")=="5b055ff699fc1f4ad74993206d11abfdb289c4b3c766a5350bb5f3e2741bba22","actual optics sealed")
    expect(source["failures"]==optics["failures"]==w["failures"]==0 and w.get("diagnostic_only") is True,"actual source, optics and raster fixture gates")
    expect(all(w.get(k) is False for k in ("original_cinematic_gate_qualified","live_gameplay_qualified","full_handoff_qualified","full_terrain_qualified","physical_gpu_qualified")),"diagnostic limitation explicit")
    renderer=w["renderer"];expect(renderer["display"]!="headless" and renderer["method"]=="forward_plus" and renderer["driver"]=="vulkan" and ("llvmpipe" in renderer["adapter"].lower() or "lavapipe" in renderer["adapter"].lower()),"actual CPU Vulkan readback")
    expect(w["source_guard"]==w["source_after"] and w["source_disposed"] is True and w["save_before"]==w["save_after"]=="missing","actual source READY scene disposed before raster, save unchanged")
    world=w["world"];expect(world["source_mesh_identity"] is True and world["source_visual_count"]==30,"actual source meshes")
    for kind in ("world_id","space_rid","scenario_rid"):
        expect(world["source_"+kind] not in ("0","null") and world["proxy_"+kind] not in ("0","null",world["source_"+kind]),"actual effective resource isolation "+kind)
    def draw(case,label,visible):
        caps=case.get("captures",[]);decoded=[]
        expect(case.get("ok") is True and case.get("stable") is True and len(caps)==2,label+": actual warm pair")
        for cap in caps:
            name=cap["path"].removeprefix("user://")
            expect(pathlib.Path(name).name==name,label+": safe exact PNG filename")
            path=a.actual_raster_witness.parent/name
            if not path.is_file():failures.append(label+": missing PNG");continue
            raw_png=path.read_bytes()
            with Image.open(path) as im:rgba=im.convert("RGBA")
            actual=sha(rgba.tobytes())
            expect(actual==cap["rgba_sha256"] and sha(raw_png)==cap["png_sha256"] and rgba.size==(1280,720),label+": actual decoded and file SHA")
            if visible:expect(cap["objects"]>0 and cap["draw_calls"]>0,label+": actual native render objects/draws")
            images[name]=rgba
            decoded.append((actual,name))
        if len(decoded)==2:expect(decoded[0][0]==decoded[1][0],label+": exact warm decoded pixels")
        return decoded[-1] if decoded else ("missing","")
    keys=[0,120,240,300,480];expect(w["selected_ticks"]==keys,"predeclared exact representative times")
    metrics={};selected={}
    for tick in keys:
        case=w["actual_draws"][str(tick)];matched=[]
        for fps in (30,60,120):
            v=case[str(fps)];expected=optics["results"][str(fps)]["rows"][tick*fps//120]
            expect(v["source_row_exact"] is True and all(v["row"][k]==expected[k] for k in ("tire","piano","camera","fov","projection","optics","tire_framed","piano_framed")),"exact actual prior optics reconstructed")
            matched.append(draw(v["draw"],f"{tick}/{fps}",True))
        expect(len({x[0] for x in matched})==1,"actual cross-arm decoded pixels exact "+str(tick))
        selected[tick]=matched[-1]
    expect(len({x[0] for x in selected.values()})==len(keys),"distinct actual raster time samples")
    control={k:draw(v,k,True) for k,v in w["actual_visibility_controls"].items()}
    expect(control["all_visible"][0]==control["all_returned"][0]==selected[300][0],"actual close visible exact return")
    both=images.get(control["all_visible"][1])
    for key in ("no_tire","no_piano"):
        other=images.get(control[key][1])
        if both is not None and other is not None:
            # RGB difference mask avoids RGBA transparent-alpha bbox ambiguity.
            difference=ImageChops.difference(both.convert("RGB"),other.convert("RGB"))
            count=sum(px!=(0,0,0) for px in difference.getdata())
            expect(count>0,"actual distinct source subject raster contribution "+key)
            metrics[key+"_different_rgb_pixels"]=count
        else:failures.append("missing visibility control decode")
    result={"actual_witness_sha256":sha(raw),"passed":not failures,"failures":failures,"actual_decoded_pngs":len(images),"visibility_metrics":metrics,"selected":selected,"renderer":renderer,"diagnostic_only":True,"full_terrain_qualified":False,"physical_gpu_qualified":False,"original_cinematic_gate_qualified":False}
    a.out.write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print(json.dumps(result,sort_keys=True));raise SystemExit(1 if failures else 0)
if __name__=="__main__":main()
