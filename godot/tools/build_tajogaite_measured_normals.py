#!/usr/bin/env python3
"""Georeferenced measured slope normals, not displacement or a rock-type map."""
from pathlib import Path
import hashlib,json,math,argparse
from osgeo import gdal
import numpy as np
from scipy.ndimage import minimum_filter
from PIL import Image
ap=argparse.ArgumentParser();ap.add_argument('source');ap.add_argument('output');args=ap.parse_args()
ROOT=Path(args.output);ROOT.mkdir(parents=True,exist_ok=True)
SOURCE=Path(args.source)
SOURCE_SHA='8d96fb8d9eeaba259081aca8da329fee622aba5debed0a727176d3ef1e9915f9'
BBOX=[218900.634,3168160.28,220077.704,3169091.611]
W,H=3924,3104
def sha(data):return hashlib.sha256(data).hexdigest()
assert hashlib.file_digest(SOURCE.open('rb'),'sha256').hexdigest()==SOURCE_SHA
gdal.UseExceptions()
ds=gdal.Open(str(SOURCE));gt=ds.GetGeoTransform()
grid=gdal.Warp('',ds,format='MEM',outputBounds=BBOX,width=W,height=H,resampleAlg='bilinear',dstNodata=-9999.,outputType=gdal.GDT_Float32)
hgt=grid.ReadAsArray().astype(np.float32)
# A valid resampled post requires a complete original 3x3 measured source
# neighborhood at every contributing original post, no extrapolated voids.
raw=ds.ReadAsArray()
valid=np.isfinite(raw)&(raw!=ds.GetRasterBand(1).GetNoDataValue())
eroded=minimum_filter(valid.astype(np.uint8),size=3,mode='constant',cval=0)
del raw,valid
ms=gdal.GetDriverByName('MEM').Create('',ds.RasterXSize,ds.RasterYSize,1,gdal.GDT_Byte)
ms.SetGeoTransform(gt);ms.SetProjection(ds.GetProjection());ms.GetRasterBand(1).WriteArray(eroded)
del eroded
m=gdal.Warp('',ms,format='MEM',outputBounds=BBOX,width=W,height=H,resampleAlg='bilinear',outputType=gdal.GDT_Float32).ReadAsArray()
good=(m>=1.-1e-6)&np.isfinite(hgt)&(hgt!=-9999.)
# A central derivative itself needs a complete measured surrounding stencil.
m_valid=minimum_filter(good.astype(np.uint8),size=3,mode='constant',cval=0).astype(bool)
dx=(BBOX[2]-BBOX[0])/W; dz=(BBOX[3]-BBOX[1])/H
# Grid columns grow east and rows grow south; world x grows west and z north.
# World normal = normalize((dh/deast, 1, dh/dsouth)), slopes in metres/metre.
sx=np.zeros_like(hgt);sz=np.zeros_like(hgt)
sx[:,1:-1]=(hgt[:,2:]-hgt[:,:-2])/(2*dx)
sz[1:-1,:]=(hgt[2:,:]-hgt[:-2,:])/(2*dz)
sx[~m_valid]=0.;sz[~m_valid]=0.
den=np.abs(sx)+1.+np.abs(sz)
ox=sx/den;oz=sz/den
rgb=np.empty((H,W,3),dtype=np.uint8)
rgb[:,:,0]=np.rint((ox*.5+.5)*255.).astype(np.uint8)
rgb[:,:,1]=np.rint((oz*.5+.5)*255.).astype(np.uint8)
rgb[:,:,2]=m_valid.astype(np.uint8)*255
# Quantized octahedral slope error against the exact floating derivative.
qx=rgb[:,:,0].astype(np.float32)/127.5-1.;qz=rgb[:,:,1].astype(np.float32)/127.5-1.
qy=1.-abs(qx)-abs(qz)
qd=np.sqrt(qx*qx+qy*qy+qz*qz)
den0=np.sqrt(sx*sx+1.+sz*sz)
dot=(sx*qx+qy+sz*qz)/(den0*qd)
err=np.degrees(np.arccos(np.clip(dot[m_valid],-1.,1.)))
tilt=np.degrees(np.arctan(np.sqrt(sx[m_valid]**2+sz[m_valid]**2)))
# Derivatives across exposed void margins are never encoded as eligible.
assert np.all(rgb[~m_valid,:2]==128) and np.all(rgb[~m_valid,2]==0)
out=ROOT/'tajogaite-measured-slope-normal.png';Image.fromarray(rgb,'RGB').save(out,compress_level=8)
raw_png=out.read_bytes(); chunks=[]
for i in range(0,len(raw_png),1200000):
 b=raw_png[i:i+1200000];n=f'measured_normal_{i//1200000:02}.bin';(ROOT/n).write_bytes(b);chunks.append(dict(file=n,bytes=len(b),sha256=sha(b)))
meta=dict(schema=1,source_dataset='OTDS.022026.4083.6',source_sha256=SOURCE_SHA,source_resolution_m=gt[1],license='CC BY 4.0',doi='10.5069/G9M61HHW',source_date='2024-07-18',source_crs='EPSG:4083',
 photo_bbox_epsg4083=BBOX,grid_shape=[W,H],grid_spacing_m=[dx,dz],projection='same exact PNOA 2024 orthophoto UV; +world x west, +world z north',description='Measured DSM central derivatives after bilinear .30m resample; complete original 3x3 neighborhood mask plus complete derivative stencil, no fill. Only normal, no displacement, no physical terrain change; not lithology.',oct_encoding='R/G octahedral world normal x/z, upward y reconstructed; B validity 255 or 0; invalid RG neutral',valid_posts=int(m_valid.sum()),invalid_posts=int(m_valid.size-m_valid.sum()),tilt_degrees_percentiles={str(k):float(np.percentile(tilt,k)) for k in (0,25,50,75,95,99,100)},quantization_error_degrees_percentiles={str(k):float(np.percentile(err,k)) for k in (0,50,95,99,100)},png_bytes=len(raw_png),png_sha256=sha(raw_png),chunks=chunks)
(ROOT/'manifest.json').write_text(json.dumps(meta,indent=2)+'\n');print(json.dumps(meta,indent=2))
# Diagnostic hillshade only, from decoded measured slope, never game imagery.
light=np.array([-.45,.79,.42]);light/=np.linalg.norm(light)
shade=np.clip((sx*light[0]+light[1]+sz*light[2])/den0,0.,1.)
vis=np.full((H,W,3),[18,20,22],dtype=np.uint8);v=np.rint((shade*.81+.14)*255).astype(np.uint8);vis[m_valid]=np.repeat(v[m_valid,None],3,axis=1)
Image.fromarray(vis).resize((1308,1035)).save(ROOT/'measured-normal-hillshade-source-only.jpg',quality=90)
