#!/usr/bin/env python3
"""Independent source seam witness for default adjacent E2784/2785 tile fixture."""
from pathlib import Path
import argparse,hashlib,json
import numpy as np
from osgeo import gdal
from PIL import Image
gdal.UseExceptions()
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--cache',type=Path,required=True);ap.add_argument('--extension',type=Path,required=True);ap.add_argument('--out',type=Path,required=True);a=ap.parse_args()
 l=gdal.Open(str(a.cache/'swissimage-dop10_2022_2784-1189_0.1_2056.tif'))
 r=gdal.Open(str(a.cache/'swissimage-dop10_2022_2785-1189_0.1_2056.tif'))
 images={i:np.asarray(Image.open(a.extension/f'micro_{i}_38_photo.png').convert('RGB')) for i in [55,56,57]}
 # Exact pixel-area crop: local z800..960 is source image row800..2400.
 pairs=[(images[55][:,-1],l,9599),(images[56][:,0],l,9600),(images[56][:,399],l,9999),(images[56][:,400],r,0),(images[56][:,-1],r,1199),(images[57][:,0],r,1200)]
 samples=0
 for column,ds,sx in pairs:
  original=ds.ReadAsArray(sx,800,1,1600).transpose(1,2,0)[:,0]
  assert np.array_equal(column,original)
  samples+=column.size
 actual_photo_seam=np.abs(images[56][:,399].astype('int16')-images[56][:,400].astype('int16'))
 nearby=np.abs(images[56][:,398].astype('int16')-images[56][:,399].astype('int16'))
 # True native DTM file boundary x4040 in middle patch, independent 4-pixel source interpolation.
 left=gdal.Open(str(a.cache/'swissalti3d_2023_2784-1189_0.5_2056_5728.tif'))
 right=gdal.Open(str(a.cache/'swissalti3d_2023_2785-1189_0.5_2056_5728.tif'))
 # Native row centers at N1189919.75 and N1189920.25 surrounding vertex north.
 z0=160;rows=322
 a1=left.ReadAsArray(1999,z0-1,1,rows).astype('float64')[:,0]
 b1=right.ReadAsArray(0,z0-1,1,rows).astype('float64')[:,0]
 expected=((a1[:-1]+a1[1:]+b1[:-1]+b1[1:])/4-1000).astype('<f4')
 grid=np.fromfile(a.extension/'micro_56_38_dtm_50cm.bin',dtype='<f4').reshape(321,321)
 actual=grid[:,80]
 assert np.array_equal(actual,expected)
 result={'kind':'independent source data witness, not game screenshot','photo_exact_native_channel_samples':samples,'photo_columns_checked':len(pairs),'photo_source_file_boundary_raw_difference_rgb8_median':float(np.median(actual_photo_seam)),'photo_adjacent_internal_source_difference_rgb8_median':float(np.median(nearby)),'photo_source_file_boundary_raw_difference_rgb8_p95':float(np.quantile(actual_photo_seam,.95)),'dtm_exact_native_file_seam_posts_checked':int(actual.size),'dtm_native_file_seam_byte_identical':actual.tobytes()==expected.tobytes(),'dtm_native_file_seam_max_error_m':float(np.max(np.abs(actual-expected)))}
 a.out.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
if __name__=='__main__':main()
