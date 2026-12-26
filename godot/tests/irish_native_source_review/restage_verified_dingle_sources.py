#!/usr/bin/env python3
"""Restage exact previously verified Dingle native source masks/visual grids.
Authenticated prior Actions artifact is the genuine source role dataset; raw
bare-earth DTM/DSM are still independently regenerated and exact hashed.
No remote high-resolution aerial range requests are necessary.
"""
import argparse,json,shutil
from pathlib import Path
from osgeo import gdal
import numpy as np
from prepare_irish_native_source import BASE,COP,SKY,TILES,COP_HASH,SKY_HASH,HEIGHT,sha,fetch,sample
def main():
 ap=argparse.ArgumentParser();ap.add_argument("--cache",type=Path,required=True);ap.add_argument("--out",type=Path,required=True);ap.add_argument("--artifact",type=Path,required=True);a=ap.parse_args();a.cache.mkdir(parents=True,exist_ok=True);a.out.mkdir(parents=True,exist_ok=True)
 pairs=[("source-manifest.json","manifest.json"),("source-roles.png","roles.png"),("collar-manifest.json","collar-manifest.json"),("visual_collar.bin","visual_collar.bin"),("art-palette-manifest.json","art-palette-manifest.json"),("near_field_variation.png","near_field_variation.png"),("medium_field_roles.png","medium_field_roles.png"),("ocean-context-manifest.json","ocean-context-manifest.json"),("ocean_source_mask.png","ocean_source_mask.png"),("ocean_context_dsm.bin","ocean_context_dsm.bin")]
 for src,dst in pairs:shutil.copyfile(a.artifact/src,a.out/dst)
 manifest=json.loads((a.out/"manifest.json").read_text())
 assert manifest["source_uuid"]=="3deeb826-8e48-44f9-a5a6-15ef603feb30"
 datasets={}
 for key,digest in TILES.items():
  p=a.cache/(key+".tif");fetch(BASE+"elevation_datasets/dtm_tiff/itm/osgm15/500/"+key+".tif",p,digest)
  d=gdal.Open(str(p));z=d.ReadAsArray();gt=d.GetGeoTransform();assert z.shape==(2000,2000) and gt[1]==.5 and gt[5]==-.5
  datasets[key]=(z,gt)
 z,gt=datasets["431000_598000"]
 nx=np.arange(431000,431320.001,.5);ny=np.arange(598600,598279.999,-.5);X,Y=np.meshgrid(nx,ny)
 near=sample(z,gt,X,Y).astype("<f4");assert near.min()>-100
 (near-HEIGHT).astype("<f4").tofile(a.out/"near.bin")
 assert sha(a.out/"near.bin")==manifest["near_sha256"]=="99905f2a68b3a22e38a002968a652e380487ed41576908b82741b392000d2172"
 p=a.cache/"copernicus.tif";fetch(COP,p,COP_HASH);c=gdal.Warp("",str(p),format="MEM",dstSRS="EPSG:2157",outputBounds=[425000,592000,438000,607000],xRes=30,yRes=30,resampleAlg="bilinear");co=c.ReadAsArray();cg=c.GetGeoTransform()
 xp,yp=np.meshgrid(np.arange(431020,431301,30),np.arange(598300,598581,30));offset=float(np.median(sample(co,cg,xp,yp)-sample(z,gt,xp,yp)));assert abs(offset-manifest["coarse_observed_offset_m"])<1e-8
 fx=np.arange(425000,438001,40);fy=np.arange(607000,591999,-40);XX,YY=np.meshgrid(fx,fy);far=sample(co,cg,XX,YY)-offset;far[:,:]=np.maximum(far,-2.)
 measured=np.zeros(far.shape,bool)
 for zz,gg in datasets.values():
  inside=(XX>=gg[0])&(XX<=gg[0]+1000)&(YY<=gg[3])&(YY>=gg[3]-1000)
  ss=sample(zz,gg,XX,YY);use=inside&(ss>-100)&(~measured);far[use]=ss[use];measured|=use
 edge=(XX>=431000)&(XX<=431320)&(YY<=598600)&(YY>=598280);far[edge]=sample(z,gt,XX,YY)[edge]
 (far-HEIGHT).astype("<f4").tofile(a.out/"far.bin")
 assert sha(a.out/"far.bin")==manifest["far_sha256"]=="4837a31d4606a89979f70785ce71d5f7f08ec939d8799d51876d219f107859e2"
 fetch(SKY,a.out/"kloppenheim_03_puresky_1k.hdr",SKY_HASH)
 assert sha(a.out/"roles.png")==manifest["role_mask_sha256"]
 collar=json.loads((a.out/"collar-manifest.json").read_text())
 ocean=json.loads((a.out/"ocean-context-manifest.json").read_text())
 assert sha(a.out/"visual_collar.bin")==collar["collar_sha256"]
 assert sha(a.out/"near_field_variation.png")=="12eacf7f80dea9073cc7bbb92b8d0b8c1b8f63cb19a9873040cdc35e22494f5d"
 assert sha(a.out/"medium_field_roles.png")=="261c86f067c486091329d29981201a204900748dc68127433b1b88418a47e487"
 assert sha(a.out/"ocean_context_dsm.bin")==ocean["actual_extended_dsm_sha256"]
 assert sha(a.out/"ocean_source_mask.png")==ocean["actual_classified_mask_sha256"]
 print(json.dumps({"actual_prior_artifact":{"id":17934706602,"run":52005506323,"digest":"622cac9145f9fe6ba497e51de6d6d7bb52d2a8cbb0ed50c217862956d78cacfb"},"actual_regenerated_near_sha256":sha(a.out/"near.bin"),"actual_regenerated_far_sha256":sha(a.out/"far.bin"),"actual_identity_verified_source_masks":{dst:sha(a.out/dst) for src,dst in pairs}},indent=2))
if __name__=="__main__":main()
