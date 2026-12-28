#!/usr/bin/env python3
"""Source-only strict dated-valid taper and interior class confidence.
No color reconstruction, no interpolation across no-data, no geometry change.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt,minimum_filter
from PIL import Image
DATE_MANIFEST='12c7b5055a429128794fa1d6202201852d4e0386f24b79259e8c217597b92d6b'
CHROMA='c75860892ff1c89c951d4c960d010dce7ec0dd23a427d3200a92a76195a94fac'
CLASS='97abd5e2c637bb5ac1e3ad0bf621945d6518c66b8eb5e2639e18c4d3f4a0044e'
PALETTE='d3edb7354c09e7e579509cb12709ba623071aeca888360af487dcb9e9823b028'
QUALITY='30f1adc11c99be922cd7f840fecd3d07b1ee06a24e7178aa3552b6843d66c766'
RELATIVE='5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab'
KEYS={'summit':(4,1),'southwest_summit':(3,2),'western_ridge':(0,3),'uncovered':(7,7)}
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def distance(m,spacing=10.):return distance_transform_edt(np.pad(m,1,constant_values=False))[1:-1,1:-1]*spacing
def fade(d,start,width):
 t=np.clip((d-start)/width,0,1);return t*t*(3-2*t)
def all4(m):return m[:-1,:-1]&m[:-1,1:]&m[1:,:-1]&m[1:,1:]
def any4(m):return m[:-1,:-1]|m[:-1,1:]|m[1:,:-1]|m[1:,1:]
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('dated',type=Path);p.add_argument('palette',type=Path);p.add_argument('out',type=Path);p.add_argument('relative',type=Path);p.add_argument('quality',type=Path);a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 assert sha(a.dated/'april1-reference-manifest.json')==DATE_MANIFEST and sha(a.dated/'april1-local-chroma.png')==CHROMA and sha(a.dated/'april1-local-class.png')==CLASS and sha(a.palette/'palette-review-manifest.json')==PALETTE
 c=np.asarray(Image.open(a.dated/'april1-local-chroma.png').convert('RGBA'));cl=np.asarray(Image.open(a.dated/'april1-local-class.png').convert('L'));assert c.shape==(769,769,4) and cl.shape==(769,769)
 valid=c[:,:,3]==255;snow=valid&(cl==255);rock=valid&(cl==128);assert int(valid.sum())==509856 and np.array_equal(valid,snow|rock) and not np.any(c[~valid]) and not np.any(cl[~valid]);assert not np.any(snow&rock)
 # Distance weights are computed only in verified valid source. 15m inset
 # prevents a nonzero color jump at the first valid-cell boundary; 60m fade.
 # Interior class confidence fades before class changes, and mixed cells
 # remain usable for measured terrain material with neutral class prior.
 safety=np.rint(fade(distance(valid),15.,60.)*255.).astype('u1');sw=np.rint(fade(distance(snow),15.,35.)*255.).astype('u1');rw=np.rint(fade(distance(rock),15.,35.)*255.).astype('u1');sw=np.minimum(sw,safety);rw=np.minimum(rw,safety)
 packed=np.dstack((safety,sw,rw,valid.astype('u1')*255));assert not np.any(packed[~valid]);assert not np.any(sw[~snow]) and not np.any(rw[~rock])
 # Hard validity still gates all four actual posts, regardless of smooth weights.
 cell=all4(valid);same=all4(snow)|all4(rock);active=cell&any4(safety>0);full_interior=cell&all4(safety>0);class_snow_cell=any4(sw>0)&cell;class_rock_cell=any4(rw>0)&cell;assert not np.any(active&~cell) and not np.any(class_snow_cell&~all4(snow)) and not np.any(class_rock_cell&~all4(rock));assert not np.any((class_snow_cell|class_rock_cell)&~same)
 # Measure old and proposed gates on the real 5m review tile cell centers.
 # At the edge between valid and invalid cells, shared two valid posts must
 # have zero safety. This proves continuous original fallback at the exact
 # hard validity boundary without ever crossing it.
 h=cell[:,:-1]^cell[:,1:];v=cell[:-1,:]^cell[1:,:];assert not np.any(h&(safety[:-1,1:-1]>0)) and not np.any(h&(safety[1:,1:-1]>0));assert not np.any(v&(safety[1:-1,:-1]>0)) and not np.any(v&(safety[1:-1,1:]>0))
 report={'schema':'tire-chaos-everest-isolated-palette-taper-v1','dated_reference_sha256':DATE_MANIFEST,'prior_palette_sha256':PALETTE,'source_chroma_sha256':CHROMA,'source_class_sha256':CLASS,'source_safety':'strict original exact four-post valid; no invalid source used; mixed class neutral','date_source_valid_posts':int(valid.sum()),'date_source_all4_valid_cells':int(cell.sum()),'date_source_mixed_class_cells':int((cell&~same).sum()),'date_source_taper_active_cells':int(active.sum()),'date_source_all_four_positive_interior_cells':int(full_interior.sum()),'date_valid_guard_start_m':15.,'date_valid_taper_width_m':60.,'class_interior_start_m':15.,'class_interior_taper_width_m':35.,'shape_geometry_unchanged':True,'tiles':{}}
 assert sha(a.relative)==RELATIVE and sha(a.quality/'uncertainty-review-manifest.json')==QUALITY
 relative=np.load(a.relative);native_valid=relative['source_valid'];native_raw=relative['source_raw_m'];qm=json.loads((a.quality/'uncertainty-review-manifest.json').read_text());report['relative_sha256']=RELATIVE;report['quality_pack_sha256']=QUALITY;report['shape_masks']={}
 prev=json.loads((a.palette/'palette-review-manifest.json').read_text());ii=np.floor((np.arange(192)+.5)/2.).astype(int)
 for label,(kx,kz) in KEYS.items():
  path=a.palette/(label+'_shape.png');assert sha(path)==prev['files'][path.name]['sha256'];shape=np.asarray(Image.open(path).convert('RGBA'));old_eligible=all4(shape[:,:,3]>0)
  qpath=a.quality/(label+'.bin');assert sha(qpath)==qm['tiles'][label]['sha256'];qv=np.frombuffer(qpath.read_bytes(),dtype='u1',offset=193*193*5,count=193*193).reshape(193,193).astype(bool);section=np.s_[kz*192:kz*192+193,kx*192:kx*192+193];safe=minimum_filter((qv&native_valid[section]&np.isfinite(native_raw[section])).astype('u1'),size=13,mode='constant',cval=0)>0;assert int(safe.sum())==prev['tiles'][label]['qualified_shape_posts'] and not np.any(shape[~safe]);shape_hard=all4(safe);eligible=shape_hard&any4(shape[:,:,3]>0);assert not np.any(eligible&~shape_hard) and not np.any(old_eligible&~eligible)
  sh=shape[:,:,3];h=shape_hard[:,:-1]^shape_hard[:,1:];v=shape_hard[:-1,:]^shape_hard[1:,:];assert not np.any(h&(sh[:-1,1:-1]>0)) and not np.any(h&(sh[1:,1:-1]>0));assert not np.any(v&(sh[1:-1,:-1]>0)) and not np.any(v&(sh[1:-1,1:]>0))
  sp=a.out/(label+'_shape_valid.png');Image.fromarray(safe.astype('u1')*255).save(sp);report['shape_masks'][label]={'sha256':sha(sp),'bytes':sp.stat().st_size,'strict_valid_posts':int(safe.sum())}
  ix=kx*96+ii;iz=kz*96+ii;idx=np.ix_(iz,ix);old=old_eligible&cell[idx]&same[idx];new=eligible&active[idx];mixed=new&~same[idx];assert not np.any(new&~cell[idx]);assert not np.any(mixed&(class_snow_cell[idx]|class_rock_cell[idx]));report['tiles'][label]={'old_shape_all_four_positive_cells':int(old_eligible.sum()),'new_shape_strict_valid_any_positive_cells':int(eligible.sum()),'old_same_class_eligible_cells':int(old.sum()),'taper_eligible_cells':int(new.sum()),'new_neutral_mixed_class_cells':int(mixed.sum()),'old_cells_removed_near_invalid':int((old&~new).sum()),'new_cells_previously_omitted':int((new&~old).sum())}
  if label=='uncovered':assert not np.any(new)
 out=a.out/'dated-taper-mask.png';Image.fromarray(packed).save(out);report['mask_sha256']=sha(out);report['mask_bytes']=out.stat().st_size
 mp=a.out/'palette-taper-manifest.json';mp.write_text(json.dumps(report,indent=2,sort_keys=True)+'\n');print(json.dumps(report,indent=2));print('manifest SHA256',sha(mp))
if __name__=='__main__':main()
