#!/usr/bin/env python3
"""Independent, strict 2-mode x 3-arm native ordinary source comparison.

Never calls gameplay or creates images. ROI depth derives from source-projected
actual visible arena/tire mesh bounds; this is not GPU depth-buffer readback,
and projected arena ROI can still be occluded. Report only measured PNG contrast,
do not call visual quality accepted when no meaningful depth difference exists.
"""
import argparse, hashlib, json
from pathlib import Path
import numpy as np
from PIL import Image

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def load(path): return json.loads((path/"report.json").read_text())
def image(path,label): return np.asarray(Image.open(path/(label+".png")).convert("RGB"),dtype=np.float64)
def crop(im, box, vp):
    x,y,w,h=box; vx,vy,vw,vh=vp
    x0=max(0,int(np.ceil((x-vx)/vw*im.shape[1]))+1)
    x1=min(im.shape[1],int(np.floor((x+w-vx)/vw*im.shape[1]))-1)
    y0=max(0,int(np.ceil((y-vy)/vh*im.shape[0]))+1)
    y1=min(im.shape[0],int(np.floor((y+h-vy)/vh*im.shape[0]))-1)
    return im[y0:y1,x0:x1]
def edge(p):
    if min(p.shape[:2],default=0)<5:return None
    y=p@np.array([.2126,.7152,.0722])
    return float((np.abs(np.diff(y,axis=0)).mean()+np.abs(np.diff(y,axis=1)).mean())/2)
def invariant(r):
    # FOV/projection compared independently (physical class float32 tolerance
    # only). No tolerance on actual pose/solver/score/control geometry/text.
    return {k:v for k,v in r.items() if k not in ("optics","fov","projection")}
def close(a,b,epsilon=1e-4):return abs(a-b)<=epsilon
def overlap(a,b):
    return min(a[0]+a[2],b[0]+b[2])>max(a[0],b[0]) and min(a[1]+a[3],b[1]+b[3])>max(a[1],b[1])
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--root",type=Path,required=True)
    p.add_argument("--source",required=True)
    p.add_argument("--output",type=Path,required=True)
    p.add_argument("--require-offscreen",action="store_true")
    args=p.parse_args()
    checks=[]; observations=[]
    def ck(ok,label):checks.append({"ok":bool(ok),"label":label})
    for mode in ("tire_bowling","tire_curling"):
        arms=("stock","negative","positive")
        paths={a:args.root/mode/a for a in arms}
        reports={a:load(paths[a]) for a in arms}
        for a,r in reports.items():
            ck(r["source"]==args.source and r["mode"]==mode and r["arm"]==a and r["renderer"]=="forward_plus" and r["failed"]==0,f"{mode}/{a}: exact actual native driver")
            ck(len(r["raw_rows"])>=229 and r["raw_rows"][-1]["state"]==2,f"{mode}/{a}: complete actual RESULT route")
            ck(r["actual_active_rows"]>0 if a=="positive" else r["actual_active_rows"]==0,f"{mode}/{a}: owner count")
            controls=("keyboard_power","comfort_on","comfort_off","formation","chase","skate","lens_off","lens_on")
            ck(all(r["control_receipts"].get(k) is True for k in controls),f"{mode}/{a}: all genuine rolling controls")
            ck([json.loads(l) for l in (paths[a]/"partial-raw.jsonl").read_text().splitlines()]==r["raw_rows"],f"{mode}/{a}: complete durable raw equality")
            ck([json.loads(l) for l in (paths[a]/"partial-frames.jsonl").read_text().splitlines()]==r["frames"],f"{mode}/{a}: complete durable actual frame manifest equality")
            focused=any(f["label"] in ("01-rolling","02-rolling-later","04-comfort-restored") and f["row"]["optics"]["active"] for f in r["frames"])
            ck(focused==(a=="positive"),f"{mode}/{a}: actual original captured focus witness")
            if args.require_offscreen:ck(r["actual_offscreen_rows"]>0,f"{mode}/{a}: genuine offscreen witness")
            for f in r["frames"]:
                path=paths[a]/(f["label"]+".png")
                with Image.open(path) as im:ck(im.size==tuple(f["size"]) and im.width>=1280 and im.height>=720 and sha(path)==f["sha256"],f"{mode}/{a}/{f['label']}: original full resolution SHA/size")
        stock=reports["stock"]["raw_rows"]
        for a in ("negative","positive"):
            other=reports[a]["raw_rows"]
            ck(len(stock)==len(other) and all(invariant(x)==invariant(y) for x,y in zip(stock,other)),f"{mode}/{a}: exact physical bodies/score/actual camera pose/controls and HUD layout/text")
            ck(len(stock)==len(other) and all(close(x["fov"],y["fov"]) for x,y in zip(stock,other)),f"{mode}/{a}: existing FOV")
            ck(len(stock)==len(other) and all(x["projection"]==y["projection"] for x,y in zip(stock,other)),f"{mode}/{a}: exact actual camera projection matrix string (not relaxed)")
            for r in other:
                o=r["optics"]
                if o["active"]:
                    near,far=o["estimated_limits"];d0,d1=o["mesh_depth"]
                    ck(a=="positive" and r["state"]==1 and o["subject_visible"] and not r["comfort"] and r["lens_allowed"] and near<=d0 and (far<0 or far>=d1) and close(o["effective_ev"],o["stage_ev"],1e-5),f"{mode}/{a}/tick{r['tick']}: actual focus envelope + EV")
                if r["comfort"] or not r["lens_allowed"] or not o["subject_visible"] or r["state"]!=1:
                    ck(not o["active"],f"{mode}/{a}/tick{r['tick']}: required physical restore")
        fmaps={a:{f["label"]:f for f in reports[a]["frames"]} for a in arms}
        for label in ("00-ready","01-rolling","02-rolling-later","03-comfort","04-comfort-restored","05-result","06-reset"):
            fs=[fmaps[a][label] for a in arms]
            imgs=[image(paths[a],label) for a in arms]
            ck(all(i.shape==imgs[0].shape for i in imgs),mode+"/"+label+": identical native dimensions")
            ck(all(invariant(f["row"])==invariant(fs[0]["row"]) for f in fs),mode+"/"+label+": exact frozen state/actual HUD")
            # Full pixels only reported, not used to pretend a transparent HUD
            # panel's background blur is a changed UI. Stock/negative noise is
            # measured independently, not subtracted away from raw evidence.
            pix=[float(np.mean(np.abs(imgs[0]-i))) for i in imgs[1:]]
            o=fs[2]["row"]["optics"]; regions=[]
            # Exact native HUD pixels only where actual source style is opaque,
            # excluding rounded/antialiased corners. Transparent panel pixels
            # legitimately include the changed 3D framebuffer underneath.
            ck(all(f["opaque_hud_regions"]==fs[0]["opaque_hud_regions"] for f in fs),mode+"/"+label+": actual opaque HUD region identity")
            for r in fs[0]["opaque_hud_regions"]:
                patches=[crop(i,r["rect"],fs[0]["viewport"]) for i in imgs]
                ck(all(p.shape==patches[0].shape and np.array_equal(p,patches[0]) for p in patches),mode+"/"+label+": exact opaque HUD native pixels")
            if o["active"]:
                tire=fs[2]["tire_regions"]
                for r in tire:
                    e=[edge(crop(i,r["rect"],fs[2]["viewport"])) for i in imgs]
                    if all(x is not None for x in e):regions.append({"kind":"subject","mesh":r["mesh"],"depth":r["depth"],"edge":e})
                near,far=o["estimated_limits"]
                for r in fs[2]["arena_mesh_regions"]:
                    d0,d1=r["depth"]
                    if not (d1<near or (far>0 and d0>far)) or any(overlap(r["rect"],q["rect"]) for q in tire):continue
                    # Source projection is sufficient to label candidate depth,
                    # not to assert an unoccluded depth-buffer pixel.
                    e=[edge(crop(i,r["rect"],fs[2]["viewport"])) for i in imgs]
                    if all(x is not None for x in e) and e[0]>.25:
                        regions.append({"kind":"candidate_out_of_focus_arena","mesh":r["mesh"],"depth":r["depth"],"edge":e})
            observations.append({"mode":mode,"frame":label,"actual_focus":o["active"],"whole_png_mean_abs_rgb_stock_negative_positive":pix,"actual_source_projected_candidate_depth_edge_measurements_stock_negative_positive":regions})
    report={"scope":"actual native ordinary mode route correctness; source-projected mesh ROI contrast only; no GPU depth-buffer occlusion guarantee, no automatic creative bokeh acceptance", "checks":checks,"observations":observations,"failed":sum(not c["ok"] for c in checks),"editorial_status":"REVIEW_REQUIRED; no bokeh claim if source depth ROIs absent or contrast change not distinguishable from stock-negative noise"}
    args.output.write_text(json.dumps(report,indent=2)+"\n")
    print("TRIAL PHYSICAL FOCUS NATIVE",len(checks)-report["failed"],"/",len(checks),report["editorial_status"])
    return bool(report["failed"])
if __name__=="__main__":raise SystemExit(main())
