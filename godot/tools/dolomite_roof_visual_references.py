#!/usr/bin/env python3
"""Raw official 2023 aerial overhead crops, independent of geometry capture."""
import hashlib,json,pathlib,sys,urllib.parse,urllib.request
out=pathlib.Path(sys.argv[1])/"reference"
out.mkdir(parents=True,exist_ok=True)
m=json.loads(pathlib.Path("godot/assets/elevation/dolomite_survey_settlement/schlern_buildings.json").read_text())
hashes={1006994:"8997e695b21fc6b1e254c0ccc96382e59654c9884b21adb7f4dbfd8b35adcbdd",1141438:"4d38c58891c7e3303093a2c2d159ee34237427acd27742b0ba280103275989db",1142484:"8e9a46581653a037dd6fde905038cfaa2ebc9f098b4cd67e303c8d8bc05be5fa",1151781:"443acab1669d0fe967d880790eda4d8cb6af231c247ab8a9d2917dc36566872c"}
rows=[]
for b in m["buildings"]:
    if b["id"] not in hashes: continue
    e=m["anchor_utm"][0]+b["center_xz"][0]-m["anchor_world_xz"][0]
    n=m["anchor_utm"][1]-b["center_xz"][1]+m["anchor_world_xz"][1]
    bbox=[e-28,n-28,e+28,n+28]
    p={"service":"WMS","version":"1.3.0","request":"GetMap","layers":"p_bz-Orthoimagery:Aerial-2023-RGB","styles":"","format":"image/jpeg","transparent":"false","crs":"EPSG:25832","bbox":",".join(f"{v:.4f}" for v in bbox),"width":280,"height":280}
    u="https://geoservices.buergernetz.bz.it/mapproxy/service?"+urllib.parse.urlencode(p)
    row={"id":b["id"],"bbox":bbox,"url":u,"pixel_size_m":.2,"source_native_resolution_m":.2,"source_date":2023,"world_center_xz":b["center_xz"],"footprint_world_xz":b["world_xz"],"expected_sha256_previous_fetch":hashes[b["id"]]}
    try:
        d=urllib.request.urlopen(u,timeout=45).read()
        if d[:2]!=b"\xff\xd8": raise ValueError("not JPEG")
        digest=hashlib.sha256(d).hexdigest()
        filename=f"{b['id']}-official-overhead.jpg"
        (out/filename).write_bytes(d)
        row.update(file=filename,sha256=digest,exact_prior_download=digest==hashes[b["id"]],byte_count=len(d))
    except Exception as exc:
        row["error"]=str(exc)
    rows.append(row)
    print(row["id"],row.get("sha256",row.get("error")))
manifest={"source":"Provincia Autonoma di Bolzano — Ufficio Pianificazione territoriale e cartografia, Ortofoto 2023","dataset":"https://data.civis.bz.it/it/dataset/ortofoto-2023","license":"CC BY 4.0","license_url":"https://creativecommons.org/licenses/by/4.0/","modification":"WMS 20cm/pixel aligned crop; no oblique façade or measured heights; captured in 2023 independently of dated 2.5m DSM","rows":rows}
(out/"references.json").write_text(json.dumps(manifest,indent=2)+"\n")
