"""Reproducible mapped source bake. Requires GDAL CLI, numpy; no network."""
import argparse, hashlib, json, subprocess, tempfile, zlib
from pathlib import Path
import numpy as np
CLASSES=["Improved Grassland","Dry Grassland","Wet Grassland","Amenity Grassland","Hedgerows","Scrub","Treelines","Broadleaved Forest and Woodland","Coniferous Forest","Mixed Forest","Transitional Forest","Buildings","Ways","Other Artificial Surfaces","Rivers and Streams","Lakes and Ponds","Wet Heath","Dry Heath","Bracken","Cultivated Land","Bare Soil and Disturbed Ground","Exposed Rock and Sediments","Blanket Bog"]
# Authored PBR proxies: short/leafy/sparse/path proportions, not source colors.
WEIGHTS=[(1,0,0,0),(.88,.09,.03,0),(.28,.14,.56,.02),(.12,.86,.02,0),(.94,.05,.01,0),(.08,.84,.05,.03),(.13,.74,.1,.03),(.1,.82,.05,.03),(.13,.74,.1,.03),(.13,.7,.14,.03),(.1,.78,.09,.03),(.15,.55,.24,.06),(0,.12,.13,.75),(.04,.04,.05,.87),(.02,.08,.08,.82),(.04,.33,.18,.45),(.02,.25,.20,.53),(.12,.27,.54,.07),(.17,.13,.54,.16),(.12,.65,.16,.07),(.38,.09,.32,.21),(.03,.02,.15,.80),(.02,.04,.33,.61),(.04,.32,.46,.18)]
def sha(b):return hashlib.sha256(b).hexdigest()
def main():
 p=argparse.ArgumentParser();p.add_argument('dem',type=Path);p.add_argument('landcover',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
 a.output.mkdir(parents=True,exist_ok=True)
 with tempfile.TemporaryDirectory() as td:
  t=Path(td);xyz=t/'dem.xyz';tif=t/'classes.tif';raw=t/'classes.bin'
  subprocess.run(['gdal_translate','-of','XYZ',str(a.dem),str(xyz)],check=True)
  sql="SELECT CASE "+" ".join(f"WHEN LEVEL_2_VALUE='{name}' THEN {i}" for i,name in enumerate(CLASSES,1))+" ELSE 0 END AS class_id, geom FROM actual_landcover"
  subprocess.run(['gdal_rasterize','-sql',sql,'-dialect','SQLite','-a','class_id','-te','721000','708000','724000','711000','-tr','2','2','-ot','Byte','-of','GTiff','-init','0',str(a.landcover),str(tif)],check=True)
  subprocess.run(['gdal_translate','-of','ENVI',str(tif),str(raw)],check=True)
  xyz=np.loadtxt(xyz);assert xyz.shape==(10000,3)
  assert np.allclose(xyz[0,:2],[721015,710985])
  dem=xyz[:,2].astype('<f4');c=np.fromfile(raw,dtype=np.uint8).reshape(1500,1500);assert set(np.unique(c))==set(range(1,24))
  w=np.round(np.array(WEIGHTS)*255).astype(np.uint8)[c]
  # Deterministic representative within actual classified cells, not literal trees.
  sites=[]
  for step,ids,kind in [(6,[5,6],"hedge"),(20,[7,8,9,10,11],"tree"),(55,[21,22],"rock")]:
   for z in range(0,1500,step):
    for x in range(0,1500,step):
     block=c[z:z+step,x:x+step]; candidates=np.argwhere(np.isin(block,ids))
     if len(candidates)==0:continue
     q=candidates[np.argmin(np.sum((candidates-step*.5)**2,axis=1))]
     sites.append([int(x+q[1])*2-2701,int(z+q[0])*2-329,kind,int(block[tuple(q)])])
  payloads={'height.bin':dem.tobytes(),'classes.bin':c.tobytes(),'weights.bin':w.tobytes()}
  manifest={'version':1,'projection':'EPSG:2157','source_envelope_itm':[721000,708000,724000,711000],'source_world_min':[-2702,-330],'source_world_max':[298,2670],'play_min':[-2642,-270],'play_max':[238,2610],'world_origin_itm':[723702,710670],'elevation_datum_m':200,'dem_spacing_m':30,'class_spacing_m':2,'dem_size':100,'class_size':1500,'dem_min_m':float(dem.min()),'dem_max_m':float(dem.max()),'launch_itm':[723690,710670],'launch_bearing_deg':207.734516,'classes':CLASSES,'counts':np.bincount(c.ravel(),minlength=24).tolist(),'source_sha256':{'dem':sha(a.dem.read_bytes()),'landcover':sha(a.landcover.read_bytes())},'sites':sites,'files':{}}
  for name,data in payloads.items():
   packed=zlib.compress(data,9);(a.output/name).write_bytes(packed);manifest['files'][name]={'raw_size':len(data),'sha256':sha(packed),'raw_sha256':sha(data)}
  (a.output/'manifest.json').write_text(json.dumps(manifest,separators=(',',':'))+'\n')
  print('posts',len(dem),'class samples',c.size,'representative sites',len(sites),'bytes',sum((a.output/n).stat().st_size for n in payloads))
if __name__=='__main__':main()
