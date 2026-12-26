"""Verify exact source role experiment bytes and physical road mask invariants."""
import hashlib,json,sys
from pathlib import Path
import numpy as np
from PIL import Image
project=Path(sys.argv[1]); original=project/'assets/swiss_last_light/road/road_landcover_10cm.png';source=project/'tools/source_data/swiss_cover_r4'; measured=source/'experimental_measured_cover_role_10cm.png'
manifest=json.loads((source/'SOURCES.json').read_text());sha=lambda data:hashlib.sha256(data).hexdigest()
assert sha(measured.read_bytes())==manifest['experimental_mask_sha256']=='d84d977eeee4424995e1787633917190a877524404b2c45508270f61565f1f77'
a=np.array(Image.open(original).convert('RGB'));b=np.array(Image.open(measured).convert('RGB'));assert a.shape==b.shape==(1600,1600,3)
assert sha(a.tobytes())=='ee23af0eec67667873cca1ce626f40028bd9364cf7031f1c92dc6eb91d3385cf';assert sha(b.tobytes())=='595da1b77ade5f095cc10bf0bfcc78f234918adf1441355adbf8ca7fde8db5ec'
assert np.array_equal(a[:,:,0],b[:,:,0]);road=a.argmax(2)==0;assert np.array_equal(road,b.argmax(2)==0) and np.array_equal(a[road],b[road]);assert np.array_equal(a.sum(2),b.sum(2));assert (a!=b).any()
assert sha((project/'assets/swiss_last_light/road/road_dtm_50cm.bin').read_bytes())=='2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c'
assert sha((project/'assets/swiss_last_light/road/road_source_layout.json').read_bytes())=='0fb41610bbcd2ee24f82c51ad37e43a17d74c792879b3e142d4c87ce876ff4bb'
manifest.update(native_source_raw_sha256=sha(b.tobytes()),exact_same_red_bytes=True,exact_same_road_dominant_pixels=True,exact_same_all_road_rgb=True,exact_same_per_pixel_total=True,changed_outside_road_pixels=int(np.any(a!=b,axis=2).sum()))
Path(sys.argv[2]).write_text(json.dumps(manifest,indent=2));print('Verified exact 2.56M road red bytes, road classification and all canonical physical source bytes, distinct visual role source.')
