class_name IrishDingleCLowHabitat
extends Node3D
## Actual C source low botanical layer. Only grass, flowers and juvenile
## flexible sedges <= .18m, not a collisionless substitute for physical trees,
## fences, rocks or hedge obstacles. Fixed geographic source roots; camera
## only streams deterministic cells after actual shader distance fade.
const ID:=&"irish_actual_dingle_c_low_flora_review"
const ROOT:="res://assets/models/irish_mosaic/"
const CELL:=8.
const GRID:=7
const LOAD_RADIUS:=32.
const LOD_NEAR:=12.
const LOD_FAR:=20.
const MAX_TRIANGLES:=2900000
const MAX_HEIGHT:=.18
const SOURCE_MODELS:=[["lawn-tufts",1,1024],["meadow-grass-patch",2,304],["wildflower-patch",2,500],["sedge-tuft",2,280]]
var world:Node3D
var authority:IrishDingleCSurfaceHabitat
var catalog:Array[Dictionary]=[]
var materials:Array[ShaderMaterial]=[]
var live:Dictionary={}
var clock:=0.
var previous_key:=Vector2i(-99999,-99999)
var live_roots:=0
var live_triangles:=0
var peak_roots:=0
var peak_triangles:=0
var source_ok:=false
var source_failure:=""
var habitat:=FastNoiseLite.new()
var tread_step:=Callable()
var tread_snapshot:=Callable()
var photo_sward:IrishDingleCPhotoSward

static func allowed(a:IrishDingleCSurfaceHabitat)->bool:
	return a!=null and a.source_ok and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

func configure(land:Node3D,a:IrishDingleCSurfaceHabitat,initial_center:=Vector2(-12.,0.))->bool:
	if not allowed(a) or land.regional_profile!=a.profile:return false
	world=land;authority=a
	habitat.seed=443600+602500;habitat.frequency=.075;habitat.fractal_octaves=3
	for row in SOURCE_MODELS:
		if not _catalog(str(row[0]),int(row[1]),int(row[2])):
			source_failure="actual imported low plant source missing";catalog.clear();materials.clear();return false
	source_ok=true
	if ExperimentalFeatures.runtime_requested(IrishDingleCPhotoSward.ID):
		photo_sward=IrishDingleCPhotoSward.new();photo_sward.name="ActualDingleCPhotoSward";add_child(photo_sward)
		if not photo_sward.configure(world,authority,initial_center):
			source_failure=photo_sward.source_failure;remove_child(photo_sward);photo_sward.queue_free();photo_sward=null;source_ok=false;return false
		materials.append_array(photo_sward.materials)
	_sync(initial_center if is_instance_valid(photo_sward) else Vector2(-12.,0.))
	set_process(source_ok)
	return source_ok

func _catalog(asset:String,lod:int,expected_faces:int)->bool:
	var path:=ROOT+asset+"/%s_lod%d.glb"%[asset,lod]
	if not ResourceLoader.exists(path):return false
	var scene:=load(path) as PackedScene
	if scene==null:return false
	var root:=scene.instantiate();var parts:Array[Dictionary]=[];var first:=true;var bounds:=AABB()
	for mi:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		var pose:=mi.transform;var parent:=mi.get_parent() as Node3D
		while parent!=null and parent!=root:
			pose=parent.transform*pose;parent=parent.get_parent() as Node3D
		var box:=pose*mi.mesh.get_aabb()
		bounds=box if first else bounds.merge(box);first=false
		parts.append({"mesh":mi.mesh,"pose":pose})
	var center:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	if first or bounds.size.y<.01:root.free();return false
	var out:=ArrayMesh.new();var local_materials:Array[ShaderMaterial]=[]
	for row in parts:
		var mesh:Mesh=row.mesh;var pose:Transform3D=row.pose;var nb:=pose.basis.inverse().transposed()
		for i in mesh.get_surface_count():
			var source_mat:=mesh.surface_get_material(i) as StandardMaterial3D
			if source_mat==null or source_mat.albedo_texture==null:root.free();return false
			var data:=mesh.surface_get_arrays(i);var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL] if data[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
			var tg:PackedFloat32Array=data[Mesh.ARRAY_TANGENT] if data[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			for j in v.size():
				v[j]=pose*v[j]-center
				if j<n.size():n[j]=(nb*n[j]).normalized()
				if j*4+3<tg.size():
					var t:Vector3=(pose.basis*Vector3(tg[j*4],tg[j*4+1],tg[j*4+2])).normalized()
					tg[j*4]=t.x;tg[j*4+1]=t.y;tg[j*4+2]=t.z
			data[Mesh.ARRAY_VERTEX]=v
			if not n.is_empty():data[Mesh.ARRAY_NORMAL]=n
			if not tg.is_empty():data[Mesh.ARRAY_TANGENT]=tg
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/irish_lush_pasture.gdshader")
			mat.set_shader_parameter("leaf_color",source_mat.albedo_texture)
			mat.set_shader_parameter("has_normal",source_mat.normal_texture!=null)
			if source_mat.normal_texture!=null:mat.set_shader_parameter("leaf_normal",source_mat.normal_texture)
			mat.set_shader_parameter("source_tint",source_mat.albedo_color)
			mat.set_shader_parameter("source_roughness",source_mat.roughness)
			mat.set_shader_parameter("height_m",bounds.size.y)
			mat.set_shader_parameter("bend_response",.66 if asset=="sedge-tuft" else .42)
			mat.set_shader_parameter("lod_near",LOD_NEAR);mat.set_shader_parameter("lod_far",LOD_FAR)
			out.surface_set_material(out.get_surface_count()-1,mat);local_materials.append(mat)
	root.free()
	var faces:=out.get_faces().size()/3
	if faces!=expected_faces or out.get_surface_count()==0:return false
	materials.append_array(local_materials)
	catalog.append({"mesh":out,"source":path,"height":bounds.size.y,"footprint":Vector2(bounds.size.x,bounds.size.z),"triangles":faces})
	return true

func _key(p:Vector2)->Vector2i:return Vector2i((p/CELL).floor())
func _center(key:Vector2i)->Vector2:return (Vector2(key)+Vector2.ONE*.5)*CELL

func _native_seat(p:Vector2,half:Vector2,yaw:float)->Dictionary:
	if world.surface_kind(p.x,p.y)!="GRASS" or world.in_lake(p.x,p.y):return {}
	var y:float=world.surface_fx_height(p.x,p.y);var normal:Vector3=world.normal_at(p.x,p.y)
	if not is_finite(y) or not normal.is_finite() or normal.y<.84:return {}
	var direction:=Vector2.from_angle(yaw);var side:=direction.orthogonal();var gap:=0.
	for x in [-1.,0.,1.]:
		for z in [-1.,0.,1.]:
			var q:=p+direction*half.x*float(x)+side*half.y*float(z)
			if world.in_lake(q.x,q.y) or world.surface_kind(q.x,q.y)!="GRASS":return {}
			var actual:float=world.surface_fx_height(q.x,q.y)
			if not is_finite(actual):return {}
			var d:=q-p;var plane:=y-(normal.x*d.x+normal.z*d.y)/normal.y
			gap=maxf(gap,plane-actual)
	if gap>.035:return {}
	var along:=Vector3(direction.x,0.,direction.y).slide(normal).normalized()
	if along.length_squared()<.75:return {}
	var basis:=Basis(along,normal,along.cross(normal).normalized())
	return {"basis":basis,"y":y,"embed":.008+gap,"normal":normal}

func plan(key:Vector2i)->Array[Dictionary]:
	# Actual source-derived native class rules determine plant species and
	# density, not tire trajectory, camera framing, score or arbitrary lanes.
	var rows:Array[Dictionary]=[]
	if not source_ok:return rows
	var rng:=RandomNumberGenerator.new()
	rng.seed=341528+key.x*73856093+key.y*19349663
	var base:=Vector2(key)*CELL
	for x in GRID:
		for z in GRID:
			var p:=base+Vector2(x+rng.randf_range(.15,.85),z+rng.randf_range(.15,.85))*CELL/float(GRID)
			var chance:=rng.randf();var selector:=rng.randf();var size:=rng.randf();var yaw:=rng.randf()*TAU
			var support:=authority.source_support(p)
			if support.is_empty():continue
			var c:int=support.source_class
			if c not in IrishDingleCSurfaceHabitat.PHYSICAL_GRASS:continue
			var lush:=.5+.5*habitat.get_noise_2d(p.x,p.y)
			var density:=clampf(.62+.26*lush,.60,.90)
			if c==8:density*=.86
			if chance>density:continue
			var role:=0
			if c==8 and selector<.26:role=1
			elif c==22 and selector<.30:role=3
			elif selector>.965 and lush>.52:role=2
			var m:Dictionary=catalog[role]
			# Actual imported source patch in native metres; clamp only flexible
			# low flora height, uniformly preserving source leaf shape. No
			# tall field walls or collisionless woody source actors added.
			var scale:=lerpf(.86,1.08,size) if role==0 else lerpf(.14,.20,size)
			scale=minf(scale,MAX_HEIGHT/maxf(.01,float(m.height)))
			var half:Vector2=Vector2(m.footprint)*scale*.5
			if not authority.exact_grass_footprint(p,half,yaw):continue
			var seat:=_native_seat(p,half,yaw)
			if seat.is_empty():continue
			var seat_basis:Basis=seat.basis
			var tr:=Transform3D(seat_basis.scaled(Vector3.ONE*scale),Vector3(p.x,float(seat.y)-float(seat.embed),p.y))
			rows.append({"p":p,"source_oid":int(support.source_oid),"source_class":c,"role":role,"pose":tr,"source":m.source,"triangles":int(m.triangles),"seat_y":float(seat.y),"embed":float(seat.embed),"height":float(m.height)*scale})
	return rows

func _process(dt:float)->void:
	if not source_ok:return
	clock+=dt
	# Pure source/asset fixtures deliberately bind no solver observer.
	# Production world requires the explicit actual owner callback.
	if not tread_step.is_valid():
		for mat in materials:mat.set_shader_parameter("wind_clock",clock)
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	var p:=world.to_local(camera.global_position)
	var center:=Vector2(p.x,p.z)
	if is_instance_valid(photo_sward):
		if not photo_sward.sync(center):source_failure=photo_sward.source_failure;source_ok=false;return
	if _key(center)!=previous_key:_sync(center)

func bind_actual_tread_observer(step_callback:Callable,snapshot_callback:Callable)->bool:
	# Production MountainWorld owns the actual audited IrishLushPasture
	# instance; no replacement, heuristic support or fixture stub.
	if not source_ok or not step_callback.is_valid() or not snapshot_callback.is_valid():return false
	tread_step=step_callback;tread_snapshot=snapshot_callback
	return true

func observe_actual_tread(dt:float,tire_position:Vector3,tire_motion:float)->void:
	if source_ok and tread_step.is_valid():tread_step.call(dt,tire_position,tire_motion)

func _sync(center:Vector2)->void:
	if is_instance_valid(photo_sward) and not photo_sward.sync(center):source_failure=photo_sward.source_failure;source_ok=false;return
	var key:=_key(center);previous_key=key
	var wanted:Dictionary={}
	var origin:=_center(key)
	for x in range(-4,5):
		for z in range(-4,5):
			var k:=key+Vector2i(x,z)
			if _center(k).distance_to(origin)>LOAD_RADIUS:continue
			if Rect2(Vector2(k)*CELL,Vector2.ONE*CELL).intersects(Rect2(IrishDingleCSurfaceHabitat.MINIMUM,IrishDingleCSurfaceHabitat.MAXIMUM-IrishDingleCSurfaceHabitat.MINIMUM)):wanted[k]=true
	# Unload only beyond source shader's actual fade distance + tile
	# radius/motion margin. Source roots always deterministic; no quality
	# downgrades or camera-dependent geographic placement.
	for k in live.keys():
		if wanted.has(k):continue
		var old:Dictionary=live[k];remove_child(old.node);old.node.queue_free();live_roots-=int(old.roots);live_triangles-=int(old.triangles);live.erase(k)
	for k in wanted:
		if live.has(k):continue
		var rows:=plan(k)
		if is_instance_valid(photo_sward):
			# Preserve exact original flower/pollinator plan and flexible sedges.
			# Photo blades replace only the visually fern-like lawn/meadow cards.
			var remaining:Array[Dictionary]=[]
			for row in rows:
				if int(row.role) in [2,3]:remaining.append(row)
			rows=remaining
		if rows.is_empty():continue
		var triangles:=0
		for row in rows:triangles+=int(row.triangles)
		if live_triangles+triangles>MAX_TRIANGLES:
			# Bound is an independent source assertion, never silent spatial
			# density reduction by skipping a partially built tile.
			source_failure="fixed low flora geometry budget exceeded";_clear();source_ok=false;return
		var tile:=Node3D.new();tile.name="ActualCMeadow_%d_%d"%[k.x,k.y];add_child(tile)
		var groups:Dictionary={}
		for row in rows:
			var role:int=row.role
			if not groups.has(role):groups[role]=[]
			groups[role].append(row)
		for role in groups:
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=catalog[role].mesh;mm.instance_count=groups[role].size()
			var bounds:=AABB()
			for i in groups[role].size():
				var tr:Transform3D=groups[role][i].pose;mm.set_instance_transform(i,tr)
				var box:=tr*mm.mesh.get_aabb();bounds=box if i==0 else bounds.merge(box)
			mm.custom_aabb=bounds.grow(.12)
			var node:=MultiMeshInstance3D.new();node.name="SourceRole_%d"%role;node.multimesh=mm;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;tile.add_child(node)
		live[k]={"node":tile,"roots":rows.size(),"triangles":triangles,"rows":rows}
		live_roots+=rows.size();live_triangles+=triangles
	peak_roots=maxi(peak_roots,live_roots);peak_triangles=maxi(peak_triangles,live_triangles)

func _clear()->void:
	for row in live.values():remove_child(row.node);row.node.queue_free()
	live.clear();live_roots=0;live_triangles=0

func snapshot()->Dictionary:
	var counts:Dictionary={};var ids:Dictionary={}
	for tile in live.values():
		for row in tile.rows:
			counts[str(row.source_class)]=int(counts.get(str(row.source_class),0))+1
			ids[int(row.source_oid)]=true
	return {"source_ok":source_ok,"source_failure":source_failure,"actual_source":authority.macro_receipt() if authority!=null else {},"source_class_counts":counts,"actual_source_polygon_count":ids.size(),"actual_roots":live_roots,"actual_live_tiles":live.size(),"actual_triangles":live_triangles,"peak_roots":peak_roots,"peak_triangles":peak_triangles,"fixed_triangle_cap":MAX_TRIANGLES,"max_flexible_height_m":MAX_HEIGHT,"actual_new_colliders":0,"physics_or_score_writes":0,"source_meshes":SOURCE_MODELS,"actual_tread_observer_bound":tread_step.is_valid() and tread_snapshot.is_valid(),"actual_solver_tread":tread_snapshot.call() if tread_snapshot.is_valid() else {},"photo_sward":photo_sward.snapshot() if is_instance_valid(photo_sward) else {}}
