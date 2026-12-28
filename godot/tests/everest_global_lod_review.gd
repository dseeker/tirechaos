extends SceneTree
## Isolated nonplayable all-stage geometry experiment. NO production switch.
## Source-only candidate; not yet parsed or run in Godot in this turn.
const N:=1537
const CELLS:=256
const COUNT:=N*N
const PACK_SHA:="2cd19fba60d1bb10031f0efa6c23f0bbeb4833620a2cdbc84907feeb1d3dfb12"
const MANIFEST_SHA:="1b4b42fff8a0284dd1b61ac05b8cb3af5fe72c054027b0e7dd05257d4336fde6"
const BASE_SHA:="84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2"

class MeshBuffer:
	extends RefCounted
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var lookup:Dictionary={}
	func add(key:Vector2i,point:Vector3,n:Vector3,c:Color)->int:
		if lookup.has(key):return int(lookup[key])
		var idx:=vertices.size();lookup[key]=idx;vertices.append(point);normals.append(n);colors.append(c);return idx
	func tri(a:int,b:int,c:int)->void:
		indices.append(a);indices.append(b);indices.append(c)

class GlobalReviewTerrain:
	extends EverestTerrain
	const GRID:=1537
	const C:=256
	const K:=32
	var arm:="old30"
	var cm:=PackedInt32Array()
	var validity:=PackedByteArray()
	var steps:=PackedByteArray()
	var reports:Dictionary={}
	var check_error:=""
	# Collision streaming is deliberately blocked in this review subclass.
	func request_chunks(_p:Vector3,_v:=Vector3.ZERO,_flows:Array[Vector3]=[],_actors:Array[Vector3]=[])->void:
		pass
	func _scenic_mesh(k:Vector2i)->ArrayMesh:
		var mesh:ArrayMesh
		match arm:
			"coarse":mesh=_coarse_mesh(k)
			"old30":mesh=_fine_mesh(k)
			_:mesh=_adaptive_mesh(k)
		if mesh==null:return null
		var arrays:=mesh.surface_get_arrays(0);var vv:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var cc:PackedColorArray=arrays[Mesh.ARRAY_COLOR];var ii:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(vv.to_byte_array());h.update(nn.to_byte_array());h.update(cc.to_byte_array());h.update(ii.to_byte_array())
		reports["%d,%d"%[k.x,k.y]]={"vertices":vv.size(),"triangles":ii.size()/3,"mesh_sha256":h.finish().hex_encode()}
		return mesh
	func _stride(x:int,z:int)->int:
		if x<0 or x>=C or z<0 or z>=C:return 6
		return int(steps[z*C+x])
	func _sides(x:int,z:int,s:int)->PackedInt32Array:
		return PackedInt32Array([mini(s,_stride(x,z-1)),mini(s,_stride(x+1,z)),mini(s,_stride(x,z+1)),mini(s,_stride(x-1,z))])
	func _old_grid_height(g:Vector2)->float:
		return DEM.height(-3840.0+g.x*5.0,-1920.0+g.y*5.0)
	func _cm(g:Vector2i)->float:
		if g.x<0 or g.x>=GRID or g.y<0 or g.y>=GRID:return 0.0
		return float(cm[g.y*GRID+g.x])/100.0
	func _sample(g:Vector2i)->float:
		return _old_grid_height(Vector2(g))+_cm(g)
	func _original_channels(g:Vector2)->Array:
		# Original 30m color and normal weights on the exact same triangle
		# diagonal. These are source attributes, not new source classification.
		var p:=g/6.0;var x:=mini(floori(p.x),255);var z:=mini(floori(p.y),255);var f:=p.x-x;var t:=p.y-z
		var na:=_vnormal(x,z);var nb:=_vnormal(x+1,z);var nc:=_vnormal(x,z+1);var nd:=_vnormal(x+1,z+1)
		var w:=DEM.dimensions.x;var ca:=geology_colors[z*w+x];var cb:=geology_colors[z*w+x+1];var cc:=geology_colors[(z+1)*w+x];var cd:=geology_colors[(z+1)*w+x+1]
		if f+t<=1.0:return [na+(nb-na)*f+(nc-na)*t,ca+(cb-ca)*f+(cc-ca)*t]
		return [nd+(nc-nd)*(1.0-f)+(nb-nd)*(1.0-t),cd+(cc-cd)*(1.0-f)+(cb-cd)*(1.0-t)]
	func _normal(g:Vector2i)->Vector3:
		var old:Vector3=_original_channels(Vector2(g))[0]
		# Shared normal field independent of local triangle LOD. Exact original
		# normal direction when residual derivatives are zero. No false normal
		# change from source outside the strict actual source footprint.
		var dx:=(_cm(g+Vector2i(-1,0))-_cm(g+Vector2i(1,0)))/10.0
		var dz:=(_cm(g+Vector2i(0,-1))-_cm(g+Vector2i(0,1)))/10.0
		if is_zero_approx(dx) and is_zero_approx(dz):return old.normalized()
		return Vector3(old.x/maxf(old.y,.001)+dx,1.0,old.z/maxf(old.y,.001)+dz).normalized()
	func _regular_vertex(buf:MeshBuffer,k:Vector2i,key:Vector2i)->int:
		if buf.lookup.has(key):return int(buf.lookup[key])
		var g:=Vector2i(key.x/3,key.y/3);var origin:=Vector2(k*192)
		var pt:=Vector3((g.x-origin.x)*5.0,_sample(g),(g.y-origin.y)*5.0);var c:Color=_original_channels(Vector2(g))[1]
		return buf.add(key,pt,_normal(g),c)
	func _edge_points(a:Vector2i,b:Vector2i,s:int,sides:PackedInt32Array,o:Vector2i)->Array[Vector2i]:
		var step:=s
		if a.y==0 and b.y==0:step=sides[0]
		elif a.x==6 and b.x==6:step=sides[1]
		elif a.y==6 and b.y==6:step=sides[2]
		elif a.x==0 and b.x==0:step=sides[3]
		var points:Array[Vector2i]=[]
		if step>=s:points.append(o+a*3);return points
		var count:int=s/step
		for i in count:points.append(o+(a+Vector2i((b.x-a.x)*i/count,(b.y-a.y)*i/count))*3)
		return points
	func _emit(buf:MeshBuffer,k:Vector2i,a:Vector2i,b:Vector2i,c:Vector2i,s:int,sides:PackedInt32Array,o:Vector2i)->void:
		var poly:=_edge_points(a,b,s,sides,o);poly.append_array(_edge_points(b,c,s,sides,o));poly.append_array(_edge_points(c,a,s,sides,o))
		if poly.size()==3:
			buf.tri(_regular_vertex(buf,k,poly[0]),_regular_vertex(buf,k,poly[1]),_regular_vertex(buf,k,poly[2]));return
		# Centroid is on chosen coarser original triangle plane, not a sampled
		# 5m post even if coordinate happens to align. Stitch vertices on outer
		# edges are actual global samples shared with the finer neighbor.
		var ia:=_regular_vertex(buf,k,o+a*3);var ib:=_regular_vertex(buf,k,o+b*3);var ic:=_regular_vertex(buf,k,o+c*3)
		var center:=o+a+b+c
		if buf.lookup.has(center):check_error="unexpected centroid collision";return
		var y:Vector3=(buf.vertices[ia]+buf.vertices[ib]+buf.vertices[ic])/3.0;var n:Vector3=(buf.normals[ia]+buf.normals[ib]+buf.normals[ic]).normalized();var col:Color=(buf.colors[ia]+buf.colors[ib]+buf.colors[ic])/3.0
		var ci:=buf.add(center,y,n,col)
		for i in poly.size():buf.tri(ci,_regular_vertex(buf,k,poly[i]),_regular_vertex(buf,k,poly[(i+1)%poly.size()]))
	func _adaptive_mesh(k:Vector2i)->ArrayMesh:
		var refined:=false
		for z in range(k.y*K,(k.y+1)*K):
			for x in range(k.x*K,(k.x+1)*K):
				var s:=_stride(x,z);var e:=_sides(x,z,s)
				if s!=6 or e[0]!=6 or e[1]!=6 or e[2]!=6 or e[3]!=6:refined=true
		# A regular tile can use the byte-identical old control path only if
		# its entire 5m lattice AND one-post halo contain zero residual. The
		# halo condition keeps the global source normal field identical where
		# a neighboring adaptive tile might otherwise perturb a shared normal.
		if not refined:
			for zz in range(maxi(0,k.y*192-1),mini(GRID,(k.y+1)*192+2)):
				for xx in range(maxi(0,k.x*192-1),mini(GRID,(k.x+1)*192+2)):
					if not is_zero_approx(_cm(Vector2i(xx,zz))):refined=true
		if not refined:return _fine_mesh(k)
		var buf:=MeshBuffer.new()
		for z in range(k.y*K,(k.y+1)*K):
			for x in range(k.x*K,(k.x+1)*K):
				var s:=_stride(x,z);var sides:=_sides(x,z,s);var o:=Vector2i(x*18,z*18)
				for iz in range(0,6,s):
					for ix in range(0,6,s):
						var a:=Vector2i(ix,iz);var b:=a+Vector2i(s,0);var c:=a+Vector2i(0,s);var d:=a+Vector2i(s,s)
						_emit(buf,k,a,b,c,s,sides,o);_emit(buf,k,b,d,c,s,sides,o)
		return _arrays(buf.vertices,buf.normals,buf.colors,buf.indices)

var failed:=false
func check(ok:bool,message:String)->bool:
	if not ok:push_error(message);failed=true
	return ok
func arg(prefix:String)->String:
	for s in OS.get_cmdline_user_args():
		if s.begins_with(prefix):return s.trim_prefix(prefix)
	return ""
func _initialize()->void:
	call_deferred("run")
func read_pack(folder:String,world:GlobalReviewTerrain,arm:String)->Dictionary:
	var mp:=folder.path_join("global-lod-audit.json");var pp:=folder.path_join("global-lod-2m.bin")
	if not check(FileAccess.get_sha256(mp)==MANIFEST_SHA and FileAccess.get_sha256(pp)==PACK_SHA,"exact global source pack missing/changed"):return {}
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(mp));var b:=FileAccess.get_file_as_bytes(pp)
	if not check(b.size()==COUNT*3+CELLS*CELLS and int(manifest["pack"]["bytes"])==b.size(),"global source bytes invalid"):return {}
	world.cm.resize(COUNT);world.validity.resize(COUNT);world.steps.resize(CELLS*CELLS)
	var nv:=0;var modified:=0
	for z in N:
		for x in N:
			var i:=z*N+x;var delta:=b.decode_s16(i*2);var q:=b[COUNT*2+i];world.cm[i]=delta;world.validity[i]=q
			if q==1:nv+=1
			if delta!=0:modified+=1
			if not check(q in [0,1] and (delta==0 or q==1),"invalid source post modification"):return {}
			if (x%6==0 and z%6==0 or x==0 or z==0 or x==N-1 or z==N-1) and not check(delta==0,"original post/perimeter modified"):return {}
	if not check(nv==int(manifest["source_quality_valid_posts"]) and modified==int(manifest["modified_posts"]),"global source counts mismatch"):return {}
	# Numeric source certificate recomputed at load, before creating any mesh.
	for z in N-1:
		for x in N-1:
			var i:=z*N+x;var a:=world.validity[i]==1;var bb:=world.validity[i+1]==1;var c:=world.validity[i+N]==1;var d:=world.validity[i+N+1]==1
			if not (a and bb and c) and not check(world.cm[i]==0 and world.cm[i+1]==0 and world.cm[i+N]==0,"modified invalid triangle"):return {}
			if not (bb and c and d) and not check(world.cm[i+1]==0 and world.cm[i+N]==0 and world.cm[i+N+1]==0,"modified invalid triangle"):return {}
	for z in CELLS:
		for x in CELLS:
			var i:=z*CELLS+x;var step:=b[COUNT*3+i];var full:=true;var active:=false
			for dz in 7:
				for dx in 7:
					var j:=(z*6+dz)*N+x*6+dx
					full=full and world.validity[j]==1;active=active or world.cm[j]!=0
			if not check(step in [1,3,6] and (not active or full or step==1),"mixed source cell coarsened"):return {}
			world.steps[i]=(1 if active else 6) if arm=="measured_exact" else step
	return manifest
func run()->void:
	var args:=OS.get_cmdline_user_args();var arm:=arg("--geometry-arm=");var folder:=arg("--global-lod-pack=");var out:=arg("--geometry-report=")
	# This version is SOURCE GEOMETRY ONLY. No native renderer capture or
	# gameplay can be activated by its controls. An explicit future review
	# should add identical-light matched camera harness after root approval.
	if not check("--everest-global-lod-review" in args and "--source-geometry-only" in args and "--everest-survey-relief" not in args and not OS.has_feature("web") and DisplayServer.get_name()=="headless" and arm in ["coarse","old30","measured_exact","measured_lod2m"] and not folder.is_empty() and not out.is_empty(),"explicit isolated source geometry-only review required"):
		quit(2);return
	if not check(FileAccess.get_sha256("res://assets/elevation/everest/everest_dem_30m.tres")==BASE_SHA,"original 30m resource changed"):
		quit(2);return
	var world:=GlobalReviewTerrain.new();world.arm=arm;var manifest:=read_pack(folder,world,arm)
	if failed or manifest.is_empty():quit(2);return
	var owner:=Node3D.new();get_root().add_child(owner);owner.add_child(world);world.build()
	if not check(world.check_error.is_empty() and world.fine.is_empty() and world.coarse.size()==64 and world.reports.size()==64 and world.find_children("*","PhysicsBody3D",true,false).is_empty() and get_nodes_in_group(EverestTerrain.COLLISION_GROUP).is_empty(),"global geometry allocated invalid/physical state"):
		quit(2);return
	if not check(world.visual_material.shader.resource_path=="res://shaders/everest_geospatial.gdshader" and not world.survey_relief_visual,"control material path changed"):
		quit(2);return
	var faces:=0;var verts:=0
	for label in world.reports:
		var r:Dictionary=world.reports[label];faces+=int(r["triangles"]);verts+=int(r["vertices"])
		if arm=="measured_lod2m":
			var expected:Dictionary=manifest["policies"]["2.0"]["tile_counts"][label]
			if not check(int(r["triangles"])==int(expected["triangles"]) and int(r["vertices"])==int(expected["vertices"]),"global mesh topology differs from offline proof "+String(label)):
				quit(2);return
	if arm=="old30" and not check(faces==131072,"original 30m control faces mismatch"):quit(2);return
	if arm=="measured_exact" and not check(faces==int(manifest["policies"]["0.0"]["triangles"]),"exact measured source faces mismatch"):quit(2);return
	var d:Dictionary={"arm":arm,"headless_source_geometry_only":true,"renderer_not_validated":true,"source_relative_only":true,"vertical_datum_unresolved":true,"physical_tiles":0,"scenic_tiles":64,"pack_sha256":PACK_SHA,"manifest_sha256":MANIFEST_SHA,"vertices":verts,"triangles":faces,"tiles":world.reports,"shader":world.visual_material.shader.resource_path}
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if not check(f!=null,"report write failed"):quit(2);return
	f.store_string(JSON.stringify(d,"  "));f.close();print("PASS isolated global source geometry ",arm);owner.queue_free();await process_frame;quit(0)
