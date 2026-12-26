#!/usr/bin/env python3
"""Rank actual Swiss DEM tiles by exact fan interpolation error, no synthesized heights."""
import argparse
import hashlib
import json
from pathlib import Path
import numpy as np
CHUNKS,CELLS,POSTS=16,64,1025
STRIDES=(8,4,2)
EXPECTED_SHA="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"

def perimeter(step,top,right,bottom,left):
    p=[(d,0) for d in range(0,step,1 if top else step)]
    p += [(step,d) for d in range(0,step,1 if right else step)]
    p += [(step-d,step) for d in range(0,step,1 if bottom else step)]
    p += [(0,step-d) for d in range(0,step,1 if left else step)]
    return np.array(p,dtype=int)

def stencil(step,edges):
    per=perimeter(step,*edges)
    verts=np.vstack([(step//2,step//2),per])
    targets=np.array([(x,z) for z in range(step+1) for x in range(step+1)])
    weights=np.zeros((len(targets),len(verts)),float)
    assigned=np.zeros(len(targets),bool)
    for i in range(len(per)):
        indices=[0,i+1,1+(i+1)%len(per)]
        a,b,c=verts[indices]
        uv=np.linalg.solve(np.stack([b-a,c-a],axis=1),(targets-a).T).T
        bary=np.column_stack([1-uv.sum(axis=1),uv])
        inside=np.min(bary,axis=1)>=-1e-10
        new=inside & ~assigned
        weights[np.ix_(new,indices)]=bary[new]
        assigned |= inside
    assert assigned.all() and np.allclose(weights.sum(axis=1),1.0)
    return verts,weights

def plans(step):
    cells=CELLS//step
    grouped={}
    for z in range(cells):
        for x in range(cells):
            edges=(z==0,x==cells-1,z==cells-1,x==0)
            grouped.setdefault(edges,[]).append((x*step,z*step))
    result=[]
    for edges,origins in grouped.items():
        o=np.array(origins,dtype=int);v,w=stencil(step,edges)
        targets=np.array([(x,z) for z in range(step+1) for x in range(step+1)])
        result.append((o[:,None,:]+v[None,:,:],o[:,None,:]+targets[None,:,:],w))
    return result

def reconstruct(tile,plan):
    out=np.empty((CELLS+1,CELLS+1),float);seen=np.zeros(out.shape,bool)
    for xy,target,w in plan:
        values=tile[xy[:,:,1],xy[:,:,0]]@w.T
        z,x=target[:,:,1],target[:,:,0]
        if seen[z,x].any():
            mask=seen[z,x];assert np.max(np.abs(out[z[mask],x[mask]]-values[mask]))<1e-9
        out[z,x]=values;seen[z,x]=True
    assert seen.all()
    assert np.max(np.abs(out[[0,-1],:]-tile[[0,-1],:]))<1e-9
    assert np.max(np.abs(out[:,[0,-1]]-tile[:,[0,-1]]))<1e-9
    return out

def slope(post):
    dz,dx=np.gradient(post,10.0)
    return np.degrees(np.arctan(np.hypot(dx,dz)))

def triangle_count(step):
    return 4*(CELLS//step)**2+4*(CELLS//step)*(step-1)

def summarize(rows,mapping):
    n=sum(row["post_count"] for row in rows)
    mse=sum(row["strides"][str(mapping[row["id"]])]["mse_m2"]*row["post_count"] for row in rows)/n
    slope_err=sum(row["strides"][str(mapping[row["id"]])]["mean_abs_slope_error_deg"]*row["post_count"] for row in rows)/n
    counts={str(s):sum(mapping[row["id"]]==s for row in rows) for s in STRIDES}
    return {"tile_counts_by_stride":counts,
            "triangle_count_whole_map":sum(triangle_count(mapping[row["id"]]) for row in rows),
            "rmse_m_all_tile_posts":float(np.sqrt(mse)),
            "mean_abs_slope_error_deg_all_tile_posts":slope_err,
            "worst_tile_max_post_error_m":max(row["strides"][str(mapping[row["id"]])]["max_m"] for row in rows)}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for k in ("posts","manifest","gdscript","source-manifest"):parser.add_argument("--"+k,type=Path,required=True)
    args=parser.parse_args();raw=args.posts.read_bytes();source=json.loads(args.source_manifest.read_text())
    assert hashlib.sha256(raw).hexdigest()==source["raw_post_sha256"]==EXPECTED_SHA
    a=np.frombuffer(raw,dtype="<f4").astype(float).reshape(POSTS,POSTS)
    p={s:plans(s) for s in STRIDES};rows=[]
    for z in range(CHUNKS):
        for x in range(CHUNKS):
            tile=a[z*CELLS:z*CELLS+65,x*CELLS:x*CELLS+65];actual_slope=slope(tile)
            row={"id":z*CHUNKS+x,"key":[x,z],"post_count":65*65,"source_max_slope_deg":float(actual_slope.max()),
                 "source_steep_45_fraction":float(np.mean(actual_slope>=45)),
                 "source_relief_m":float(tile.max()-tile.min()),"strides":{}}
            for step in STRIDES:
                approximate=reconstruct(tile,p[step]);err=np.abs(approximate-tile)
                row["strides"][str(step)]={"mse_m2":float(np.mean(err**2)),"mean_abs_m":float(np.mean(err)),
                  "p95_m":float(np.quantile(err,.95)),"max_m":float(np.max(err)),
                  "mean_abs_slope_error_deg":float(np.mean(np.abs(slope(approximate)-actual_slope)))}
            rows.append(row)
    def gain(row,before,after):return row["strides"][str(before)]["mse_m2"]-row["strides"][str(after)]["mse_m2"]
    ranked_native=sorted(rows,key=lambda row:(-gain(row,4,2),row["id"]))
    native2=sorted(row["id"] for row in ranked_native[:48])
    web4_or_2=sorted(rows,key=lambda row:(-gain(row,8,4),row["id"]))[:64]
    web2=sorted(row["id"] for row in sorted(web4_or_2,key=lambda row:(-gain(row,4,2),row["id"]))[:16])
    web4=sorted(row["id"] for row in web4_or_2 if row["id"] not in web2)
    mapping_native={r["id"]:2 if r["id"] in native2 else 4 for r in rows}
    mapping_web={r["id"]:2 if r["id"] in web2 else 4 if r["id"] in web4 else 8 for r in rows}
    profile={"native_fixed_stride4":summarize(rows,{r["id"]:4 for r in rows}),
             "native_adaptive":summarize(rows,mapping_native),
             "web_fixed_stride8":summarize(rows,{r["id"]:8 for r in rows}),
             "web_adaptive":summarize(rows,mapping_web)}
    result={"source":"Existing actual SwissALTI3D 2023 derived 10m posts; ©swisstopo","source_raw_sha256":EXPECTED_SHA,
            "source_post_spacing_m":10,"tile_extent_m":640,"all_map_tiles":256,"sampled_tile_posts_all":sum(r["post_count"] for r in rows),
            "source_note":"The 10m post array matches pre-existing SHA exactly, no height exaggeration or resampling added. Duplicate edge posts are included in per-tile metrics; edge error is zero.",
            "method":"Exact existing fan interpolation at every measured 10m source post, with identical 10m outer perimeters; select fixed counts by maximum post squared-error reduction.",
            "native_max_stride2_tiles":48,"web_max_stride2_tiles":16,"web_max_stride4_tiles":48,
            "native_stride2_ids":native2,"web_stride2_ids":web2,"web_stride4_ids":web4,"profiles":profile,"tiles":rows}
    args.manifest.write_text(json.dumps(result,indent=2)+"\n")
    args.gdscript.write_text('''extends RefCounted
## Reproducible source-error budget derived from authoritative 10m Swiss DEM.
## No meshes or simulation queries are modified here; the existing coarse
## triangle geometry uses genuine measured vertex posts and exact tile seams.
const NATIVE_STRIDE2:PackedInt32Array=%s
const WEB_STRIDE2:PackedInt32Array=%s
const WEB_STRIDE4:PackedInt32Array=%s

static func stride(key:Vector2i,baseline:int,enabled:bool)->int:
	if not enabled:return baseline
	if key.x<0 or key.x>=16 or key.y<0 or key.y>=16:return baseline
	var tile_id:=key.y*16+key.x
	if baseline==4:return 2 if tile_id in NATIVE_STRIDE2 else 4
	if baseline==8:
		if tile_id in WEB_STRIDE2:return 2
		if tile_id in WEB_STRIDE4:return 4
	return baseline

static func triangle_count(step:int)->int:
	return 4*(64/step)*(64/step)+4*(64/step)*(step-1)
'''%(native2,web2,web4))
    print(json.dumps(profile,indent=2))
    print("Native largest measured gain",[(r["key"],r["strides"]["4"]["max_m"],r["strides"]["2"]["max_m"],gain(r,4,2)) for r in ranked_native[:6]])

if __name__=="__main__":main()
