#!/usr/bin/env python3
"""Derive a small, confidence-weighted source chroma field; no albedo/lighting bake.
Requires GDAL, SciPy, NumPy and Pillow. Use cached exact window .npy files or
fetch COG windows. All input raw DNs are pinned against the checked-in source
manifest, so changed provider data fails closed. Never fill missing source data.
"""
import argparse
import hashlib
import json
from pathlib import Path
import warnings

import numpy as np
from scipy.ndimage import binary_dilation
from PIL import Image

LUMA = np.array([0.2126, 0.7152, 0.0722], dtype=np.float64)
SHAPE = (300, 301)
BOUNDS = (213470, 755010, 216480, 758010)
NORMAL_SCALE = 1.5


def sha(data):
    return hashlib.sha256(data).hexdigest()


def canonical_pixels(a, dtype):
    return np.ascontiguousarray(a.astype('uint8' if dtype == 'uint8' else '<u2', copy=False))


def read_window(o, role, cache):
    row = o['assets'][role]
    path = cache / f"{o['id']}-{role}.npy"
    if path.exists():
        x = canonical_pixels(np.load(path, allow_pickle=False), row['dtype'])
    else:
        from osgeo import gdal
        gdal.UseExceptions()
        gdal.SetConfigOption('GDAL_DISABLE_READDIR_ON_OPEN', 'EMPTY_DIR')
        gdal.SetConfigOption('GDAL_HTTP_CONNECTTIMEOUT', '50')
        gdal.SetConfigOption('GDAL_HTTP_TIMEOUT', '90')
        source = gdal.Open('/vsicurl/' + row['url'])
        channel = source.GetRasterBand(1)
        assert source.RasterXSize == (5490 if role == 'scl' else 10980), (o['id'], role)
        assert channel.GetNoDataValue() == 0, (o['id'], role)
        if role != 'scl':
            # Collection-1 carries actual COG tags. Do not double-apply the
            # offset on older harmonized providers or accept untagged COGs.
            assert abs(channel.GetScale()-0.0001) < 1e-12 and abs(channel.GetOffset()+0.1) < 1e-9, (o['id'], role)
        region = gdal.Warp('', source, format='MEM', dstSRS='EPSG:27700', outputBounds=BOUNDS,
                           xRes=10, yRes=10, resampleAlg='near')
        x = canonical_pixels(region.ReadAsArray(), row['dtype'])
    assert x.shape == SHAPE and sha(x.tobytes()) == row['crop_sha256'], (o['id'], role, 'exact crop differs')
    if not path.exists():
        np.save(path, x)
    return x


def build(sources_path, cache, out):
    source_bytes = sources_path.read_bytes()
    m = json.loads(source_bytes)
    assert m['schema'] == 1 and m['collection'] == 'sentinel-2-c1-l2a'
    assert m['source_dtm_sha256'] == '42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c'
    assert tuple(m['bng_pixel_edge_bounds']) == BOUNDS and m['size_wh'] == [301, 300]
    assert m['rgb_scale'] == 0.0001 and m['rgb_offset'] == -0.1 and len(m['observations']) == 5
    cache.mkdir(parents=True, exist_ok=True)
    out.mkdir(parents=True, exist_ok=True)
    valid, chroma, samples = [], [], []
    for o in m['observations']:
        scl = read_window(o, 'scl', cache)
        raw = np.stack([read_window(o, k, cache) for k in ('red', 'green', 'blue')], axis=2)
        rgb = raw.astype(np.float64) * m['rgb_scale'] + m['rgb_offset']
        luminance = rgb @ LUMA
        # Native 20m SCL pixels resampled by nearest only. Keep actual
        # land classes 4/5, and reject two 10m cells of cloud/shadow border.
        good_land = np.isin(scl, [4, 5])
        uncertain = np.isin(scl, [0, 1, 2, 3, 7, 8, 9, 10, 11])
        mask = good_land & ~binary_dilation(uncertain, iterations=2)
        mask &= np.all((rgb > 0.003) & (rgb < 0.5), axis=2) & (luminance > 0.015)
        ratios = np.divide(rgb, luminance[:, :, None], out=np.zeros_like(rgb), where=luminance[:, :, None] > 0.015)
        ratios[~mask] = np.nan
        valid.append(mask)
        chroma.append(ratios)
        counts = dict(zip(*np.unique(scl, return_counts=True)))
        samples.append({'id': o['id'], 'valid_pixels': int(mask.sum()), 'scl_counts': {str(k): int(v) for k,v in counts.items()}})
    count = np.stack(valid).sum(axis=0)
    measured = count > 0
    with warnings.catch_warnings():
        warnings.filterwarnings('ignore', message='All-NaN slice encountered')
        result = np.nanmedian(np.stack(chroma), axis=0)
    # Invalid pixels have zero confidence and encode zero RGB. No source
    # color extrapolation, no imagery copied across the actual survey bounds.
    result[~measured] = 1.0
    result /= (result @ LUMA)[:, :, None]
    assert float(result[measured].min()) > 0 and float(result[measured].max()) <= NORMAL_SCALE
    alpha = np.rint(np.minimum(count, 3) / 3 * 255).astype(np.uint8)
    rgba = np.zeros((*SHAPE, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.rint(result * alpha[:, :, None] / NORMAL_SCALE).astype(np.uint8)
    rgba[:, :, 3] = alpha
    assert not rgba[~measured].any() and np.all(rgba[measured, 3] > 0)
    rgb_decoded = rgba[measured, :3].astype(np.float64) * NORMAL_SCALE / rgba[measured, 3, None]
    max_quantization_error = float(np.abs(rgb_decoded - result[measured]).max())
    assert max_quantization_error <= NORMAL_SCALE / 85, max_quantization_error
    output = out / 'chroma_confidence.png'
    Image.fromarray(rgba).save(output, compress_level=9)
    assert sha(np.asarray(Image.open(output).convert('RGBA')).tobytes()) == sha(rgba.tobytes())
    e, n = m['launch_easting_northing']
    e0, n0, e1, n1 = BOUNDS
    hist = np.bincount(count.ravel().astype(int), minlength=6)
    manifest = {
        'schema': 1, 'source_dtm_sha256': m['source_dtm_sha256'], 'sources_sha256': sha(source_bytes),
        'image': output.name, 'pixel_sha256': sha(rgba.tobytes()), 'png_sha256': sha(output.read_bytes()),
        'size_wh': [301, 300], 'bng_pixel_edge_bounds': list(BOUNDS),
        'world_pixel_edge_bounds_xz': [e0-e-12., n-n1, e1-e-12., n-n0], 'native_rgb_spacing_m': 10,
        'native_scl_spacing_m': 20, 'reprojection': 'nearest to 10m EPSG:27700; no source detail invented',
        'conservative_mask': {'scl_valid_land': [4, 5], 'uncertain_buffer_cells': 2, 'rgb_exclusive_interval': [0.003, 0.5], 'luminance_min': 0.015},
        'pixel_count': int(count.size), 'valid_land_pixels': int(measured.sum()), 'at_least_two_observations': int((count >= 2).sum()),
        'observation_histogram': hist.tolist(), 'observations': samples,
        'encoding': 'RGBA8 linear data; RGB = chromaticity * quantized alpha / 1.5, A = min(valid observations,3)/3, round to uint8; invalid all-zero',
        'ratio_scale': NORMAL_SCALE, 'max_rgb_quantization_error': max_quantization_error,
        'usage_limit': 'Relative source RGB chromaticity only. Not absolute albedo, aerial photo, baked hillshade, texture normals or field-censused species; preserve original PBR luminance and independent CC0 material detail. No terrain, physics or save change.',
        'attribution': 'Contains modified Copernicus Sentinel data (2024). Source provider ESA Copernicus, Element84 Earth Search Collection-1.',
    }
    (out / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sources', type=Path, required=True)
    parser.add_argument('--cache', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    a = parser.parse_args()
    print(json.dumps(build(a.sources, a.cache, a.out), indent=2))


if __name__ == '__main__':
    main()
