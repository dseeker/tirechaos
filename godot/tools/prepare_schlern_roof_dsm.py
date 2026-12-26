#!/usr/bin/env python3
"""Extract bounded official Schlern 2.5 m DSM samples over mapped footprints.
Use system Python with GDAL and NumPy. No full regional DSM is bundled.
Default prints deterministic source/provenance and fit records to stdout;
optionally save JSON with --out. Source footprints/DTM are existing assets.
"""
import argparse, hashlib, json, math, sys, urllib.parse, urllib.request, zlib
from pathlib import Path
import numpy as np
from osgeo import gdal
gdal.UseExceptions()

BASE="https://geoservices9.civis.bz.it/geoserver/wcs?"
COVERAGE="p_bz-Elevation__DigitalElevationModel-2.5m"
METADATA="https://data.civis.bz.it/dataset/modello-digitale-della-superficie-dsm-25m"
LICENSE="https://creativecommons.org/publicdomain/zero/1.0/"
STEP=2.5
PROTECTED={1015228,1014958}

def sha(b): return hashlib.sha256(b).hexdigest()
def scalar(x): return float(x)
def geotiff_from_bytes(b):
    name="/vsimem/schlern_roof_dsm.tif"
    gdal.FileFromMemBuffer(name,b)
    ds=gdal.Open(name)
    if ds is None: raise ValueError("Invalid DSM raster")
    arr=ds.ReadAsArray().astype("<f4")
    transform=tuple(ds.GetGeoTransform())
    srs=ds.GetSpatialRef().GetAuthorityCode(None)
    nodata=ds.GetRasterBand(1).GetNoDataValue()
    ds=None;gdal.Unlink(name)
    return arr,transform,srs,nodata

def source_dtm(asset):
    m=json.loads((asset/"manifest.json").read_text())
    compressed=(asset/"schlern_lossless.bin").read_bytes()
    assert sha(compressed)==m["compressed_sha256"]
    raw=zlib.decompress(compressed);h,w=int(m["height"]),int(m["width"])
    pred=np.frombuffer(raw[:w*h*4],dtype="<i4").reshape(h,w)
    a=np.cumsum(np.cumsum(pred,axis=1,dtype=np.int64),axis=0,dtype=np.int64)
    a=(a.astype(np.float64)/100.).astype("<f4")
    exc=np.frombuffer(raw[w*h*4:],dtype="<u4").reshape(-1,2)
    a.view("<u4").ravel()[exc[:,0]]=exc[:,1]
    assert sha(a.tobytes())==m["original_float32_le_sha256"]
    t=tuple(m["geo_transform"])
    return a,t,m

def inside(poly,p):
    x,y=p;result=False
    for i,(ax,ay) in enumerate(poly):
        bx,by=poly[(i+1)%len(poly)]
        if (ay>y)!=(by>y):
            edge_x=(bx-ax)*(y-ay)/(by-ay)+ax
            if x<edge_x: result=not result
    return result

def edge_clearance(poly,p):
    p=np.asarray(p)
    best=float("inf")
    for a,b in zip(poly,np.roll(poly,-1,axis=0)):
        v=b-a;den=float(v@v)
        t=np.clip(float((p-a)@v)/max(den,1e-12),0.,1.)
        best=min(best,float(np.linalg.norm(p-(a+t*v))))
    return best

def pixel_center(transform,row,col):
    return transform[0]+(col+.5)*transform[1],transform[3]+(row+.5)*transform[5]

def source_index(t,e,n):
    c=(e-t[0])/t[1]-.5;r=(n-t[3])/t[5]-.5
    return r,c

def center_height(a,t,e,n):
    r,c=source_index(t,e,n)
    i,j=int(math.floor(r)),int(math.floor(c))
    fr,fc=r-i,c-j
    return float((1-fr)*((1-fc)*a[i,j]+fc*a[i,j+1])+fr*((1-fc)*a[i+1,j]+fc*a[i+1,j+1]))

def fits_axis(poly,samples,axis,ground):
    # Source DSM pixels are not individual visible roof vertices. Fit a
    # simple gable cross-section only when enough interior samples agree.
    across=np.array([-axis[1],axis[0]])
    pv=poly@across;mid=(pv.min()+pv.max())*.5;half=(pv.max()-pv.min())*.5
    if half<1.:return None
    xy=np.array([[x[0],x[1]] for x in samples])
    height=np.array([x[2]-ground for x in samples])
    u=(xy@across-mid)/half;template=1.-np.abs(u)
    if sum(u<-.08)<2 or sum(u>.08)<2 or np.ptp(template)<.35:return None
    a=np.column_stack((np.ones(len(u)),template))
    keep=np.ones(len(u),dtype=bool)
    for _ in range(3):
        if keep.sum()<6:return None
        fit=np.linalg.lstsq(a[keep],height[keep],rcond=None)[0]
        residual=height-a@fit
        cutoff=max(.65,2.75*float(np.median(np.abs(residual))))
        new=np.abs(residual)<=cutoff
        if np.array_equal(new,keep):break
        keep=new
    if keep.sum()<6 or keep.sum()/len(keep)<.80:return None
    fit=np.linalg.lstsq(a[keep],height[keep],rcond=None)[0]
    residual=height-a@fit
    eave,rise=map(float,fit)
    rmse=float(np.sqrt(np.mean(residual[keep]**2)))
    p90=float(np.quantile(np.abs(residual),.9))
    ss=float(np.sum((height[keep]-height[keep].mean())**2))
    r2=1.-float(np.sum(residual[keep]**2))/max(ss,1e-9)
    pitch=math.degrees(math.atan2(rise,half))
    if not (.45<=rise<=6.5 and 7.<=pitch<=60. and rmse<=.65 and p90<=1.1 and r2>=.45):return None
    return {"axis":[float(axis[0]),float(axis[1])],"eave_absolute_m":ground+eave,"rise_m":rise,"rmse_m":rmse,"p90_absolute_error_m":p90,"r2":r2,"pitch_degrees":pitch,"inliers":int(keep.sum()),"sample_span":float(np.ptp(template))}

def calibrated_height(record,poly,samples,ground):
    # A separate, weaker tier: do NOT infer axis or pitch from sparse DSM.
    # Hold the existing authored gable and estimate only a robust vertical
    # shift from actual interior surface residuals.
    if len(samples)<6:return None
    axis=np.array(record["ridge_axis"],dtype=float);axis/=np.linalg.norm(axis)
    across=np.array([-axis[1],axis[0]])
    coords=poly@across;mid=(coords.min()+coords.max())*.5;half=(coords.max()-coords.min())*.5
    if half<1.:return None
    high=max(record["vertex_absolute_elevation_m"])
    area=float(record["area_m2"])
    eave=max(2.9 if area<45. else float(np.clip(3.2+math.sqrt(area)*.13,3.8,6.6)),high-ground+2.4)
    rise=float(np.clip(math.sqrt(area)*.12,.85,3.5))
    xy=np.array([[x[0],x[1]] for x in samples])
    height=np.array([x[2]-ground for x in samples])
    template=np.clip(1.-np.abs((xy@across-mid)/half),0.,1.)
    residual=height-(eave+rise*template)
    shift=float(np.median(residual));p90=float(np.quantile(np.abs(residual-shift),.9))
    iqr=float(np.quantile(residual,.75)-np.quantile(residual,.25))
    if not (.25<=abs(shift)<=1.6 and p90<=1.0 and iqr<=.9 and ground+eave+shift>=high+1.85 and eave+shift<=12.):return None
    return {"mode":"authored_gable_height_calibration","axis":[float(axis[0]),float(axis[1])],"eave_absolute_m":ground+eave+shift,"rise_m":rise,"original_authored_eave_absolute_m":ground+eave,"median_shift_m":shift,"p90_absolute_error_m":p90,"residual_iqr_m":iqr,"samples":len(samples)}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--godot",type=Path,required=True)
    parser.add_argument("--out",type=Path)
    parser.add_argument("--source-dsm",type=Path,help="Previously downloaded exact WCS subset GeoTIFF")
    parser.add_argument("--raw-out",type=Path,help="Optional retain original raw DSM, if writable")
    args=parser.parse_args()
    base=args.godot/"assets/elevation"
    bpath=base/"dolomite_survey_settlement/schlern_buildings.json"
    braw=bpath.read_bytes();buildings=json.loads(braw)
    a,dt,dtm=source_dtm(base/"dolomite_survey")
    anchor_e,anchor_n=buildings["anchor_utm"];ox,oz=buildings["anchor_world_xz"]
    def utm(p):return (anchor_e+p[0]-ox,anchor_n-(p[1]-oz))
    polys={int(r["id"]):np.array([utm(p) for p in r["world_xz"]]) for r in buildings["buildings"]}
    allp=np.concatenate(list(polys.values()))
    # Exact original DTM pixel edge alignment with a 10m sample margin.
    xmin=dt[0]+math.floor((allp[:,0].min()-10-dt[0])/STEP)*STEP
    xmax=dt[0]+math.ceil((allp[:,0].max()+10-dt[0])/STEP)*STEP
    ymax=dt[3]-math.floor((dt[3]-(allp[:,1].max()+10))/STEP)*STEP
    ymin=dt[3]-math.ceil((dt[3]-(allp[:,1].min()-10))/STEP)*STEP
    query=urllib.parse.urlencode(dict(service="WCS",version="2.0.1",request="GetCoverage",coverageId=COVERAGE,format="image/tiff"))
    url=BASE+query+"&subset="+urllib.parse.quote(f"E({xmin:.2f},{xmax:.2f})")+"&subset="+urllib.parse.quote(f"N({ymin:.2f},{ymax:.2f})")
    if args.source_dsm:raw=args.source_dsm.read_bytes()
    else:
        with urllib.request.urlopen(url,timeout=120) as response:
            raw=response.read(32*1024*1024+1)
    if len(raw)>32*1024*1024:raise ValueError("DSM crop exceeds bounded 32 MiB")
    if args.raw_out:args.raw_out.write_bytes(raw)
    dsm,st,srs,nodata=geotiff_from_bytes(raw)
    assert srs=="25832" and st[1]==STEP and st[5]==-STEP
    org_e,org_n=pixel_center(st,0,0)
    rr,cc=source_index(dt,org_e,org_n)
    assert abs(rr-round(rr))<.0001 and abs(cc-round(cc))<.0001
    row0,col0=round(rr),round(cc)
    assert row0>=0 and col0>=0 and row0+dsm.shape[0]<=a.shape[0] and col0+dsm.shape[1]<=a.shape[1]
    print("DSM source",len(raw),"bytes",dsm.shape,"sha",sha(raw),file=sys.stderr)
    results={}
    for record in buildings["buildings"]:
        bid=int(record["id"]);poly=polys[bid]
        center_e,center_n=utm(record["center_xz"])
        ground=center_height(a,dt,center_e,center_n)
        # Work in local horizontal coordinates +E,-N = actual Godot X/Z.
        local=np.column_stack((poly[:,0]-center_e,center_n-poly[:,1]))
        rmin,cmin=source_index(st,float(poly[:,0].min()),float(poly[:,1].max()))
        rmax,cmax=source_index(st,float(poly[:,0].max()),float(poly[:,1].min()))
        rows=[];good=[];interior=0
        for ri in range(max(0,math.floor(rmin)-1),min(dsm.shape[0],math.ceil(rmax)+2)):
            for ci in range(max(0,math.floor(cmin)-1),min(dsm.shape[1],math.ceil(cmax)+2)):
                e,n=pixel_center(st,ri,ci)
                if not inside(poly,(e,n)):continue
                edge=edge_clearance(poly,(e,n))
                sv=float(dsm[ri,ci]);gv=float(a[row0+ri,col0+ci])
                if not math.isfinite(sv) or sv< -9000 or not math.isfinite(gv):continue
                delta=sv-gv
                rows.append([int(ri),int(ci),sv,gv,round(edge,5)])
                if edge>=.90:
                    interior+=1
                    if 1.2<=delta<=18.:
                        good.append([e-center_e,center_n-n,sv,gv])
        reason="insufficient interior/building returns"
        fit=None
        if bid in PROTECTED:reason="photo-led landmark/companion protected"
        elif len(good)>=8 and len(good)/max(1,interior)>=.75:
            original=np.array(record["ridge_axis"],dtype=float);original/=np.linalg.norm(original)
            options=[fits_axis(local,good,original,ground),fits_axis(local,good,np.array([-original[1],original[0]]),ground)]
            valid=[x for x in options if x is not None]
            reason="no confident simple gable fit"
            if valid:
                valid.sort(key=lambda x:x["rmse_m"])
                fit=valid[0]
                if options[0] is not None and options[0]["rmse_m"]<=fit["rmse_m"]+.10:fit=options[0]
                if fit["eave_absolute_m"]<max(record["vertex_absolute_elevation_m"])+1.85:
                    reason="fitted eave too low for reliable wall inference";fit=None
                elif fit["eave_absolute_m"]-ground>12.0:
                    reason="fitted eave exceeds conservative ordinary-hut range";fit=None
                else:
                    fit["mode"]="inferred_coarse_gable"
                    reason="confidence-filtered measured coarse roof interpretation"
        shape_rejection_reason=None if fit is not None else reason
        height_fit=None
        if bid not in PROTECTED and fit is None and len(good)>=6 and len(good)/max(1,interior)>=.75:
            height_fit=calibrated_height(record,local,good,ground)
            if height_fit is not None:
                reason="source-informed height calibration only; gable pitch/axis authored"
        results[str(bid)]={"id":bid,"center_ground_absolute_m":ground,"interior_samples":interior,"building_returns":len(good),"samples":rows,"fit":fit,"height_calibration":height_fit,"shape_rejection_reason":shape_rejection_reason,"reason":reason}
    report={"schema":1,"dsm":{"source_url":url,"metadata":METADATA,"license":"CC0 1.0","license_url":LICENSE,"coverage_id":COVERAGE,"source_sha256":sha(raw),"bytes":len(raw),"shape":list(dsm.shape),"geo_transform":list(st),"crs":srs,"nodata":nodata,"spacing_m":STEP,"dtm_aligned_row0":row0,"dtm_aligned_col0":col0},"dtm":{"source_sha256":dtm["source_sha256"],"original_float32_le_sha256":dtm["original_float32_le_sha256"],"geo_transform":list(dt)},"footprint_manifest_sha256":sha(braw),"source_count":len(results),"confidence_policy":"Coarse DSM 2.5m matched to exact DTM; >=8 valid building returns (delta1.2..18m) with center >=.90m inside original polygon, >=75% interior returns, both roof halves with >=2 points, cross-template span>=.35, >=80% robust inliers, fit rise .45..6.5m, pitch7..60deg, rmse<=.65m, p90<=1.1m, r2>=.45, eave above highest footprint ground by >=1.85m and <=12m above center. No measured claim for rejected records or protected photo-led structures. Roof interpretation inferred from coarse dated surface returns, not a surveyed mesh.","height_calibration_policy":"Separate height-only tier holds original authored roof shape/axis/rise. At least 6 valid returns and >=75% interior returns, robust median residual shift magnitude .25..1.6m, p90 residual <=1.0m, residual IQR<=.9m, eave above highest footprint ground >=1.85m and <=12m above center. No measured pitch claim.","fitted_count":sum(x["fit"] is not None for x in results.values()),"height_calibrated_count":sum(x["height_calibration"] is not None for x in results.values()),"buildings":results}
    out=json.dumps(report,indent=2,allow_nan=False)+"\n"
    if args.out:args.out.write_text(out)
    else:sys.stdout.write(out)
    print("DSM confident fits",report["fitted_count"],"height only",report["height_calibrated_count"],"of",len(results),file=sys.stderr)
if __name__=="__main__":main()
