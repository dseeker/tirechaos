#!/usr/bin/env python3
"""Compact real source forest impostors (CPU raster validated in memory).

Rasterize existing licensed converted mature LOD2 glTF triangles with their
original base texture, vertex colors, baseColorFactor, alpha mask, and real
normal map. Preserve object-space source normals rather than baking a fake
sun into the color. Output mip-safe albedo/alpha and object normals.
Raster functions exercised against pinned sources in read-only cloud memory; disk-writing entrypoint remains to be reproduced in a writable checkout.
Do not promote before import, placement and visual gates in docs/SWISS-SOURCE-FOREST-LOOKDEV-DRAFT.md.
"""
from pathlib import Path
import argparse, struct, json, io, hashlib, math
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
ROOT=Path(__file__).resolve().parents[1]
SPECIES={
    'spruce':('mature_spruce/alpine_spruce_lod2.glb','mature_spruce/SOURCES.json',(0.88,0.90,0.84),0.43),
    'pine':('upland_mature/scots-pine/scots-pine_lod2.glb','upland_mature/scots-pine/SOURCES.json',(0.90,0.89,0.82),0.42),
}
AZIMUTHS=list(range(0,360,45))
ELEVATIONS=[0,28,55,78]
TILE_W,TILE_H=96,192
SS=2
DTYPES={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1',5122:'<i2',5120:'i1'}
DIMS={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}

def normal(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-8)
def linear(v):return np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
def srgb(v):
    v=np.clip(v,0,1)
    return np.where(v<=.0031308,12.92*v,1.055*v**(1/2.4)-.055)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def source(path,tint,cutoff):
    raw=path.read_bytes()
    length,kind=struct.unpack_from('<II',raw,12);doc=json.loads(raw[20:20+length]);offset=20+length
    blen,_=struct.unpack_from('<II',raw,offset);binary=raw[offset+8:offset+8+blen]
    def values(i):
        a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
        dtype=np.dtype(DTYPES[a['componentType']]);n=DIMS[a['type']];stride=v.get('byteStride',n*dtype.itemsize)
        addr=v.get('byteOffset',0)+a.get('byteOffset',0)
        arr=np.ndarray((a['count'],n),dtype=dtype,buffer=binary,offset=addr,strides=(stride,dtype.itemsize)).copy()
        if a.get('normalized',False):
            if dtype.kind=='u':arr=arr.astype(np.float32)/np.iinfo(dtype).max
            else:arr=np.maximum(arr.astype(np.float32)/np.iinfo(dtype).max,-1.)
        return arr
    decoded={}
    def texture(index):
        if index in decoded:return decoded[index]
        tex=doc['textures'][index];image=doc['images'][tex['source']];v=doc['bufferViews'][image['bufferView']]
        lo=v.get('byteOffset',0)
        decoded[index]=np.asarray(Image.open(io.BytesIO(binary[lo:lo+v['byteLength']])).convert('RGBA'),dtype=np.float32)/255
        return decoded[index]
    meshes=[];wood=[]
    for node in doc['nodes']:
        if 'mesh' not in node:continue
        assert 'rotation' not in node and 'matrix' not in node, 'unexpected source node transform'
        scale=np.array(node.get('scale',[1,1,1]));trans=np.array(node.get('translation',[0,0,0]))
        for prim in doc['meshes'][node['mesh']]['primitives']:
            at=prim['attributes'];p=values(at['POSITION'])*scale+trans
            n=normal(values(at['NORMAL'])/scale);uv=values(at['TEXCOORD_0'])
            color=values(at['COLOR_0']) if 'COLOR_0' in at else np.ones((len(p),4))
            if color.shape[-1]==3:color=np.column_stack([color,np.ones(len(p))])
            inds=values(prim['indices']).astype(int).reshape(-1,3)
            mat=doc['materials'][prim['material']];pbr=mat.get('pbrMetallicRoughness',{})
            col=texture(pbr['baseColorTexture']['index']) if 'baseColorTexture' in pbr else np.ones((1,1,4))
            nr=texture(mat['normalTexture']['index']) if 'normalTexture' in mat else None
            fac=np.array(pbr.get('baseColorFactor',[1,1,1,1]),dtype=float)
            foliage=mat.get('alphaMode','OPAQUE')=='MASK'
            if foliage:fac[:3]*=linear(np.array(tint)) # same sRGB material tint used in runtime near/mid
            else:wood.append(p)
            meshes.append({'p':p,'n':n,'uv':uv,'color':color,'inds':inds,'col':col,'normal_tex':nr,
                           'normal_scale':mat.get('normalTexture',{}).get('scale',1.0),'fac':fac,
                           'mask':foliage,'cutoff':cutoff if foliage else .0,'double':mat.get('doubleSided',False)})
    wp=np.concatenate(wood);low=wp[:,1].min();trunk=wp[wp[:,1]<low+.35]
    anchor=np.array([(trunk[:,0].min()+trunk[:,0].max())*.5,low,(trunk[:,2].min()+trunk[:,2].max())*.5])
    allp=np.concatenate([m['p'] for m in meshes])-anchor
    height=allp[:,1].max()
    # Canonical real-height coordinates, center of elevated billboard at y=.5.
    for m in meshes:m['p']=(m['p']-anchor)/height
    centered=np.concatenate([m['p'] for m in meshes])-np.array([0,.5,0])
    # Real symmetric projection bounds for all supplied view directions.
    max_x=0.;max_y=0.
    for elev in ELEVATIONS:
        e=math.radians(elev)
        for az in AZIMUTHS:
            a=math.radians(az);right=np.array([math.cos(a),0,-math.sin(a)])
            facing=np.array([math.sin(a)*math.cos(e),math.sin(e),math.cos(a)*math.cos(e)])
            up=np.cross(facing,right)
            max_x=max(max_x,float(np.max(np.abs(centered@right))))
            max_y=max(max_y,float(np.max(np.abs(centered@up))))
    width=max_x*2*1.10;view_height=max_y*2*1.06
    return meshes,anchor,height,width,view_height

def sample(tex,uv):
    # Source glTF samplers repeat; nearest at 2x supersample for deterministic tiny distant raster.
    x=np.clip((np.mod(uv[...,0],1)*tex.shape[1]).astype(int),0,tex.shape[1]-1)
    y=np.clip((np.mod(uv[...,1],1)*tex.shape[0]).astype(int),0,tex.shape[0]-1)
    return tex[y,x]

def pad_downsample(high):
    im=Image.fromarray(np.uint8(np.clip(high*255,0,255)+.5).clip(0,255),'RGBA').resize((TILE_W,TILE_H),Image.Resampling.LANCZOS)
    ar=np.asarray(im).copy();alpha=ar[:,:,3];visible=alpha>=128
    assert visible.any()
    _,ii=distance_transform_edt(~visible,return_indices=True)
    hidden=alpha==0;ar[hidden,:3]=ar[ii[0][hidden],ii[1][hidden],:3]
    return ar

def bake(meshes,az,elev,width,height):
    W,H=TILE_W*SS,TILE_H*SS
    a,e=map(math.radians,(az,elev))
    right=np.array([math.cos(a),0,-math.sin(a)])
    facing=np.array([math.sin(a)*math.cos(e),math.sin(e),math.cos(a)*math.cos(e)])
    up=np.cross(facing,right)
    depth=np.full((H,W),-1e9,dtype=np.float32)
    result=np.zeros((H,W,4),dtype=np.float32);normals=np.zeros_like(result)
    for m in meshes:
        p=m['p'];n=m['n'];uv=m['uv'];vert=m['color']
        centered=p-np.array([0,.5,0])
        pix=np.stack([(centered@right/width+.5)*W,(.5-centered@up/height)*H],axis=1)
        dist=p@facing
        for ids in m['inds']:
            ip0,ip1,ip2=ids
            P=p[ids];geo=np.cross(P[1]-P[0],P[2]-P[0])
            front=float(geo@facing)>0
            if not front and not m['double']:continue
            pp0,pp1,pp2=pix[ids];u=pp1-pp0;v=pp2-pp0;den=u[0]*v[1]-u[1]*v[0]
            if abs(den)<1e-5:continue
            lo=np.maximum([0,0],np.floor(np.min([pp0,pp1,pp2],axis=0)).astype(int))
            hi=np.minimum([W-1,H-1],np.ceil(np.max([pp0,pp1,pp2],axis=0)).astype(int))
            if (hi<lo).any():continue
            xs,ys=np.meshgrid(np.arange(lo[0],hi[0]+1)+.5,np.arange(lo[1],hi[1]+1)+.5)
            dx=xs-pp0[0];dy=ys-pp0[1];t=(dx*v[1]-dy*v[0])/den;z=(u[0]*dy-u[1]*dx)/den
            mask=(t>=0)&(z>=0)&(t+z<=1)
            if not mask.any():continue
            d=dist[ip0]+(dist[ip1]-dist[ip0])*t+(dist[ip2]-dist[ip0])*z
            current=depth[lo[1]:hi[1]+1,lo[0]:hi[0]+1];mask&=d>current
            if not mask.any():continue
            weight=np.stack([1-t-z,t,z],axis=-1)
            puv=weight@uv[ids];vc=weight@vert[ids]
            tex=sample(m['col'],puv)
            alpha=tex[...,3]*vc[...,3]*m['fac'][3]
            if m['mask']:mask&=alpha>=m['cutoff']
            if not mask.any():continue
            alb=srgb(linear(tex[...,:3])*vc[...,:3]*m['fac'][:3])
            base_n=normal(weight@n[ids])
            # Reconstruct the UV tangent basis from the exact source triangle;
            # glTF source does not include tangents (Godot generates them).
            d1=uv[ip1]-uv[ip0];d2=uv[ip2]-uv[ip0];uvdet=d1[0]*d2[1]-d1[1]*d2[0]
            mapped=base_n
            if m['normal_tex'] is not None and abs(uvdet)>1e-8:
                dp1=P[1]-P[0];dp2=P[2]-P[0]
                T=(dp1*d2[1]-dp2*d1[1])/uvdet;B=(dp2*d1[0]-dp1*d2[0])/uvdet
                ortho=normal(T-np.sum(base_n*T,axis=-1,keepdims=True)*base_n)
                bitan=normal(np.cross(base_n,ortho))
                sign=np.where(np.sum(bitan*B,axis=-1,keepdims=True)<0,-1.,1.)
                ns=sample(m['normal_tex'],puv)[...,:3]*2-1;ns[...,:2]*=m['normal_scale']
                mapped=normal(ortho*ns[...,0,None]+bitan*sign*ns[...,1,None]+base_n*ns[...,2,None])
            if not front and m['double']:mapped=-mapped
            # Thin source leaf cards sometimes have designed custom smooth
            # normals; preserve the real source direction, not a billboard normal.
            current[mask]=d[mask]
            dst=result[lo[1]:hi[1]+1,lo[0]:hi[0]+1];dn=normals[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
            dst[mask,:3]=alb[mask];dst[mask,3]=1
            dn[mask,:3]=mapped[mask]*.5+.5;dn[mask,3]=1
    color=pad_downsample(result);normal_map=pad_downsample(normals)
    # Downsampling several real leaf cards can cancel averaged normals.
    # Normalize the surviving source direction; if an averaged direction
    # nearly cancels, fill from the nearest non-cancelled source witness.
    nv=normal_map[...,:3].astype(np.float32)/127.5-1.
    lens=np.linalg.norm(nv,axis=-1)
    valid=(normal_map[...,3]>0)&(lens>.2)
    assert valid.any()
    _,ii=distance_transform_edt(~valid,return_indices=True)
    nv=normal(nv)
    nv[~valid]=nv[ii[0][~valid],ii[1][~valid]]
    normal_map[...,:3]=np.uint8(np.clip((nv*.5+.5)*255+.5,0,255))
    visible=color[:,:,3]>=128
    lum=linear(color[visible,:3]/255)@np.array([.2126,.7152,.0722])
    return color,normal_map,{'alpha_coverage':float(visible.mean()),'median_linear_albedo_luma':float(np.median(lum))}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,default=ROOT/'assets/models/swiss_forest_view')
    args=parser.parse_args();out=args.output;out.mkdir(parents=True,exist_ok=True)
    meta={'method':'actual source triangles and texture/vertex albedo, object-space normal map, mip-safe transparent padding; no baked sun or generated art',
          'license':'CC0-1.0 (Tevy Norway spruce and Scots pine); see original manifests',
          'license_url':'https://creativecommons.org/publicdomain/zero/1.0/',
          'azimuths_deg':AZIMUTHS,'elevations_deg':ELEVATIONS,'tile_pixels':[TILE_W,TILE_H],
          'atlas_tiles':[len(AZIMUTHS),len(ELEVATIONS)],'species':{}}
    for species,(relative,lic,tint,cutoff) in SPECIES.items():
        path=ROOT/'assets/models'/relative
        licmeta=json.loads((ROOT/'assets/models'/lic).read_text())
        pin=[x for x in licmeta['lods'] if x['lod']==2][0]
        assert sha(path)==pin['converted_sha256'],f'Unpinned converted source: {relative}'
        meshes,anchor,source_height,width,view_height=source(path,tint,cutoff)
        color_atlas=np.zeros((TILE_H*len(ELEVATIONS),TILE_W*len(AZIMUTHS),4),np.uint8)
        normal_atlas=np.zeros_like(color_atlas);view_stats=[]
        for row,elev in enumerate(ELEVATIONS):
            for col,az in enumerate(AZIMUTHS):
                c,n,stats=bake(meshes,az,elev,width,view_height)
                assert np.array_equal(c[...,3],n[...,3]),'normal alpha mismatch'
                assert .015<stats['alpha_coverage']<.85,(species,az,elev,stats)
                solid=c[...,3]>=245
                assert np.count_nonzero(solid)>10
                lengths=np.linalg.norm(n[solid,:3]/127.5-1.,axis=-1)
                assert np.percentile(lengths,5)>.985 and np.percentile(lengths,95)<1.015
                stats['normal_length_p05_solid']=float(np.percentile(lengths,5))
                stats['normal_length_median_solid']=float(np.median(lengths))
                color_atlas[row*TILE_H:(row+1)*TILE_H,col*TILE_W:(col+1)*TILE_W]=c
                normal_atlas[row*TILE_H:(row+1)*TILE_H,col*TILE_W:(col+1)*TILE_W]=n
                view_stats.append({'azimuth_deg':az,'elevation_deg':elev,**stats})
            print(species,'elevation',elev,'coverage',*[round(x['alpha_coverage'],3) for x in view_stats[-len(AZIMUTHS):]],flush=True)
        cp=out/f'{species}_source_albedo_alpha.png';npth=out/f'{species}_source_object_normal.png'
        Image.fromarray(color_atlas,'RGBA').save(cp,optimize=True)
        Image.fromarray(normal_atlas,'RGBA').save(npth,optimize=True)
        assert cp.stat().st_size+npth.stat().st_size<=1600000
        assert np.array_equal(np.asarray(Image.open(cp).convert('RGBA')),color_atlas)
        assert np.array_equal(np.asarray(Image.open(npth).convert('RGBA')),normal_atlas)
        info={'source':relative,'source_sha256':sha(path),'source_license_manifest':lic,
              'source_triangles':sum(len(m['inds']) for m in meshes),'source_anchor_m':anchor.tolist(),
              'source_height_m':float(source_height),'root_normalized_height':1.0,'center_y':.5,
              'quad_width_ratio':width,'quad_height_ratio':view_height,'foliage_tint_srgb':list(tint),'alpha_cutoff':cutoff,
              'albedo_file':cp.name,'albedo_sha256':sha(cp),'normal_file':npth.name,'normal_sha256':sha(npth),
              'albedo_bytes':cp.stat().st_size,'normal_bytes':npth.stat().st_size,'views':view_stats}
        meta['species'][species]=info
        print(species,'source height',source_height,'anchor',anchor.tolist(),'quad',width,view_height,'files',cp.stat().st_size,npth.stat().st_size,flush=True)
    (out/'SOURCE-VIEWS.json').write_text(json.dumps(meta,indent=2)+'\n')
if __name__=='__main__':main()
