Actual source item metadata is the committed JSON. The public source COG
URLs and byte/raw SHA-256 are in the asset manifest. With GDAL 3.10.3:
for band red, green, blue and SCL, extract exact public COG URI using
`gdalwarp -t_srs EPSG:4326 -te -10.283541666666667 52.162916666666667 -10.186458333333333 52.225972222222223 -ts 699 681 -r near -ot UInt16 /vsicurl/URL output.tif`
(SCL uses Byte and item asset key scl). Name outputs
`S2B_29UMT_20240519_0_L2A-{red,green,blue,SCL}.tif`. Set
GDAL_DISABLE_READDIR_ON_OPEN=EMPTY_DIR and CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.tif
if needed for efficient range requests. Then run the included
`prepare_dingle_macro.py` using Python with GDAL/NumPy. Compare original raw
source arrays and derived hashes to the committed manifest. The source TIFF
crop is a reproducibility input only, not a game asset. No cloud/shadow/
water or nodata replacement is permitted.
