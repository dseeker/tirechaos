#!/usr/bin/env python3
"""Build a registered Swiss summer orthophoto atlas for visual-only terrain macro detail.

System Python with GDAL/NumPy/Pillow. No access tokens, no streaming API used by game.
Input: official 2022 SWISSIMAGE 2m COGs, verified against STAC SHA-256 per tile.
Output: a pinned provenance manifest and compressed desktop/web atlases.
"""
import argparse
import concurrent.futures
import hashlib
import io
import json
from pathlib import Path
import time
import urllib.parse
import urllib.request

from osgeo import gdal
import numpy as np
from PIL import Image

gdal.UseExceptions()
CATALOG = "https://data.geo.admin.ch/api/stac/v1/collections/ch.swisstopo.swissimage-dop10"
SOURCE_TERMS = "https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices"
YEAR = 2022
BOUNDS = (2776000, 1185760, 2786240, 1196000)  # Existing Swiss true-scale DTM, e/s/e/n
ANCHOR = (2780960, 1190720)  # Existing world origin; +X east, +Z south
WORLD_MIN = (-4960, -5280)
SPAN_M = 10240
WGS_BBOX = (9.744, 46.796, 9.883, 46.892)
TILE_KEYS = {(x, y) for x in range(2776, 2787) for y in range(1185, 1196)}
UA = "Tire Chaos open-data terrain (source credit swisstopo)"
NATIVE_POST_M = 2
SOURCE_SIZE = 500

def sha256(b):
    return hashlib.sha256(b).hexdigest()

def request(url, timeout=60):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=timeout) as response:
                return response.read()
        except (OSError, ValueError):
            if attempt == 2:
                raise
            time.sleep(2**attempt)

def catalog():
    params = urllib.parse.urlencode({"bbox": ",".join(map(str, WGS_BBOX)), "datetime": f"{YEAR}-01-01T00:00:00Z/{YEAR}-12-31T23:59:59Z", "limit": 100})
    url = f"{CATALOG}/items?{params}"
    selected = {}
    while url:
        data = json.loads(request(url))
        for item in data["features"]:
            _, year, cell = item["id"].split("_")
            key = tuple(map(int, cell.split("-")))
            if key not in TILE_KEYS or int(year) != YEAR:
                continue
            asset = next((a for a in item["assets"].values() if float(a.get("gsd", -1)) == NATIVE_POST_M and int(a.get("proj:epsg", -1)) == 2056), None)
            assert asset is not None, item["id"]
            digest = asset["file:checksum"].lower()
            assert digest.startswith("1220") and len(digest) == 68
            assert key not in selected, key
            selected[key] = {"item_id": item["id"], "tile": list(key), "year": YEAR, "source_url": asset["href"], "stac_multihash": digest, "gsd_m": NATIVE_POST_M, "proj_epsg": 2056}
        url = next((link["href"] for link in data["links"] if link["rel"] == "next"), None)
    assert set(selected) == TILE_KEYS, sorted(TILE_KEYS - set(selected))
    return sorted(selected.values(), key=lambda row: row["tile"])

def read_tile(row):
    x, y = row["tile"]
    expected = row["stac_multihash"][4:]
    raw = request(row["source_url"])
    assert sha256(raw) == expected, row["item_id"]
    path = f"/vsimem/tc-swiss-photo-{x}-{y}.tif"
    gdal.FileFromMemBuffer(path, raw)
    try:
        raster = gdal.Open(path)
        assert raster.RasterCount == 3 and raster.RasterXSize == raster.RasterYSize == SOURCE_SIZE
        assert raster.GetGeoTransform() == (x * 1000., 2., 0., (y + 1) * 1000., 0., -2.), row["item_id"]
        assert raster.GetSpatialRef().GetAuthorityCode(None) == "2056"
        rgb = raster.ReadAsArray().transpose(1, 2, 0)
        assert rgb.dtype == np.uint8 and rgb.shape == (500, 500, 3)
        mask_valid = all(np.all(raster.GetRasterBand(k).GetMaskBand().ReadAsArray() == 255) for k in (1, 2, 3))
        raster = None
        row.update(source_bytes=len(raw), sha256_verified=expected, mask_all_valid=bool(mask_valid))
        return row, rgb
    finally:
        gdal.Unlink(path)

def thumbnail(mosaic, width, path):
    # 5120×5120 2m actual imagery. Extent-preserving average rather than
    # shift raster posts: image samples are area-centered (not DEM vertices).
    src = gdal.GetDriverByName("MEM").Create("", mosaic.shape[1], mosaic.shape[0], 3, gdal.GDT_Byte)
    src.SetGeoTransform((BOUNDS[0], 2., 0., BOUNDS[3], 0., -2.))
    for band in range(3):
        src.GetRasterBand(band + 1).WriteArray(mosaic[:, :, band])
    dst = gdal.Translate("", src, format="MEM", width=width, height=width, resampleAlg="average")
    a = dst.ReadAsArray().transpose(1, 2, 0)
    assert a.shape == (width, width, 3)
    Image.fromarray(a, "RGB").save(path, format="JPEG", quality=94 if width >= 2048 else 91, subsampling=0, optimize=True)
    raw = path.read_bytes()
    return {"file": path.name, "size": [width, width], "metres_per_pixel": SPAN_M / width, "sha256": sha256(raw), "bytes": len(raw), "rgb_mean": a.mean(axis=(0, 1)).tolist()}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--pinned-manifest", type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    items = json.loads(args.pinned_manifest.read_text())["source_tiles"] if args.pinned_manifest else catalog()
    assert {tuple(row["tile"]) for row in items} == TILE_KEYS and all(row["year"] == YEAR for row in items)
    full = np.empty((5500, 5500, 3), dtype=np.uint8)
    rows = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as executor:
        for index, (row, tile) in enumerate(executor.map(read_tile, items), start=1):
            x, y = row["tile"]
            i = (1195 - y) * 500
            j = (x - 2776) * 500
            full[i:i + 500, j:j + 500] = tile
            rows.append(row)
            if index % 20 == 0 or index == len(items):
                print(f"Verified {index}/{len(items)} official source tiles", flush=True)
    mosaic = full[:5120, :5120]
    assert mosaic.shape == (5120, 5120, 3)
    print("Source sample at exact anchor's local cell:", mosaic[2640, 2480].tolist(), flush=True)
    # Atlas RGB represents photographed summer appearance, not pure intrinsic
    # surface reflectance (already includes sun/shadows/structures).
    outputs = [thumbnail(mosaic, 2048, args.out / "swiss_photo_macro_2048.jpg"),
               thumbnail(mosaic, 1024, args.out / "swiss_photo_macro_1024.jpg")]
    manifest = {"dataset": "SWISSIMAGE digital orthophotomosaic 2022, 2m product", "attribution": "©swisstopo", "license_terms": SOURCE_TERMS, "catalog": CATALOG,
                "source_crs_epsg": 2056, "source_bounds_lv95": BOUNDS, "anchor_lv95": ANCHOR,
                "world_min_xz_m": WORLD_MIN, "world_span_xz_m": [SPAN_M, SPAN_M],
                "source_tile_count": len(rows), "source_bytes_total": sum(row["source_bytes"] for row in rows),
                "source_rgb_sha256": sha256(mosaic.tobytes()), "source_rgb_dimensions": [5120, 5120],
                "source_valid_masks_all": all(row["mask_all_valid"] for row in rows),
                "registration": "Northwest corner at west/north LV95 extent. U grows east; V grows south. Godot +X east/+Z south. Outer pixel bounds, no half-pixel translation. Photo raster is pixel area; DEM is point posts.",
                "photo_is_illumination_contaminated": True, "outputs": outputs, "source_tiles": rows}
    (args.out / "swiss_photo_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps({key: value for key, value in manifest.items() if key != "source_tiles"}, indent=2), flush=True)

if __name__ == "__main__":
    main()
