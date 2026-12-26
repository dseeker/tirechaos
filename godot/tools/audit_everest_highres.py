#!/usr/bin/env python3
"""Read-only georeferenced source audit. No game terrain generation, no inferred survey data.
Requires GDAL Python bindings and numpy (Debian: /usr/bin/python3).
Example: /usr/bin/python3 tools/audit_everest_highres.py downloaded.tif --source nasa-ils-2016
"""
import argparse
import hashlib
import json
from pathlib import Path
import numpy as np
from osgeo import gdal, osr

SOURCES = {
    'nasa-ils-2016': ('10.5067/DARPX4AR2OYO', 2, 'WGS84 ellipsoid G1762; official guide'),
    'pleiades-khumbu-2017': ('10.5281/zenodo.6979691', 4, 'WGS84 vertical reference to confirm from GeoTIFF/producer'),
    'synthetic-qa': ('TEST ONLY; NOT SURVEYED', 4, 'synthetic test datum; not for game'),
}

def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()

def audit(path, source, manifest):
    doi, spacing, vertical = SOURCES[source]
    ds = gdal.Open(str(path))
    if ds is None or ds.RasterCount != 1:
        raise ValueError('Expected one GeoTIFF elevation band')
    srs = ds.GetSpatialRef()
    expected = osr.SpatialReference(); expected.ImportFromEPSG(32645)
    if not srs or not srs.IsSame(expected):
        raise ValueError('Expected exact WGS84 UTM zone 45N (EPSG:32645), not a geographic or resampled layer')
    gt = ds.GetGeoTransform()
    if not np.allclose([gt[1], gt[2], gt[4], gt[5]], [spacing, 0, 0, -spacing], atol=0.001):
        raise ValueError(f'Native {spacing}m orthogonal source posts required; geotransform={gt}')
    src = osr.SpatialReference(); src.ImportFromEPSG(4326); src.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    srs.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
    tx = osr.CoordinateTransformation(src,srs)
    lat, lon = manifest['center_lat_lon']; mx,mz = manifest['meters_per_degree_lon_lat']; ox,oz=manifest['origin_m']; wx,wz=manifest['extent_m']
    # Audit exactly the existing game frame, NOT a new anchor or stretched map.
    corners = np.array(tx.TransformPoints([(lon+x/mx,lat-z/mz) for x,z in [(ox,oz),(ox+wx,oz),(ox,oz+wz),(ox+wx,oz+wz)]]))[:, :2]
    # Bounded source window; GDAL transform already accounts for GeoTIFF point/area registration.
    left = max(0, int(np.floor((corners[:,0].min()-gt[0])/spacing))-1)
    right = min(ds.RasterXSize, int(np.ceil((corners[:,0].max()-gt[0])/spacing))+1)
    top = max(0, int(np.floor((gt[3]-corners[:,1].max())/spacing))-1)
    bottom = min(ds.RasterYSize, int(np.ceil((gt[3]-corners[:,1].min())/spacing))+1)
    if right <= left or bottom <= top:
        raise ValueError('No overlap with game footprint')
    band=ds.GetRasterBand(1); nodata=band.GetNoDataValue()
    arr=band.ReadAsArray(left,top,right-left,bottom-top).astype(np.float32)
    valid=np.isfinite(arr)&(arr>=0)&(arr<12000)
    if nodata is not None: valid &= arr != nodata
    valid &= band.GetMaskBand().ReadAsArray(left,top,right-left,bottom-top)!=0
    if not valid.any(): raise ValueError('All values in source window are nodata/out of plausible range')
    # Sample the original 257x257 world posts: mask is conservative (four bilinear neighbours required).
    xs=np.linspace(ox,ox+wx,manifest['dimensions'][0]); zs=np.linspace(oz,oz+wz,manifest['dimensions'][1]);xx,zz=np.meshgrid(xs,zs)
    xy=np.array(tx.TransformPoints(list(zip((lon+xx.ravel()/mx).tolist(),(lat-zz.ravel()/mz).tolist()))))[:, :2]
    fc=(xy[:,0]-gt[0])/spacing-0.5-left;fr=(gt[3]-xy[:,1])/spacing-0.5-top
    c=np.floor(fc).astype(int);r=np.floor(fr).astype(int)
    covered=np.zeros(c.size,dtype=bool);inside=(r>=0)&(c>=0)&(r+1<arr.shape[0])&(c+1<arr.shape[1]);i=np.where(inside)[0]
    covered[i]=valid[r[i],c[i]]&valid[r[i]+1,c[i]]&valid[r[i],c[i]+1]&valid[r[i]+1,c[i]+1]
    cov=covered.reshape(xx.shape); values=arr[valid]
    # Real adjacent source-post gradients, excluding nodata edges, no fabricated relief.
    grad_x=np.abs(np.diff(arr,axis=1))[valid[:,1:]&valid[:,:-1]]/spacing
    grad_z=np.abs(np.diff(arr,axis=0))[valid[1:,:]&valid[:-1,:]]/spacing
    grad=np.concatenate([grad_x,grad_z]); percent=lambda a:float(np.mean(a)*100)
    # Bounding box coverage and valid pixels are not proof of quality, exact vertical datum or permission.
    result={'dataset_doi':doi,'source_name':source,'sha256':sha256(path),'file_size_bytes':path.stat().st_size,
      'source_crs_epsg':32645,'source_spacing_m':spacing,'source_vertical_reference':vertical,
      'current_game_vertical_reference':'EGM2008 geoid; no automatic ellipsoid-to-geoid correction applied',
      'raster_registration':ds.GetMetadataItem('AREA_OR_POINT'),'geotransform':list(gt),'raster_shape':[ds.RasterYSize,ds.RasterXSize],
      'source_nodata':str(nodata),'source_window_pixels':[left,top,right-left,bottom-top],
      'source_window_valid_percent':percent(valid),'game_original_posts_valid_percent':percent(cov),
      'game_summit_original_post_valid': bool(cov[manifest['summit_cell'][1],manifest['summit_cell'][0]]),
      'game_quadrant_valid_percent':[percent(q) for row in np.array_split(cov,2,axis=0) for q in np.array_split(row,2,axis=1)],
      'source_height_min_max_m_in_unconverted_datum':[float(values.min()),float(values.max())],
      'native_adjacent_abs_slope_percentiles':np.percentile(grad,[50,90,99]).tolist() if grad.size else [],
      'release_ready':False,'reason':'Coverage diagnostic only: inspect stereo voids/outliers and coregistration; establish EGM2008 correction; preserve GLO30 physical authority until separate real mesh and route verification.'}
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('source_file',type=Path);p.add_argument('--source',required=True,choices=SOURCES);p.add_argument('--output',type=Path)
    a=p.parse_args(); mf=Path(__file__).resolve().parents[1]/'assets/elevation/everest/everest_manifest.json';result=audit(a.source_file,a.source,json.loads(mf.read_text())); out=json.dumps(result,indent=2,allow_nan=False);print(out)
    if a.output: a.output.write_text(out+'\n')

if __name__=='__main__':main()
