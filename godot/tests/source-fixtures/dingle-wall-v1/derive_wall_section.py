#!/usr/bin/env python3
"""Crop the authenticated original photographic mesh, preserve source texels/UVs.
Source arbitrary units normalized to existing authored 9-cell Dingle envelope.
No synthetic stone geometry or invented source texture; original normals are
transformed by inverse transpose of the crop's documented geometry transform.
"""
import json,struct,pathlib,numpy as np,hashlib,math
D=pathlib.Path(__file__).parent
p=D/'nz-wall.glb';sha=lambda b:hashlib.sha256(b).hexdigest();raw=p.read_bytes();assert sha(raw)=='24440f0bcea6d3b2eb3bd21b1db9d1b118552245cc5705f7c0d1521cf72f47a1'
a=np.load(D/'nz-wall-source-arrays.npz');V=a['position'].astype(np.float64);N=a['normal'].astype(np.float64);UV=a['uv'];F=a['faces'];photo=(D/'nz-wall-source-photo.jpg').read_bytes()
assert F.shape==(374487,3) and len(photo)==1255182
zlo,zhi=-245.,215.; xlo,xhi=23.,70.
# Estimate actual observed ground along both adjacent field strips. Median
# side elevations in 10-unit slabs, no wall vertices used as ground.
zcent=np.arange(zlo-15,zhi+15.01,10.);ground=[];counts=[]
for z in zcent:
 q=V[(np.abs(V[:,2]-z)<6)&(((V[:,0]>-30)&(V[:,0]<10))|((V[:,0]>75)&(V[:,0]<115)))];assert len(q)>30;ground.append(float(np.median(q[:,1])));counts.append(len(q))
ground=np.array(ground);ground_slope=np.gradient(ground,zcent);rel=V[:,1]-np.interp(V[:,2],zcent,ground)
mask=(V[:,2]>=zlo)&(V[:,2]<=zhi)&(V[:,0]>=xlo)&(V[:,0]<=xhi)&(rel>=-1.6)&(rel<=43.)
# Exclude the remaining nearly horizontal photographed ground sheet below
# the lowest stones, but retain real foundation facets and wall top.
face=F[mask[F].all(1)];face=face[~((rel[face].max(1)<2.5)&(np.abs(N[face,1]).mean(1)>.75))]
assert len(face)>35000
inds=np.unique(face); remap=np.full(len(V),-1,dtype=np.int32);remap[inds]=np.arange(len(inds));face=remap[face].astype('<u4');src=V[inds];source_normal=N[inds];uv=UV[inds].astype('<f4');r=rel[inds]
# Original Dingle wall segment 3, 92 old 0.5737022m cells. Replace indices
# 31..39 inclusive, exact physical old longitudinal interval retained.
A=np.array([-30.,5.2]);B=np.array([21.84,-4.72]);count=math.ceil(np.linalg.norm(B-A)/.58);first,last=31,39; length=float(np.linalg.norm(B-A)*(last+1-first)/count)
q0=A+(B-A)*first/count;q1=A+(B-A)*(last+1)/count
width,height=.44,.43; sx=length/(zhi-zlo);sz=width/(xhi-xlo);sy=height/(float(r.max())+1.6)
position=np.stack([(src[:,2]-zlo)*sx,(r+1.6)*sy,-(src[:,0]-(xlo+xhi)/2)*sz],axis=1).astype('<f4')
# J columns: measured source x→-width, y→height, z→length & local
# sampled base correction. Transform original source geometric normals.
slope=np.interp(src[:,2],zcent,ground_slope)
new_normal=np.stack([(source_normal[:,2]+slope*source_normal[:,1])/sx,source_normal[:,1]/sy,-source_normal[:,0]/sz],axis=1);new_normal=(new_normal/np.linalg.norm(new_normal,axis=1,keepdims=True).clip(1e-10)).astype('<f4')
# Preserve original source photo JPEG and every selected source UV exactly.
assert np.array_equal(uv,UV[inds])
# GLB author actual crop only; source is already geometry-high, no remesh.
# Conservative roughness is authored, source photo is not de-lit reflectance.
views=[];accessors=[];chunks=[];offset=0
def buf(x,target=None):
 global offset
 x=bytes(x); pad=(-len(x))%4;view={'buffer':0,'byteOffset':offset,'byteLength':len(x)}
 if target:view['target']=target
 i=len(views);views.append(view);chunks.append(x+b'\0'*pad);offset+=len(x)+pad;return i
def accessor(arr,typ,comp,target):
 i=buf(arr.tobytes(),target);z={'bufferView':i,'componentType':comp,'count':int(len(arr)),'type':typ}
 if typ=='VEC3' and len(accessors)==0:z.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
 accessors.append(z);return len(accessors)-1
pos=accessor(position,'VEC3',5126,34962);nor=accessor(new_normal,'VEC3',5126,34962);tex=accessor(uv,'VEC2',5126,34962);idx=accessor(face.reshape(-1),'SCALAR',5125,34963);photo_view=buf(photo)
manifest={'scope':'actual freestanding Hampton Park NZ colonial farm wall scan, not Dingle site survey or original measured PBR','original_creator':'b_nealie','original_model_uid':'d5aabbcd896f4e959984b81dbafbdf28','original_license':'CC BY 4.0 https://creativecommons.org/licenses/by/4.0/','original_source':'https://sketchfab.com/3d-models/stone-wall-d5aabbcd896f4e959984b81dbafbdf28','official_objaverse_path':'https://huggingface.co/datasets/allenai/objaverse/resolve/main/glbs/000-142/d5aabbcd896f4e959984b81dbafbdf28.glb','original_sha256':sha(raw),'original_source_faces':int(len(F)),'original_source_photo_sha256':sha(photo),'original_source_photo_resolution':[1024,1024],'photo_material':'original unlit photographic texture contains baked illumination; not measured de-lit PBR albedo','source_crop_xz':[xlo,zlo,xhi,zhi],'source_ground_z_samples':zcent.tolist(),'source_ground_y_samples':ground.tolist(),'source_ground_vertex_counts':counts,'source_transform_m_per_source_unit':[sx,sy,sz],'source_scale_note':'raw authoring units not metric verified; fit exact old authored envelope, no claim source measured site height','actual_selected_faces':int(len(face)),'actual_selected_vertices':int(len(position)),'actual_selected_uv_unchanged':True,'actual_selected_uv_sha256':sha(uv.tobytes()),'exact_original_photo_bytes':True,'actual_normal_source':'original geometry-derived source normals inverse transpose corrected for source ground flattening and normalization','authored_roughness':.87,'authored_metallic':0.,'source_local_bounds':[position.min(0).tolist(),position.max(0).tolist()],'existing_dingle_wall_segment':3,'old_cells_total':count,'replaced_old_cells_inclusive':[first,last],'replaced_old_convex_hulls':(last+1-first)*2,'existing_authored_segment_endpoints_xz':[q0.tolist(),q1.tolist()],'target_length_m':length,'target_width_m':width,'target_height_m':height,'note':'Source face subset only; no synthesized top/back faces. Exact same actual transformed native ArrayMesh is used for render and new physical trimesh. Other old cells retained.'}
J={'asset':{'version':'2.0','generator':'Tire Chaos verified photo scan subset','extras':{'author':'b_nealie','license':'CC BY 4.0','source':manifest['original_source'],'derivative':'geometric crop, normalized and original photograph, authored roughness'}},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0}],'meshes':[{'primitives':[{'attributes':{'POSITION':pos,'NORMAL':nor,'TEXCOORD_0':tex},'indices':idx,'material':0,'mode':4}]}],'materials':[{'name':'Original photographic scan; roughness authored','doubleSided':True,'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0.,'roughnessFactor':.87}}],'textures':[{'source':0,'sampler':0}],'images':[{'bufferView':photo_view,'mimeType':'image/jpeg'}],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}],'bufferViews':views,'accessors':accessors,'buffers':[{'byteLength':offset}]}
js=json.dumps(J,separators=(',',':')).encode();js+=b' '*((-len(js))%4);bin=b''.join(chunks);out=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(bin))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(bin),b'BIN\0')+bin
(D/'dingle-source-wall-v1.glb').write_bytes(out);manifest['derived_glb_sha256']=sha(out);(D/'dingle-source-wall-v1-manifest.json').write_text(json.dumps(manifest,indent=2));np.savez_compressed(D/'dingle-source-wall-v1-arrays.npz',position=position,normal=new_normal,uv=uv,faces=face);print(json.dumps({k:v for k,v in manifest.items() if not k.startswith('source_ground')},indent=2))
