import bpy,sys,pathlib,json,math,hashlib
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
base=pathlib.Path(sys.argv[sys.argv.index("--")+1])
data=np.load(base/"clipped-source.npz")
P=data["positions"];F=data["faces"];T=data["uvs"];TF=data["texfaces"];border=data["border"];samples=data["source_samples"];steep=data["source_sample_steep"]
assert len(F)>350000 and len(border)>100 and samples.shape[1]==3
bpy.ops.wm.read_factory_settings(use_empty=True)
m=bpy.data.meshes.new("CVM original clipped mesh")
m.vertices.add(len(P));m.vertices.foreach_set("co",P.ravel())
m.loops.add(len(F)*3);m.loops.foreach_set("vertex_index",F.ravel())
m.polygons.add(len(F));m.polygons.foreach_set("loop_start",np.arange(len(F),dtype=np.int32)*3);m.polygons.foreach_set("loop_total",np.full(len(F),3,dtype=np.int32))
uv=m.uv_layers.new(name="Original texture UV")
uv.data.foreach_set("uv",T[TF].reshape(-1))
m.update(calc_edges=True);assert len(m.polygons)==len(F)
original_border=P[border].copy()
# Preserve all original clipped perimeter vertices exactly. Empirically verified Blender zero-weight vertex group.
source=bpy.data.objects.new("CVM_OriginalClipped",m);bpy.context.collection.objects.link(source)
group=source.vertex_groups.new(name="SimplificationInterior")
interior=np.setdiff1d(np.arange(len(P),dtype=np.int32),border,assume_unique=False)
for a in range(0,len(interior),100000):group.add(interior[a:a+100000].tolist(),1.,"REPLACE")
# Provide source normal continuity from genuine geometry. Avoid fabricated normal maps.
m.polygons.foreach_set('use_smooth',np.ones(len(F),dtype=np.bool_))
manifest=json.loads((base/"CLIPPED-SOURCE.json").read_text());manifest["lods"]={}
def select(o):
 bpy.ops.object.select_all(action="DESELECT");o.select_set(True);bpy.context.view_layer.objects.active=o
def gather(mesh):
 vv=np.empty(len(mesh.vertices)*3,np.float32);mesh.vertices.foreach_get("co",vv);vv=vv.reshape(-1,3)
 mesh.calc_loop_triangles();ff=np.empty(len(mesh.loop_triangles)*3,np.int32);mesh.loop_triangles.foreach_get("vertices",ff);ff=ff.reshape(-1,3)
 return vv,ff
for label,target in (("near",420000),("far",115000)):
 o=source.copy();o.data=source.data.copy();o.name="MontanaiaOriginal_"+label;bpy.context.collection.objects.link(o);select(o)
 mod=o.modifiers.new("Audited geometric simplification with locked perimeter","DECIMATE")
 mod.decimate_type="COLLAPSE";mod.ratio=min(1.,target/len(F));mod.vertex_group=group.name;mod.vertex_group_factor=1000.;mod.use_collapse_triangulate=True
 bpy.ops.object.modifier_apply(modifier=mod.name);mesh=o.data;v,f=gather(mesh)
 # Check every original perimeter vertex is still present byte-for-byte, allowing only float32 rounding.
 boxes=[(-70.,0),(82.,0),(-85.,1),(131.,1)]
 on=np.zeros(len(v),bool)
 for limit,axis in boxes:on|=np.abs(v[:,axis]-limit)<1e-4
 dec_border=v[on]
 b0={tuple(np.round(a.astype(float),5)) for a in original_border};b1={tuple(np.round(a.astype(float),5)) for a in dec_border}
 lost=b0-b1;new=b1-b0
 assert not lost and not new,("clipped border changed",label,len(lost),len(new))
 assert len(mesh.uv_layers)>0 and mesh.uv_layers.active is not None
 tree=BVHTree.FromObject(o,bpy.context.evaluated_depsgraph_get())
 distance=[]
 for p in samples:
  nearest=tree.find_nearest(Vector(p))
  assert nearest and nearest[3] is not None
  distance.append(float(nearest[3]))
 er=np.asarray(distance)
 pcts=lambda a:np.percentile(a,[50,90,95,99,100]).tolist()
 stats={"target_triangles":target,"actual_triangles":len(f),"actual_vertices":len(v),"original_locked_perimeter_vertex_count":len(b0),"lost_perimeter_vertices":len(lost),"new_perimeter_vertices":len(new),"sample_count":len(samples),"steep_original_face_sample_count":int(steep.sum()),"nearest_surface_error_median_p90_p95_p99_max_m":pcts(er),"steep_nearest_surface_error_median_p90_p95_p99_max_m":pcts(er[steep]),"uv_layer":mesh.uv_layers.active.name}
 print("LOD AUDIT",label,json.dumps(stats),flush=True)
 assert len(f)<=target*1.03 and stats["steep_nearest_surface_error_median_p90_p95_p99_max_m"][1]<(.2 if label=="near" else .45)
 assert stats["nearest_surface_error_median_p90_p95_p99_max_m"][1]<(.18 if label=="near" else .4)
 np.savez(base/(label+"-geometry.npz"),positions=v,faces=f)
 # Export exactly geometry and source UV; original source JPEG later bound byte-for-byte.
 bpy.ops.export_scene.gltf(filepath=str(base/(label+".gltf")),export_format="GLTF_SEPARATE",use_selection=True,export_materials="NONE",export_normals=True,export_texcoords=True,export_apply=True,export_yup=True)
 gl=base/(label+".gltf");g=json.loads(gl.read_text());assert len(g["meshes"])==1
 for pr in g["meshes"][0]["primitives"]:
  assert "TEXCOORD_0" in pr["attributes"] and "NORMAL" in pr["attributes"]
  pr["material"]=0
 g["images"]=[{"uri":"original-photo.jpg","name":"University of Bologna original 8192 source photographic atlas"}]
 g["textures"]=[{"source":0,"sampler":0}];g["samplers"]=[{"magFilter":9729,"minFilter":9987,"wrapS":33071,"wrapT":33071}]
 g["materials"]=[{"name":"Original CVM photographic source; nonmetallic rock rendering","pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicFactor":0.0,"roughnessFactor":.95}}]
 gl.write_text(json.dumps(g,separators=(",",":"))+"\n")
 stats["gltf_sha256"]=hashlib.sha256(gl.read_bytes()).hexdigest()
 stats["gltf_bytes"]=gl.stat().st_size
 stats["buffers"]=[{"uri":b["uri"],"bytes":(base/b["uri"]).stat().st_size,"sha256":hashlib.sha256((base/b["uri"]).read_bytes()).hexdigest()} for b in g["buffers"]]
 manifest["lods"][label]=stats
 bpy.data.objects.remove(o,do_unlink=True)
 bpy.data.meshes.remove(mesh)
(base/"LOD-MANIFEST.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("ACTUAL SOURCE LODS COMPLETE",json.dumps(manifest["lods"]),flush=True)
