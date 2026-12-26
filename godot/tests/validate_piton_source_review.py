#!/usr/bin/env python3
"""Verify actual native source grids and exact orthophoto registration."""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image,ImageDraw
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def luminance(a):return a[:,:,0]*.2126+a[:,:,1]*.7152+a[:,:,2]*.0722
def corr(a,b):return float(np.corrcoef(a.astype(np.float64).ravel(),b.astype(np.float64).ravel())[0,1])
def main():
    out=pathlib.Path(sys.argv[1]);assets=out/"assets";preview=out/"preview";originals=out/"originals"
    source=json.loads((assets/"SOURCES.json").read_text())
    native=json.loads((preview/"native-piton-source.json").read_text())
    assert len(source["areas"])==len(native["areas"])==4 and native["renderer"]=="forward_plus" and native["not_gameplay"]
    a_board=Image.new("RGB",(1280,2700),(21,28,34));a_draw=ImageDraw.Draw(a_board)
    a_draw.text((16,12),"PITON REAL SOURCE / raw IGN orthophoto versus actual native source mesh top view, north up",fill="white")
    a_draw.text((16,28),"© IGN / Licence Ouverte 2.0 / Source-only analogue, fictional Tire Chaos world unchanged",fill="white")
    r_board=Image.new("RGB",(1280,1590),(21,28,34));r_draw=ImageDraw.Draw(r_board)
    r_draw.text((16,12),"PITON REAL SOURCE / actual Godot photo-color terrain and measured neutral geometry, same oblique pose",fill="white")
    r_draw.text((16,28),"© IGN / Licence Ouverte 2.0 / Native software renderer, not gameplay / no exaggerated heights",fill="white")
    result=[]
    for i,(s,n) in enumerate(zip(source["areas"],native["areas"])):
        name=s["id"];assert name==n["id"]
        assert sha(originals/(name+"-MNT.tif"))==s["dem"]["source_response_sha256"]
        assert sha(originals/(name+"-BDORTHO.tif"))==s["photo"]["source_response_sha256"]
        assert sha(assets/name/"height.f32")==n["source_height_sha256"]==s["height_raw_sha256"]
        assert sha(assets/name/"orthophoto.png")==n["source_photo_sha256"]==s["photo_png_sha256"]
        assert s["actual_mesh_tris"]==n["stats"]["triangles"] and s["source_posts"]==n["stats"]["vertices"]
        assert n["stats"]["checked_posts"]==81 and n["stats"]["max_vertex_error_m"]<.002 and n["stats"]["max_uv_error"]<.00002
        raw=Image.open(assets/name/"orthophoto.png").convert("RGB")
        actual=Image.open(preview/(name+"-top-aligned.png")).convert("RGB")
        w,h=actual.size;square=round(h/1.04);x=(w-square)//2;y=(h-square)//2
        crop=actual.crop((x,y,x+square,y+square))
        a=np.asarray(raw.resize((square,square),Image.Resampling.LANCZOS)).astype(np.float32)
        b=np.asarray(crop).astype(np.float32)
        # Exclude exact half-cell perimeter and minor raster rasterization edge.
        margin=8;av=luminance(a)[margin:-margin,margin:-margin];bv=luminance(b)[margin:-margin,margin:-margin]
        correct=corr(av,bv);flips=[corr(av,np.flipud(bv)),corr(av,np.fliplr(bv)),corr(av,np.flipud(np.fliplr(bv)))]
        assert correct>.89 and correct>max(flips)+.05,(name,correct,flips)
        row={"id":name,"source_actual_relief_m":s["actual_relief_m"],"native_actual_triangles":n["stats"]["triangles"],"vertex_error_m":n["stats"]["max_vertex_error_m"],"native_source_photo_luma_correlation":correct,"wrong_orientation_correlations":flips,"source_photo_color_difference_mean_absolute_0_255":float(np.abs(a[margin:-margin,margin:-margin]-b[margin:-margin,margin:-margin]).mean()),"actual_top_frame_sha256":sha(preview/(name+"-top-aligned.png")),"actual_photo_oblique_sha256":sha(preview/(name+"-actual-photocolor.png")),"actual_geometry_oblique_sha256":sha(preview/(name+"-actual-relief.png"))}
        result.append(row)
        ay=50+i*660
        a_draw.text((10,ay+2),name+" / direct actual source",fill="white")
        a_draw.text((650,ay+2),"Actual native top frame / corr %.4f"%correct,fill="white")
        a_board.paste(raw.resize((640,640),Image.Resampling.LANCZOS),(0,ay+18));a_board.paste(crop.resize((640,640),Image.Resampling.LANCZOS),(640,ay+18))
        ry=52+i*380
        for j,suffix in enumerate(["actual-photocolor","actual-relief"]):
            im=Image.open(preview/(name+"-"+suffix+".png")).convert("RGB");im.thumbnail((640,360));r_board.paste(im,(j*640,ry+18))
        r_draw.text((10,ry+2),name+" / physical relief %.2fm"%s["actual_relief_m"],fill="white")
        r_draw.text((650,ry+2),str(n["stats"]["triangles"])+" actual source triangles / "+str(s["dem"]["source_step_m"])+"m grid",fill="white")
    a_board.save(preview/"piton-source-alignment-board.jpg",quality=92)
    r_board.save(preview/"piton-source-relief-board.jpg",quality=92)
    report={"native_4_areas_12_views":True,"areas":result,"source_manifest_sha256":sha(assets/"SOURCES.json"),"alignment_board_sha256":sha(preview/"piton-source-alignment-board.jpg"),"relief_board_sha256":sha(preview/"piton-source-relief-board.jpg"),"license":source["source"]["license"],"source_only":True}
    (preview/"piton-native-validation.json").write_text(json.dumps(report,indent=2))
    print("PITON REAL SURVEY SOURCE MATCH 4/4",json.dumps(report))
if __name__=="__main__":main()
