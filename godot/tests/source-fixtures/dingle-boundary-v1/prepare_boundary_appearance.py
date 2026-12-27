#!/usr/bin/env python3
"""Rebind real local source contrast only on actual newly matching DSM cell interiors.
Outside those cells the old source pixel data is bit-exact. No source raw RGB albedo.
"""
import argparse,hashlib,importlib.util,json
from pathlib import Path
import numpy as np
from PIL import Image

def sha(f):return hashlib.sha256(Path(f).read_bytes()).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('--original-generator',type=Path,required=True);p.add_argument('--boundary',type=Path,required=True);p.add_argument('--dtm',type=Path,required=True);p.add_argument('--dsm',type=Path,required=True);p.add_argument('--ortho',type=Path,required=True);p.add_argument('--baseline',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();a.out.mkdir(exist_ok=True,parents=True)
 spec=importlib.util.spec_from_file_location('original',a.original_generator);mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
 manifest=json.loads(a.boundary.read_text());assert sha(a.boundary)=='5549c3d0a633586c56c80f0feeadebaa82ba3392ae072fa9729d4d8ec64b6e7d'; new=set(map(tuple,manifest['source_grid_cells_j_i']));assert len(new)==63 and not mod.FINE&new;prior=mod.FINE.copy();mod.FINE=prior|new
 full=np.zeros((3000,2000),np.float32);valid=np.zeros(full.shape,bool);match=np.zeros(full.shape,bool);prior_valid=np.zeros(full.shape,bool);supported=0
 for key,digest in mod.PHOTOS.items():
  e,n=map(int,key.split('_'));x=e-430000;y=600000-n-1000;f=a.ortho/(key+'.tif');raw=mod.rgb(f,e,n+1000,1.,digest);assert raw.shape==(1000,1000,3)
  terrain=mod.read_dtm(a.dtm/(key+'.tif'),key);ds=a.dsm/(key+'.tif');assert sha(ds)==mod.DSMS[key];dsm=np.asarray(Image.open(ds));assert dsm.shape==terrain.shape
  support=(terrain>-9999.).reshape(1000,2,1000,2).all((1,3))&np.any(raw>0,axis=2);supported+=int(support.sum())
  actual_match=mod.matched_surface_mask(e,n+1000,.5,2000,2000);eligible=mod.dsm_ground_eligible(terrain,dsm,actual_match).reshape(1000,2,1000,2).all((1,3));
  mod.FINE=prior;old_match=mod.matched_surface_mask(e,n+1000,.5,2000,2000);old_eligible=mod.dsm_ground_eligible(terrain,dsm,old_match).reshape(1000,2,1000,2).all((1,3));mod.FINE=prior|new
  full[y:y+1000,x:x+1000]=mod.lin(raw)@mod.Y;valid[y:y+1000,x:x+1000]=support&eligible;prior_valid[y:y+1000,x:x+1000]=support&old_eligible;match[y:y+1000,x:x+1000]=(actual_match&~old_match).reshape(1000,2,1000,2).all((1,3))
 assert int(prior_valid.sum())==1486028 and supported==1574673;assert not np.any(prior_valid&~valid)
 assert np.all((valid&~prior_valid)<=match)
 report,pixels=mod.encode(full,valid,1.,'boundary_candidate_fresh_work',a.out)
 assert sha(a.baseline)=='2ff29256abe4034ce868e1b9e91d9b539a0ecfce2e7ed15745d51a9c9e4f4813';old=np.array(Image.open(a.baseline).convert('LA'));assert old.shape==pixels.shape
 result=old.copy();result[match]=pixels[match];assert np.array_equal(result[~match],old[~match]);f=a.out/'observed_surface_detail_boundary_1m.png';Image.fromarray(result,'LA').save(f,optimize=True);(a.out/'boundary_candidate_fresh_work.png').unlink()
 m={'license':'Contains Irish Public Sector Data (Office of Public Works) licensed CC BY 4.0','source_capture':'2021-08-27 to 2021-11-24','crs':'EPSG:2157 OSGM15','actual_source_boundary_manifest_sha256':sha(a.boundary),'actual_original_baseline_png_sha256':sha(a.baseline),'actual_candidate_png_sha256':sha(f),'actual_candidate_raw_LA_sha256':hashlib.sha256(result.tobytes()).hexdigest(),'actual_candidate_png_bytes':f.stat().st_size,'actual_full_supported_area_m2':supported,'actual_baseline_eligible_area_m2':int(prior_valid.sum()),'actual_candidate_eligible_area_m2':int(valid.sum()),'actual_additional_eligible_area_m2':int((valid&~prior_valid).sum()),'actual_changed_pixels':int(np.any(result!=old,2).sum()),'actual_changed_pixels_outside_matching_DSM':int(np.any(result[~match]!=old[~match],1).sum()),'actual_matching_new_1m_interior_pixels':int(match.sum()),'actual_near_and_remote_20cm_textures_unchanged':True,'actual_confidence_report':report,'scope':'New exact verified native 1m source local contrast only where new actual same-owner DSM pure interior matches. Old local contrast outside measured match byte-preserved; near/remote original 20cm source maps unchanged; not photo albedo or invented material.'}
 (a.out/'observed-boundary-appearance-manifest.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps(m,indent=2))
if __name__=='__main__':main()
