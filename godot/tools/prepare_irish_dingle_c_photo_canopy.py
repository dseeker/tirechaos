#!/usr/bin/env python3
"""Actual CC0 source photo leaf multi-blade card atlas, source-only hybrid prototype.
Each leaf samples an original approved Foliage008 strip and original normal
with physically scaled affine rotation; no synthetic drawn leaf shape or tint.
"""
import argparse,json,hashlib,math,pathlib
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

RGBA_SHA="7f5c92523876f7c406dc4f7055598ca97bbe725c38816b1ae5f555f77fb7b623"
NORMAL_SHA="e385c7ee7629dc265c58e1c5dc49b925f35c9d2998b4783a18b43a140ccc5f74"
SOURCE_M_PER_PIXEL=.06/1024.
CARD_PIXEL_M=.00025
CARD_W=480
CARD_H=360
ATLAS=1024
COUNT=32
MARGIN_X=16
MARGIN_Y=76
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def linear(x):return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def srgb(x):return np.where(x<=.0031308,12.92*x,1.055*np.maximum(x,0.)**(1/2.4)-.055)
def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-8)
def source_leafs(rgba,norm,manifest):
    out=[]
    for row in manifest['source']['variants']:
        v=np.asarray(row['exact_uv_px'],float);x0=float(v[0,0]);x1=float(v[-1,0])
        lo_y=int(v[:,1].min())-3;hi_y=int(v[:,2].max())+5;lo_x=int(x0)-3;hi_x=int(x1)+5
        yy,xx=np.mgrid[lo_y:hi_y,lo_x:hi_x]
        lo=np.interp(xx,v[:,0],v[:,1]);hi=np.interp(xx,v[:,0],v[:,2])
        mask=(xx>=x0)&(xx<=x1)&(yy>=lo)&(yy<=hi)
        s=rgba[lo_y:hi_y,lo_x:hi_x].astype(np.float32)/255
        alpha=s[:,:,3]*mask
        rgb=linear(s[:,:,:3])*alpha[:,:,None]
        # Resize normal to source UV grid first only for sampling. Original
        # source resolution remains512, no new photometric detail invented.
        nv=norm[lo_y:hi_y,lo_x:hi_x]*alpha[:,:,None]
        out.append(dict(id=int(row['id']),alpha=alpha,rgb=rgb,normal=nv,root=np.array([x0-lo_x,(v[0,1]+v[0,2])*.5-lo_y]),bounds=np.array([[float(xx[mask].min()-lo_x),float(yy[mask].min()-lo_y)],[float(xx[mask].max()-lo_x),float(yy[mask].max()-lo_y)]]),opaque=int((alpha>=.5).sum())))
    return out
def render_card(leaves,variant):
    rng=np.random.default_rng(20270101+variant*104729)
    dst_a=np.zeros((CARD_H,CARD_W),np.float32);dst_rgb=np.zeros((CARD_H,CARD_W,3),np.float32);dst_n=np.zeros((CARD_H,CARD_W,3),np.float32)
    profiles=[]
    # Two distinct staggered layers per variant, roots spread across entire
    # metric strip width; no single fan center. Random layering deterministic.
    bins=np.concatenate([np.arange(COUNT//2),np.arange(COUNT//2)])
    rng.shuffle(bins)
    for index,slot in enumerate(bins):
        leaf=leaves[int(rng.integers(len(leaves)))]
        scale=float(rng.uniform(.83,1.52));factor=SOURCE_M_PER_PIXEL*scale/CARD_PIXEL_M
        lean=float(rng.uniform(-.48,.48));theta=-math.pi*.5+lean
        cs,sn=math.cos(theta),math.sin(theta);R=np.array([[cs,-sn],[sn,cs]],float)
        # Exact source bounding corners conservative under rotation.
        p0,p1=leaf['bounds'];corners=np.array([[p0[0],p0[1]],[p0[0],p1[1]],[p1[0],p0[1]],[p1[0],p1[1]]])
        trans=((corners-leaf['root'][None,:])@R.T)*factor
        ymin,xmin=trans[:,1].min(),trans[:,0].min();ymax,xmax=trans[:,1].max(),trans[:,0].max()
        # Real root bottom jitter under 3mm. Bound actual image within card;
        # no alpha clipped at an edge or made into enlarged generic blades.
        root_x=(float(slot)+float(rng.uniform(.12,.88)))/(COUNT//2)*CARD_W
        root_x=float(np.clip(root_x,2.-xmin,CARD_W-3.-xmax))
        min_root_y=max(2.-ymin,CARD_H-14.)
        max_root_y=min(CARD_H-3.-ymax,CARD_H-2.)
        if min_root_y>max_root_y:
            # Very long source leaf: reduce only this physically authored
            # random tilt, keep metric scale inside measured leaf range.
            root_y=float(max_root_y)
        else:root_y=float(rng.uniform(min_root_y,max_root_y))
        if root_y+ymin<0 or root_y+ymax>CARD_H-1:raise RuntimeError('source leaf would clip metric card')
        x0=max(0,int(math.floor(root_x+xmin))-2);x1=min(CARD_W,int(math.ceil(root_x+xmax))+3)
        y0=max(0,int(math.floor(root_y+ymin))-2);y1=min(CARD_H,int(math.ceil(root_y+ymax))+3)
        yy,xx=np.mgrid[y0:y1,x0:x1];coords=np.stack([xx-root_x,yy-root_y],axis=-1)@R/factor+leaf['root']
        co=[coords[:,:,1],coords[:,:,0]]
        alpha=ndi.map_coordinates(leaf['alpha'],co,order=1,mode='constant',cval=0,prefilter=False).astype(np.float32)
        rgb=np.stack([ndi.map_coordinates(leaf['rgb'][:,:,k],co,order=1,mode='constant',cval=0,prefilter=False) for k in range(3)],axis=-1).astype(np.float32)
        normal=np.stack([ndi.map_coordinates(leaf['normal'][:,:,k],co,order=1,mode='constant',cval=0,prefilter=False) for k in range(3)],axis=-1).astype(np.float32)
        # Rotate source tangent-space XY by the same orthonormal source UV
        # rotation. Preserve source normal Z and normalize only after alpha
        # composition. This prevents rotated leaves keeping old tangent axes.
        nx=normal[:,:,0].copy();ny=normal[:,:,1].copy()
        normal[:,:,0]=cs*nx-sn*ny;normal[:,:,1]=sn*nx+cs*ny
        aa=dst_a[y0:y1,x0:x1];rr=dst_rgb[y0:y1,x0:x1];nn=dst_n[y0:y1,x0:x1]
        one=1-alpha
        dst_rgb[y0:y1,x0:x1]=rgb+rr*one[:,:,None]
        dst_n[y0:y1,x0:x1]=normal+nn*one[:,:,None]
        dst_a[y0:y1,x0:x1]=alpha+aa*one
        profiles.append({'source_strip':leaf['id'],'scale':scale,'lean_rad':lean,'root_px':[root_x,root_y],'source_sample_opaque_pixels':int((alpha>=.5).sum()),'metric_projected_opaque_area_m2':float((alpha>=.5).sum())*CARD_PIXEL_M**2})
    rgb=srgb(dst_rgb/np.maximum(dst_a[:,:,None],1e-8))
    normal=unit(dst_n/np.maximum(dst_a[:,:,None],1e-8))
    # Preserve real source edge colors in transparent gutters for correct
    # mip filtering. Color is nearest existing source composite, alpha stays0.
    valid=dst_a>1e-5
    nearest=ndi.distance_transform_edt(~valid,return_distances=False,return_indices=True)
    rgb[~valid]=rgb[nearest[0][~valid],nearest[1][~valid]]
    normal[~valid]=normal[nearest[0][~valid],nearest[1][~valid]]
    color=np.concatenate([np.clip(rgb,0,1),dst_a[:,:,None]],axis=-1)
    color=np.rint(color*255).astype(np.uint8);normal=np.rint(np.clip(normal*.5+.5,0,1)*255).astype(np.uint8)
    opaque=(color[:,:,3]>=128)
    return color,normal,{'variant':variant,'photo_leaf_samples':len(profiles),'profiles':profiles,'opaque_pixels':int(opaque.sum()),'card_opaque_fraction':float(opaque.mean()),'card_effective_projected_opaque_area_m2':float(opaque.sum())*CARD_PIXEL_M**2,'sum_leaf_projected_opaque_area_m2':sum(q['metric_projected_opaque_area_m2'] for q in profiles),'opaque_rgb_median':np.median(color[opaque,:3],axis=0).tolist(),'normal_length_opaque_mean':float(np.linalg.norm(normal[opaque].astype(float)/255*2-1,axis=-1).mean()),'root_horizontal_span_m':(max(q['root_px'][0] for q in profiles)-min(q['root_px'][0] for q in profiles))*CARD_PIXEL_M,'source_strip_ids':sorted(set(q['source_strip'] for q in profiles))}
def main():
    parser=argparse.ArgumentParser();parser.add_argument('source_dir',type=pathlib.Path);parser.add_argument('out',type=pathlib.Path);args=parser.parse_args()
    src=args.source_dir;out=args.out;out.mkdir(parents=True,exist_ok=True)
    p=src/'foliage008-original-uv-rgba.png';n=src/'foliage008-original-uv-normal-512.png';manifest=json.loads((src/'SOURCE-MANIFEST.json').read_text())
    assert sha(p)==RGBA_SHA and sha(n)==NORMAL_SHA
    rgba=np.asarray(Image.open(p).convert("RGBA"));norm0=Image.open(n).convert("RGB")
    norm=unit(np.asarray(norm0.resize((1024,1024),Image.Resampling.BILINEAR),np.float32)/255*2-1)
    leaves=source_leafs(rgba,norm,manifest)
    color_atlas=np.zeros((ATLAS,ATLAS,4),np.uint8);normal_atlas=np.zeros((ATLAS,ATLAS,3),np.uint8);normal_atlas[:]=[127,127,255]
    reports=[]
    for variant in range(4):
        color,normal,rec=render_card(leaves,variant)
        x=(variant%2)*512+MARGIN_X;y=(variant//2)*512+MARGIN_Y
        # Extend only RGB/normal into transparent tile gutters. Keep each
        # individual source tile isolated, base alpha outside card stays0.
        tile_c=np.pad(color,((MARGIN_Y,MARGIN_Y),(MARGIN_X,MARGIN_X),(0,0)),mode='edge')
        tile_n=np.pad(normal,((MARGIN_Y,MARGIN_Y),(MARGIN_X,MARGIN_X),(0,0)),mode='edge')
        tile_c[:MARGIN_Y,:,3]=0;tile_c[-MARGIN_Y:,:,3]=0;tile_c[:,:MARGIN_X,3]=0;tile_c[:,-MARGIN_X:,3]=0
        yy=(variant//2)*512;xx=(variant%2)*512
        color_atlas[yy:yy+512,xx:xx+512]=tile_c;normal_atlas[yy:yy+512,xx:xx+512]=tile_n
        rec['atlas_uv_bounds']=[x/ATLAS,y/ATLAS,(x+CARD_W)/ATLAS,(y+CARD_H)/ATLAS];reports.append(rec)
    cp=out/'foliage008-hybrid-metric-cards-rgba.png';npth=out/'foliage008-hybrid-metric-cards-normal.png'
    Image.fromarray(color_atlas,'RGBA').save(cp,optimize=True);Image.fromarray(normal_atlas,'RGB').save(npth,optimize=True)
    source_mean=np.mean([q['opaque'] for q in leaves])*SOURCE_M_PER_PIXEL**2
    expected_scale2=(.83**2+.83*1.52+1.52**2)/3
    area=float(np.mean([q['card_effective_projected_opaque_area_m2'] for q in reports]))
    m={'source_asset':'ambientCG Foliage008 photometric-stereo CC0 https://ambientcg.com/view?id=Foliage008','source_license':'https://docs.ambientcg.com/license/','source_original_derived_RGBA_sha':RGBA_SHA,'source_original_derived_normal_sha':NORMAL_SHA,'source_manifest_sha':sha(src/'SOURCE-MANIFEST.json'),'source_metric_pixel_m':SOURCE_M_PER_PIXEL,'source_card_pixel_m':CARD_PIXEL_M,'card_width_m':CARD_W*CARD_PIXEL_M,'card_height_m':CARD_H*CARD_PIXEL_M,'atlas_size':[1024,1024],'card_photo_leaf_samples':COUNT,'actual_card_variants':reports,'derived_color_sha':sha(cp),'derived_normal_sha':sha(npth),'metric_projected_leaf_area_density_proxy':{'old_near':float(source_mean*expected_scale2*320),'old_mid':float(source_mean*expected_scale2*32),'hybrid_card_128_per_m2':area*128,'hybrid_near_plus_original_64_per_m2':area*128+float(source_mean*expected_scale2*64)},'scope':'Actual source alpha sample composition in metric image planes; projected opaque area proxy NOT botanical LAI, rendered GPU alpha/pixel area or visual quality. Original photo color/alpha sampled and normal XY rotated by exact source affine transform; no source palette tuning or synthetic leaf shape. No runtime, tread, image render or gameplay qualification.'}
    (out/'SOURCE-MANIFEST.json').write_text(json.dumps(m,indent=2)+'\n');print(json.dumps({k:v for k,v in m.items() if k!='actual_card_variants'}));print(json.dumps([{k:v for k,v in q.items() if k!='profiles'} for q in reports]))
if __name__=='__main__':main()

