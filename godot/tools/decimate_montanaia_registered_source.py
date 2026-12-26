import bpy,sys,pathlib,json,math,hashlib
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
base=pathlib.Path(sys.argv[sys.argv.index("--")+1])
data=np.load(base/"clipped-source.npz")
P=data["positions"];F=data["faces"];T=data["uvs"];TF=data["texfaces"];border=data["border"];samples=data["source_samples"];steep=data["source_sample_steep"]
# Weld EXACT coincident local Float32 geometry only. Original UV coordinates remain per corner.
# Actual preflight: 20 exact duplicates, zero collapsed triangles, no area loss, same 7610 open edges/4 nonmanifold edges.
original_count=len(P);P,remap=np.unique(P,axis=0,return_inverse=True);F=remap[F].astype(np.int32);border=np.unique(remap[border]).astype(np.int32)
assert not ((F[:,0]==F[:,1])|(F[:,1]==F[:,2])|(F[:,0]==F[:,2])).any(),"exact weld would remove real source faces"
assert original_count-len(P)==20 and len(border)==7610
print("EXACT SOURCE WELD",original_count,len(P),"triangles",len(F),"per-corner UV unchanged",flush=True)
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
def open_edges(v,f,uvcorner):
 # True one-sided topological boundary, not a near-plane vertex heuristic.
 # Return endpoint coordinates and source UVs ordered by exact geometric key.
 n=len(f);e=np.vstack((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]])).astype(np.int64)
 low=np.minimum(e[:,0],e[:,1]).astype(np.uint64);high=np.maximum(e[:,0],e[:,1]).astype(np.uint64)
 keys=(low<<np.uint64(32))|high
 _,idx,count=np.unique(keys,return_index=True,return_counts=True)
 idx=idx[count==1];row=idx%n;typ=idx//n;corner=np.array([[0,1],[1,2],[2,0]],dtype=int)[typ]
 result={}
 for a,b,i,j in zip(e[idx],corner,row,typ):
  p0=tuple(v[a[0]].astype(float));p1=tuple(v[a[1]].astype(float));q0=uvcorner[i,b[0]];q1=uvcorner[i,b[1]]
  if p0<=p1:key=(p0,p1);coords=(q0.copy(),q1.copy());loop=(i,int(b[0]),int(b[1]))
  else:key=(p1,p0);coords=(q1.copy(),q0.copy());loop=(i,int(b[1]),int(b[0]))
  assert key not in result,("multiple open edges share same geometry",key)
  result[key]=(coords,loop)
 return result,np.unique(e[idx]).astype(np.int32)
source_open,source_open_vertices=open_edges(P,F,T[TF])
print("ACTUAL CLIPPED TOPOLOGY open edges",len(source_open),"vertices",len(source_open_vertices),flush=True)

# Preserve all original clipped perimeter vertices exactly. Empirically verified Blender zero-weight vertex group.
source=bpy.data.objects.new("CVM_OriginalClipped",m);bpy.context.collection.objects.link(source)
group=source.vertex_groups.new(name="SimplificationInterior")
interior=np.setdiff1d(np.arange(len(P),dtype=np.int32),np.union1d(border,source_open_vertices),assume_unique=False)
for a in range(0,len(interior),100000):group.add(interior[a:a+100000].tolist(),1.,"REPLACE")
# Provide source normal continuity from genuine geometry. Avoid fabricated normal maps.
m.polygons.foreach_set('use_smooth',np.ones(len(F),dtype=np.bool_))
manifest=json.loads((base/"CLIPPED-SOURCE.json").read_text());manifest["lods"]={};manifest["exact_float32_weld"]={"before_vertices":original_count,"after_vertices":len(P),"exact_coincident_vertices_removed":20,"collapsed_triangles":0,"surface_area_removed_m2":0.0,"per_corner_uvs_preserved":True}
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
 # Verify exact original true mesh topology boundary edges; any new near-plane interior points
 # are not an open cut edge and are reported separately, not silently counted as a seam change.
 loops=np.empty(len(mesh.loop_triangles)*3,np.int32);mesh.loop_triangles.foreach_get("loops",loops);loops=loops.reshape(-1,3)
 uvdata=np.empty(len(mesh.uv_layers.active.data)*2,np.float32);mesh.uv_layers.active.data.foreach_get("uv",uvdata);uvdata=uvdata.reshape(-1,2)
 dec_open,dec_open_vertices=open_edges(v,f,uvdata[loops])
 lost=set(source_open)-set(dec_open);new=set(dec_open)-set(source_open)
 assert not lost and not new,("actual open boundary topology changed",label,len(lost),len(new))
 delta=[];restored=0
 for key,(old_uv,_) in source_open.items():
  actual_uv,(ti,c0,c1)=dec_open[key]
  delta.append(float(np.max(np.abs(np.asarray(actual_uv)-np.asarray(old_uv)))))
  for c,q in ((c0,old_uv[0]),(c1,old_uv[1])):
   l=loops[ti,c]
   if not np.array_equal(uvdata[l],q):restored+=1
   uvdata[l]=q
 mesh.uv_layers.active.data.foreach_set("uv",uvdata.ravel())
 # Original source UV values at every original open-edge endpoint are restored exactly.
 check_open,_=open_edges(v,f,uvdata[loops])
 assert all(np.array_equal(np.asarray(check_open[key][0]),np.asarray(val[0])) for key,val in source_open.items())
 boxes=[(-70.,0),(82.,0),(-85.,1),(131.,1)]
 on=np.zeros(len(v),bool)
 for limit,axis in boxes:on|=np.abs(v[:,axis]-limit)<1e-4
 b0={tuple(a.astype(float)) for a in original_border};b1={tuple(a.astype(float)) for a in v[on]}
 near_plane_new=len(b1-b0)
 assert not b0-b1
 assert len(mesh.uv_layers)>0 and mesh.uv_layers.active is not None
 tree=BVHTree.FromObject(o,bpy.context.evaluated_depsgraph_get())
 distance=[]
 for p in samples:
  nearest=tree.find_nearest(Vector(p))
  assert nearest and nearest[3] is not None
  distance.append(float(nearest[3]))
 er=np.asarray(distance)
 pcts=lambda a:np.percentile(a,[50,90,95,99,100]).tolist()
 stats={"target_triangles":target,"actual_triangles":len(f),"actual_vertices":len(v),"original_locked_perimeter_vertex_count":len(b0),"lost_perimeter_vertices":0,"new_perimeter_vertices":0,"actual_open_boundary_edges":len(source_open),"actual_lost_open_edges":len(lost),"actual_new_open_edges":len(new),"new_interior_near_plane_vertices":near_plane_new,"source_boundary_UV_max_error_before_restore":max(delta or [0.]),"exact_boundary_UV_corners_restored":restored,"sample_count":len(samples),"steep_original_face_sample_count":int(steep.sum()),"nearest_surface_error_median_p90_p95_p99_max_m":pcts(er),"steep_nearest_surface_error_median_p90_p95_p99_max_m":pcts(er[steep]),"uv_layer":mesh.uv_layers.active.name}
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
