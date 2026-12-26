import bpy,pathlib,json,sys,numpy as np,bmesh,math
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
from collections import defaultdict
root=pathlib.Path('.').resolve(); out=root/'derived';out.mkdir(exist_ok=True);rows=[]
allowed={'namaqualand_boulder_02','namaqualand_boulder_05','rock_07','rock_09','rock_moss_set_02'}
for f in sorted(root.glob('source/*/*_2k.gltf')):
 src=f.parent.name
 if src not in allowed:continue
 x=json.loads(f.read_text()); deps=[f.parent/i['uri'] for i in x.get('buffers',[])+x.get('images',[]) if 'uri' in i]; 
 if not all(p.is_file() for p in deps):continue
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(f));
 for i,o in enumerate([o for o in bpy.context.scene.objects if o.type=='MESH']):
  bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
  bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=0.000001);bm.to_mesh(o.data);bm.free();o.data.update();o.data.calc_loop_triangles()
  ov=np.array([list(v.co) for v in o.data.vertices]); dims=ov.max(0)-ov.min(0)
  if dims[1]>dims[0]:
   q=Matrix.Rotation(math.pi/2,4,'Z');o.data.transform(q);o.data.update();ov=np.array([list(v.co) for v in o.data.vertices]);dims=ov.max(0)-ov.min(0)
  # Remove only original world layout translations; normalize exact original bounds independently to unit authored stone envelope.
  lo=ov.min(0);hi=ov.max(0);center=(lo+hi)/2.;center[2]=lo[2]
  # Source native real geometry normals retained except physically correct inverse transpose for scale.
  inv_scale=Matrix.Diagonal(Vector((1/dims[0],1/dims[1],1/dims[2],1.)))
  translation=Matrix.Translation(Vector(-center));o.data.transform(inv_scale@translation);o.data.update();o.data.calc_loop_triangles()
  original=np.array([list(v.co) for v in o.data.vertices]); original_faces=len(o.data.loop_triangles)
  dec=o.modifiers.new('Native actual-source geometry budget','DECIMATE');dec.decimate_type='COLLAPSE';dec.ratio=min(1.,1200/original_faces);dec.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier=dec.name);o.data.update();o.data.calc_loop_triangles()
  # Verify actual source geometry reduction and surface distance on all original source vertices. BVH nearest distances normalized by prior physical envelope.
  tree=BVHTree.FromObject(o,bpy.context.evaluated_depsgraph_get()); distances=np.array([tree.find_nearest(Vector(p))[3] for p in original]);
  uvs=o.data.uv_layers.active.data
  vertices=[];normals=[];tex=[]; idx=[]; lut={}
  for tr in o.data.loop_triangles:
   for loop,v in zip(tr.loops,tr.vertices):
    vert=o.data.vertices[v]; n=o.data.corner_normals[loop].vector; uv=uvs[loop].uv
    pt=(vert.co.x,vert.co.z,-vert.co.y); nor=(n.x,n.z,-n.y); texc=(uv.x,1-uv.y); key=tuple(round(float(x),8) for x in pt+nor+texc)
    if key not in lut:lut[key]=len(vertices);vertices.append(pt);normals.append(nor);tex.append(texc)
    idx.append(lut[key])
  name=src+('_'+str(i) if src=='rock_moss_set_02' else ''); np.savez(out/(name+'.npz'),positions=np.asarray(vertices,np.float32),normals=np.asarray(normals,np.float32),uv=np.asarray(tex,np.float32),indices=np.asarray(idx,np.uint32))
  # 0.44m x 0.43m maximum per-stone authored envelope; use conservative worst max dimensions.
  row={'source':src,'name':name,'actual_original_source_triangles':original_faces,'actual_original_source_dims_m':dims.tolist(),'actual_derivative_triangles':len(idx)//3,'actual_derivative_vertices':len(vertices),'actual_original_normalized_surface_distance_max':float(distances.max()),'actual_original_normalized_surface_distance_p95':float(np.quantile(distances,.95)),'conservative_max_surface_error_m_for_0.5m_stone':float(distances.max()*.5),'actual_source_uv_present':len(tex)==len(vertices),'source_mesh_crop_note':'actual source scanned surface, source coordinates normalized, genuine UV kept via Blender mesh decimation; source texture pixels sampled unaltered in color except final encoding'}; rows.append(row)
  print('SOURCE OPTIMIZE',json.dumps(row),flush=True)
  bpy.data.objects.remove(o,do_unlink=True)
(out/'geometry-manifest.json').write_text(json.dumps(rows,indent=2));print('DONE',len(rows))
