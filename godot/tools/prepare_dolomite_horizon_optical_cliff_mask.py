#!/usr/bin/env python3
"""Real source optical agreement mask, generic cliff analogue; NO geology.
Inputs are the exact registered official RGB/CIR pair and existing real
WorldCover/20m DEM. Maintains alpha unknown and dark-shadow exclusion.
All outputs isolated, no game source modification.
"""
import argparse,pathlib,hashlib,zlib,json
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt
a=argparse.ArgumentParser();a.add_argument("raw",type=pathlib.Path);a.add_argument("geographic_source",type=pathlib.Path);a.add_argument("out",type=pathlib.Path);args=a.parse_args()
p=args.raw;src=args.geographic_source;out=args.out;out.mkdir(parents=True,exist_ok=True)
hsh=lambda b:hashlib.sha256(b).hexdigest()
prov=json.loads((p/'source-provenance.json').read_text())
assert prov['bbox_25832']==[697539.5,5147745,703939.5,5154145] and prov['pixel_m']==6.25 and prov['world_extent_xz']==[0,0,6400,6400]
expected_rgb='26f091b3c515a15cedb081022c1e1769dcc6baf150d58cee2f06a629ae955d58';expected_cir='bdb89cb6e59fd61dbabda104d9e781c09a404f5a6e7a46c03f49dfe53c8cb63d'
assert hsh((p/'RGB.png').read_bytes())==expected_rgb and hsh((p/'CIR.png').read_bytes())==expected_cir
def load_rgba(role):
 im=Image.open(p/(role+'.png'));im.verify();im=Image.open(p/(role+'.png'));im.load();assert im.size==(1024,1024) and ('A' in im.getbands() or 'transparency' in im.info);return np.asarray(im.convert('RGBA'))
a=load_rgba('RGB');c=load_rgba('CIR');known=(a[:,:,3]==255)&(c[:,:,3]==255)
rgb=a[:,:,:3]/255.;cir=c[:,:,:3]/255.;lum=rgb@np.array([.2126,.7152,.0722]);red=(cir[:,:,0]-cir[:,:,1])/(cir[:,:,0]+cir[:,:,1]+.08)
Y,X=np.mgrid[0:1024,0:1024];wx=(X+.5)*6.25;wz=(Y+.5)*6.25;ring=(np.maximum(wx,wz)>4160)&(np.maximum(wx,wz)<6400);valid=known&ring
m=json.loads((src/'worldcover_2021.json').read_text());ra=[]
for f in m['output']:
 block=(src/f['file']).read_bytes();assert hsh(block)==f['encoded_sha256'];r=zlib.decompress(block);assert hsh(r)==f['raw_sha256'];ra.append(np.frombuffer(r,dtype=np.uint8).reshape(1000,1000,4))
i=np.floor((wx+40000)/80).astype(int);j=np.floor((wz+40000)/80).astype(int);land0=ra[0][j,i]/255.;land1=ra[1][j,i]/255.
qm=json.loads((src/'schlern_far_80m.json').read_text())['near_grid'];b=(src/qm['encoded_file']).read_bytes();assert hsh(b)==qm['encoded_sha256'];r=zlib.decompress(b);assert hsh(r)==qm['uncompressed_sha256']=='4859edd05352cc9a577a08532d8b54e4644d330fb1d1cc80f52c5a67198fb413';h=np.frombuffer(r,dtype='<u2').reshape(641,641).astype(float)*.1
dz,dx=np.gradient(h,20,20);slope=np.degrees(np.arctan(np.hypot(map_coordinates(dx,[320+wz/20,320+wx/20],order=1),map_coordinates(dz,[320+wz/20,320+wx/20],order=1))))
bare=valid&(lum>=.45)&((rgb.max(2)-rgb.min(2))<=.25)&(red<=.08)&(land1[:,:,0]>=.5)&(land1[:,:,1]<=.10)&(slope>=30)
veg=valid&(red>=.16)&(cir[:,:,0]>=.24)&(land0[:,:,0]+land0[:,:,1]>=.5)
assert not np.any(bare&veg) and not np.any(bare&(~known|(lum<.45)))
# Source contrast only inside known bright mapped-bare pixels with local
# masked support. Not calibrated reflectance and never a photograph albedo.
local_weight=gaussian_filter(bare.astype(np.float64),sigma=4.0,mode='constant',cval=0.)
average=gaussian_filter(np.where(bare,lum,0.),sigma=4.0,mode='constant',cval=0.)/np.maximum(local_weight,1e-8)
contrast=np.zeros_like(lum);good=bare&(local_weight>=.65)
contrast[good]=np.clip((lum[good]-average[good])*.20,-.065,.065)
def smoothstep(lo,hi,x):
 t=np.clip((x-lo)/(hi-lo),0.,1.);return t*t*(3.-2.*t)
# Feather strictly INSIDE confirmed class; no dilation into unclassified,
# shadow, missing source or neighbouring pilot boundaries.
edge=np.maximum(0.,distance_transform_edt(bare)*6.25-6.25)
pilot_edge=np.minimum.reduce([wx,wz,6400-wx,6400-wz,np.maximum(wx,wz)-4160])
rock=np.where(bare,smoothstep(0.,18.75,edge)*smoothstep(0.,100.,pilot_edge),0.)
R=np.rint(rock*255.).astype(np.uint8)
G=np.rint(np.clip(128.+contrast/.065*127.,1.,255.)).astype(np.uint8)
B=np.where(bare,np.rint(np.clip(slope/90.,0.,1.)*255.),0).astype(np.uint8)
A=np.where(valid,255,0).astype(np.uint8)
assert not np.any(R[~bare]) and not np.any(R[~valid]) and np.all(G[~good]==128) and np.all(B[~bare]==0)
assert np.all(R[lum<.45]==0) and np.all(G[~valid]==128) and np.all(B[~valid]==0)
rgba=np.stack([R,G,B,A],axis=-1);raw=rgba.tobytes();packed=zlib.compress(raw,9)
assert len(raw)==1024*1024*4 and np.isfinite(contrast).all() and len(packed)<1024*1024
(out/'southeast_optical_cliff_mask_rgba.bin').write_bytes(packed)
dec=(G.astype(float)-128.)/127.*.065
assert np.max(np.abs(dec-contrast))<=.065/254.+1e-12
report={'source':'Provincia Autonoma di Bolzano — Ufficio Pianificazione territoriale e cartografia, Orthophoto 2023 RGB/CIR; ESA WorldCover 2021 v200; existing TINITALY registered 20m source; generic authored CC0 cliff scan material analogue (NOT mapped geology)','source_ortho_license':'CC BY 4.0 https://creativecommons.org/licenses/by/4.0/','source_ortho_metadata':['https://data.civis.bz.it/it/dataset/ortofoto-2023','https://data.civis.bz.it/it/dataset/ortofoto-2023-cir'],'source_ortho_urls':[q['exact_url'] for q in prov['rgba_sources']],'source_rgb_sha256':expected_rgb,'source_cir_sha256':expected_cir,'source_rgb_bytes':2410443,'source_cir_bytes':2461526,'source_provenance_sha256':hsh((p/'source-provenance.json').read_bytes()),'worldcover_license':'CC BY 4.0 © ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium','worldcover_raw_sha256':[q['raw_sha256'] for q in m['output']],'worldcover_resolution_m':80,'dem_raw_sha256':qm['uncompressed_sha256'],'dem_spacing_m':20,'source_bbox_epsg25832':[697539.5,5147745,703939.5,5154145],'world_extent_xz':[0,0,6400,6400],'pixel_m':6.25,'width':1024,'height':1024,'photo_alpha_valid_policy':'both RGB/CIR source alpha exactly255; outside southeast exterior ring or missing/fractional alpha unchanged; no black pixel inference','encoded_file':'southeast_optical_cliff_mask_rgba.bin','encoded_sha256':hsh(packed),'encoded_bytes':len(packed),'raw_sha256':hsh(raw),'raw_bytes':len(raw),'channels':['R source confirmed bright bare+slope feathered confidence, 0 outside candidate','G bounded high-pass source intensity contrast signed around byte128, scale +/-0.065, NOT albedo','B actual interpolated measured-source slope deg/90, 0 outside candidate','A exact fully paired valid alpha inside exterior ring only, 0 elsewhere'],'bare_gate':'paired alpha, actual southeast exterior ring, RGB luminance>=.45, RGB chroma span<=.25, CIR red excess<=.08 (uncalibrated visual indicator), actual WorldCover bare_sparse>=.5 and snow_ice<=.10, actual registered20m gradient slope>=30deg','contrast_gate':'same bare only; masked 4px Gaussian local support>=.65; residual*0.20 bounded +/-0.065; not physical reflectance','feather':'strict interior source candidate distance minus one pixel, smoothstep0..18.75m; southeast extent and inner ring edge100m, no dilation','actual_outer_ring_pixels':int(ring.sum()),'actual_known_outer_pixels':int(valid.sum()),'actual_unknown_outer_pixels':int((~known&ring).sum()),'actual_bare_candidate_pixels':int(bare.sum()),'actual_nonzero_weight_pixels':int((R>0).sum()),'actual_vegetation_agreement_pixels_not_used':int(veg.sum()),'actual_dark_excluded_from_bare':int((valid&(lum<.45)).sum()),'actual_contrast_support_pixels':int(good.sum()),'actual_nonzero_weight_in_unknown_or_dark':int(np.sum((R>0)&(~valid|(lum<.45)))),'actual_contrast_unknown_nonzero_pixels':int(np.sum((G!=128)&~good)),'actual_contrast_quantization_max':float(np.max(np.abs(dec-contrast))),'geology':'rejected official geological class raster style mismatch; no geology input or mapped limestone claim; no artificial exposed-rock class beyond actual WorldCover/bright optical/slope evidence','limits':'2023 6.25m sampled WMS RGB/CIR, illumination-contaminated and not albedo; existing 2021 80m source fractions uncertain; measured 20m numeric slope not exact overhangs; no runtime geometry/physical target/score/collision change; southeast exterior pilot only'}
(out/'manifest.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k.startswith('actual_') or k in ('encoded_sha256','raw_sha256','encoded_bytes','raw_bytes')},indent=2))
