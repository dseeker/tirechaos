#!/usr/bin/env python3
"""Independent review of actual matched native Garage GUI/PBR rasters.
No aesthetic pass is inferred from metrics. A human review remains required.
"""
import hashlib,json,pathlib,re,sys
import numpy as np
from PIL import Image,ImageFilter,ImageDraw

ROOT=pathlib.Path(sys.argv[1])
ARMS={"stock":(False,False),"light":(True,False),"rubber":(False,True),"both":(True,True)}
IDS=["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car","suv","forklift","skid_steer","heavy_truck","tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
LABELS=["child_bike-true","child_bike-detail","child_bike-restored","luxury_car-true","luxury_car-detail","luxury_car-livery2-detail","ultra_mining_truck-true","ultra_mining_truck-detail"]
DETAILS=["child_bike-detail","luxury_car-detail","ultra_mining_truck-detail","luxury_car-livery2-detail"]
KINDS=["full","studio","background","restored"]
PROJECTION=["root_window_size","logical_content_scale_size","root_visible_rect","studio_rect","studio_viewport_size","projected_tire_bbox_studio","camera_position","camera_forward","camera_fov","mesh_size","model_scale","model_rotation","item","design","fitting","detail","size_label"]
CLASS_SOURCE=["id","design","gameplay_shader","source_art_v2","textures","all_uniforms","source_art_profile","compound_roughness","compound_albedo","mesh_size","model_scale","camera_position","camera_forward","camera_fov","detail_camera_position","detail_camera_forward"]
def require(ok,msg):
    if not ok: raise AssertionError(msg)
def read(p): return p.read_text(encoding="utf-8")
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def decode(arm,row,kind):
    info=row[kind];path=ROOT/arm/info["path"]
    require(path.parent==ROOT/arm and path.suffix==".png","exact PNG location")
    require(sha(path)==info["sha256"],"actual PNG byte hash")
    with Image.open(path) as im:
        im.load();require(im.format=="PNG" and list(im.size)==info["size"],"actual full PNG decode")
        require(list(im.size)==(row["root_window_size"] if kind=="full" else row["studio_viewport_size"]),"actual measured dimensions")
        return np.asarray(im.convert("RGBA"),dtype=np.float64)
def mask_for(subject,bg,row):
    # Subject diagnostic hides only the model. Restrict its actual pixel delta
    # to the projected mesh bounds, and later erode cross-arm overlap to avoid
    # silhouettes or adjacent cast shadows falsely counting as texture.
    m=np.max(np.abs(subject-bg),axis=2)>=4
    h,w=m.shape;box=row["projected_tire_bbox_studio"];x,y=box["position"];bw,bh=box["size"]
    crop=np.zeros_like(m);crop[max(0,int(y)):min(h,int(np.ceil(y+bh))),max(0,int(x)):min(w,int(np.ceil(x+bw)))]=True
    return m&crop
def erode(m): return np.array(Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.MinFilter(5)))>0
def rgb(x):return x[:,:,:3]/255.
def luma(x):return rgb(x)@np.array([.2126,.7152,.0722])
def highpass(v):
    blur=sum(np.roll(np.roll(v,dy,0),dx,1) for dy in (-1,0,1) for dx in (-1,0,1))/9.
    return v-blur
def metric(a,b,am,bm):
    both=erode(am&bm)
    require(int(both.sum())>=300,"adequate actual interior tire pixels")
    x=luma(a);y=luma(b);xr=x[both];yr=y[both]
    slope=float(np.cov(xr,yr,bias=True)[0,1]/max(np.var(xr),1e-8));offset=float(yr.mean()-slope*xr.mean())
    residual=yr-(slope*xr+offset)
    high=np.abs(highpass(y)[both]-slope*highpass(x)[both])
    ra=rgb(a)[both];rb=rgb(b)[both]
    ca=ra/np.maximum(np.sum(ra,axis=1)[:,None],.03);cb=rb/np.maximum(np.sum(rb,axis=1)[:,None],.03)
    return {"actual_interior_pixels":int(both.sum()),"actual_rgb_delta_ge_3_fraction":float(np.mean(np.max(np.abs(ra-rb),axis=1)>=3/255.)),"mean_abs_rgb_delta":float(np.mean(np.abs(ra-rb))),"a_mean_luma":float(xr.mean()),"b_mean_luma":float(yr.mean()),"a_std_luma":float(xr.std()),"b_std_luma":float(yr.std()),"affine_luma_slope":slope,"affine_luma_offset":offset,"non_affine_luma_residual_std":float(residual.std()),"brightness_normalized_highpass_delta":float(high.mean()),"a_highpass_std":float(highpass(x)[both].std()),"b_highpass_std":float(highpass(y)[both].std()),"mean_chromaticity_delta":float(np.mean(np.abs(ca-cb)))}
reports={};images={};masks={};metrics={"arms":{},"matched_material":{},"matched_light":{}}
for arm,(light,rubber) in ARMS.items():
    p=ROOT/arm;r=json.loads(read(p/"report.json"));reports[arm]=r
    require(r["arm"]==arm and r["actual_native_window"] and r["fixed_yaw_diagnostic"] and r["renderer"]=="forward_plus" and r["driver"]=="vulkan" and re.search("llvmpipe|lavapipe",r["adapter"],re.I),"actual native CPU Vulkan arm")
    require(r["cyclorama"]==light and r["rubber"]==rubber and r["failures"]==0 and r["checks"]>=500,"actual class/UI tests")
    require(read(p/"exit-status.txt").strip()=="0","actual arm exit")
    log=read(p/"godot.log");require(len(re.findall(r"^PASS ",log,re.M))==r["checks"] and re.findall(r"^GARAGE STUDIO NATIVE ART QA (\d+) assertions, (\d+) failures$",log,re.M)==[(str(r["checks"]),"0")],"actual assertion log")
    require(not re.search(r"^FAIL |SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error",log,re.M|re.I),"raw shader/fixture errors")
    require(r["save_before"]==r["save_after"] and r["settings_before"]==r["settings_after"],"no actual profile/settings change")
    require([c["id"] for c in r["classes"]]==IDS and r["classes"][0]["camera_forward"][1]<0<r["classes"][-1]["camera_forward"][1],"class-wide scale/pitch")
    for c in r["classes"]:
        require(c["source_art_v2"] and c["all_uniforms"]>=26 and c["model_scale"]==[1,1,1] and np.allclose(c["camera_position"],[0,1.65,7.25],atol=1e-6),"actual class source geometry")
        require(c["camera_fov"]==46 and c["gameplay_shader"]=="res://shaders/career_tire_preview.gdshader","fixed lens and untouched gameplay shader")
        require(c["shader"]==("res://shaders/career_tire_studio_rubber_source_review.gdshader" if rubber else c["gameplay_shader"]),"exact selected Studio material")
        for tex in ("scan_color","scan_normal","scan_arm","photo_residual","class_photo_residual","tread_atlas","side_atlas"):
            require(c["textures"][tex]["path"].startswith("res://") and min(c["textures"][tex]["size"])>16,"actual source texture identity")
    mid=r["classes"][IDS.index("luxury_car")]["livery_preview"];require(mid["design"]==2 and mid["textures"]["livery_masks"]["path"].startswith("res://"),"actual livery texture")
    require([row["label"] for row in r["rows"]]==LABELS and len(list(p.glob("*.png")))==32,"exact actual capture set")
    arm_metrics={}
    for row in r["rows"]:
        label=row["label"];d={k:decode(arm,row,k) for k in KINDS};images[arm,label]=d
        m=mask_for(d["studio"],d["background"],row);masks[arm,label]=m
        require(m.sum()>25,"actual visible model raster")
        drift=float(np.mean(np.abs(d["studio"]-d["restored"])))/255.
        require(drift<.02,"render restored after strictly separate no-model diagnostic")
        alpha=float(np.mean(d["background"][:,:,3]==255))
        if light:require(alpha>.995,"actual opaque cyclorama")
        arm_metrics[label]={"subject_mask_pixels":int(m.sum()),"restored_mean_delta":drift,"diagnostic_background_opaque_fraction":alpha,"diagnostic_background_mean_luma":float(luma(d["background"]).mean()),"actual_full_png":row["full"]["sha256"],"actual_studio_png":row["studio"]["sha256"]}
    metrics["arms"][arm]={"actual_checks":r["checks"],"actual_classes":len(r["classes"]),"frames":arm_metrics}
    # Identical true-scale framing after actual A restore.
    orig=r["rows"][0];rest=r["rows"][2]
    for k in PROJECTION:
        if k not in ("size_label","root_visible_rect"):require(orig[k]==rest[k],f"restored framing {k}")

stock=reports["stock"]
for arm in ("light","rubber","both"):
    r=reports[arm]
    require(r["adapter"]==stock["adapter"] and r["engine"]==stock["engine"],"matched actual renderer")
    for a,b in zip(stock["classes"],r["classes"]):
        for k in CLASS_SOURCE:require(a[k]==b[k],f"actual source/class geometry invariant {arm} {a['id']} {k}")
        if a["id"]=="luxury_car":
            for k in CLASS_SOURCE:
                if k not in ("detail_camera_position","detail_camera_forward"):require(a["livery_preview"][k]==b["livery_preview"][k],f"actual livery invariant {arm} {k}")
    for a,b in zip(stock["rows"],r["rows"]):
        for k in PROJECTION:require(a[k]==b[k],f"actual matched framing {arm} {a['label']} {k}")
visual_failures=[]
for a,b in (("stock","rubber"),("light","both")):
    pair={}
    for label in DETAILS:pair[label]=metric(images[a,label]["studio"],images[b,label]["studio"],masks[a,label],masks[b,label])
    # Detect texture/color/tread raster differences beyond a global brightness
    # transform. Thresholds merely reject visually inert source changes;
    # neither metric nor passing result establishes photorealism.
    actual_distinct=sum(v["actual_rgb_delta_ge_3_fraction"]>=.08 and v["brightness_normalized_highpass_delta"]>=.0007 and v["non_affine_luma_residual_std"]>=.0015 for k,v in pair.items() if "livery2" not in k)
    metrics["matched_material"][a+"-to-"+b]={"actual_distinct_stock_tire_classes":actual_distinct,"frames":pair}
    if actual_distinct<2:visual_failures.append(f"material visually inert or mere brightness in {a}-to-{b}")
for a,b in (("stock","light"),("rubber","both")):
    pair={}
    for label in DETAILS:
        d=metric(images[a,label]["studio"],images[b,label]["studio"],masks[a,label],masks[b,label])
        aa=images[a,label]["background"];bb=images[b,label]["background"];d["raw_diagnostic_background_mean_rgba_delta"]=float(np.mean(np.abs(aa-bb))/255.)
        pair[label]=d
    metrics["matched_light"][a+"-to-"+b]=pair
    if sum(v["actual_rgb_delta_ge_3_fraction"]>=.1 and v["raw_diagnostic_background_mean_rgba_delta"]>=.02 for k,v in pair.items() if "livery2" not in k)<2:visual_failures.append(f"actual light/cyclorama visually inert {a}-to-{b}")
metrics["technical_non_inert_pass"]=not visual_failures
metrics["visual_failures"]=visual_failures
metrics["aesthetic_acceptance"]=False
metrics["native_physical_gpu"]=False
metrics["note"]="Actual matched CPU Vulkan pixels; non-inert material/light differences only, aesthetic acceptance and user hardware remain separate."
(ROOT/"independent-studio-art-report.json").write_text(json.dumps(metrics,indent=2,sort_keys=True)+"\n")
# Contact board of exact rendered pixels, subject crops unretouched. Transparent
# native Studio rasters are composited onto a single explicitly labeled board
# background for inspection, not substituted for the actual full GUI frames.
w,h=440,350;gutter=15;head=64
board=Image.new("RGB",(4*w+5*gutter,head+len(DETAILS)*(h+gutter)+gutter),(16,23,31));draw=ImageDraw.Draw(board)
draw.text((gutter,10),"Garage actual native CPU Vulkan | stock / cyclorama / rubber / both | identical framing",fill="white")
for col,arm in enumerate(ARMS):
    x=gutter+col*(w+gutter);draw.text((x,34),arm.upper(),fill="white")
    for i,label in enumerate(DETAILS):
        y=head+i*(h+gutter);im=Image.fromarray(images[arm,label]["studio"].astype(np.uint8),"RGBA");im.thumbnail((w,h-24))
        board.paste(im,(x+(w-im.width)//2,y),im);draw.text((x,y+h-20),label,fill="white")
board.save(ROOT/"matched-studio-art-contact-board.png")
require(not visual_failures,"; ".join(visual_failures))
print("ACTUAL FOUR ARM STUDIO ART RASTER GATE PASS; aesthetic acceptance remains pending")
