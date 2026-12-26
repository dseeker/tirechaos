class_name HighlandPlayableCanopy
extends Node3D
## Separate opt-in source-positioned historic canopy gameplay experiment.
## Every rendered playable tree has conservative physical lower bark from all original LODs.
## Unmatched crown shapes and conflicts remain explicit unplaced source records.
const PLAN="res://assets/elevation/highland_historical_canopy_plan.json"
const PLAN_HASH="ff77a2084b7f6ae145c3a53da5a7ec402928d832668b9e9d8fdc0f19b1aaea17"
const TRUNKS="res://assets/elevation/highland_playable_tree_trunks.json"
const TRUNK_HASH="cc6165dfd9fd9bc61b3a32d3eec5edcdad47af2e3b54512fc94c00fb3bff039b"
const ROOT="res://assets/highland_playable_forest/"
const SOURCE_HASH="77179d39482b93da7e06dc3e2a26bcdf5eecec99251e175186c22c07fb74d088"
const IDS=["grey-alder","rowan","silver-birch","norway-spruce","scots-pine"]
const MAX_FULL=12
const MAX_MEDIUM=40
const MAX_TRIANGLES=2100000
const CELL=128.
const PHYSICS_RADIUS=180.
const PHYSICS_FORECAST_SEC=2.0
const PHYSICS_RETIRE_MARGIN=60.
var status:="uninitialized"
var models:Dictionary={}
var sites:Array=[]
var bodies:Dictionary={}
var groups:Dictionary={}
var rejected_shape:Array=[]
var rejected_conflict:Array=[]
var model_counts:Dictionary={}
var role_counts:Dictionary={}
var shape_count:=0
var active_shapes:=0
var peak_bodies:=0
var peak_active_shapes:=0
var activations:=0
var retirements:=0
var protected_radius:=PHYSICS_RADIUS
var source_physics_ids:Dictionary={}
var physics_material:PhysicsMaterial
var max_seat_error:=0.
var min_radius:=INF
var max_radius:=0.
var current_triangles:=0
var peak_triangles:=0
var lod_count:=[0,0,0]
var max_rebuild_ms:=0.
var setup_ms:=0.
var refresh:=0.
var focus:=Vector3.ZERO
var active:=false

static func allowed(w:Variant)->bool:
	return not OS.has_feature("web") and w!=null and w.regional_profile!=null and w.regional_profile.has_method("highland_survey_snapshot") and w.highland_survey_art!=null and w.highland_survey_art.observed and "--highland-playable-source-trees" in OS.get_cmdline_user_args()

func _read(path:String,hash:String)->Dictionary:
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=hash:return {}
	var result:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	return result if result is Dictionary else {}

func _fail(reason:String)->bool:
	status=reason
	return false

func _vec(v:Array)->Vector3:
	return Vector3(float(v[0]),float(v[1]),float(v[2]))

func _source_model(path:String,row:Dictionary)->Dictionary:
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(row.decoded_sha256):return {}
	var source:=load(path) as PackedScene
	if source==null:return {}
	var r:=source.instantiate() as Node3D
	var box:=AABB()
	var parts:Array=[]
	var tris:=0
	var textured:=0
	for n in r.find_children("*","MeshInstance3D",true,false):
		var mi:=n as MeshInstance3D
		if mi.mesh==null:continue
		var t:=mi.transform
		var anc:=mi.get_parent()
		while anc!=r:
			t=(anc as Node3D).transform*t
			anc=anc.get_parent()
		t=r.transform*t
		var b:=t*mi.mesh.get_aabb()
		box=b if parts.is_empty() else box.merge(b)
		var nt:=int(mi.mesh.get_faces().size()/3)
		tris+=nt
		for surface in mi.mesh.get_surface_count():
			var m:=mi.mesh.surface_get_material(surface) as BaseMaterial3D
			if m!=null and m.albedo_texture!=null:textured+=1
		parts.append({"mesh":mi.mesh,"pose":t,"tris":nt})
	r.free()
	if tris!=int(row.triangles_raw) or textured<2 or parts.size()<2:return {}
	return {"box":box,"parts":parts,"tris":tris,"textured":textured}

func setup(w:Variant)->bool:
	var start:=Time.get_ticks_usec()
	var p:Variant=w.regional_profile
	var art:Variant=w.highland_survey_art
	var plan:=_read(PLAN,PLAN_HASH)
	var src:=_read(ROOT+"NATIVE-SOURCES.json",SOURCE_HASH)
	var trunks:=_read(TRUNKS,TRUNK_HASH)
	if plan.is_empty() or src.is_empty() or trunks.is_empty():return _fail("missing pinned original source")
	if str(p.get("field").manifest.original_float32_le_sha256)!=str(plan.original_DTM_float32_sha256) or plan.records.size()!=478:return _fail("original DTM mismatch")
	for id in IDS:
		var lods:Array=[]
		var proof:Dictionary=trunks.models[id]
		for level in 3:
			var row:Dictionary={}
			for item in src.files:
				if item.model==id and int(item.lod)==level:row=item
			if row.is_empty() or str(row.decoded_sha256)!=str(proof.source_lod_sha256[level]):return _fail("source trunk/LOD manifest mismatch "+id)
			var m:=_source_model(ROOT+str(row.path),row)
			if m.is_empty():return _fail("actual native source model rejected "+str(row.path))
			lods.append(m)
		var box:AABB=lods[0].box
		if absf(box.end.y-float(proof.source_height_above_ground_m))>.003 or absf(sqrt(box.size.x*box.size.z)-float(proof.source_width_equivalent_m))>.004:return _fail("native source height or crown width mismatch")
		for seg in proof.solid_segments:
			if seg.verified_cross_sections!=75 or float(seg.source_radius_m)<=0.01 or float(seg.source_radius_m)>float(seg.minimum_sampled_horizontal_bark_clearance_m):return _fail("invalid conservative branch proof")
		models[id]={"lods":lods,"proof":proof}
	# Existing authored targets and rocks are retained. Historical crown roots
	# never shifted to make room; conflicting records remain unrepresented.
	var occupied:Array=[]
	for body in w.find_children("*","StaticBody3D",true,false):
		if body.has_meta("highland_survey_radius"):
			occupied.append(Vector3(body.position.x,body.position.z,float(body.get_meta("highland_survey_radius"))+.15))
	for child in w.targets.get_children():
		if child is Node3D:occupied.append(Vector3(child.position.x,child.position.z,2.6))
	occupied.append(Vector3(-12.,0.,5.))
	var seen:=0
	for row in plan.records:
		if row.outside_playable:continue
		seen+=1
		var q:=Vector2(float(row.world_xz[0]),float(row.world_xz[1]))
		var role:=int(row.observed_2024_class)
		if int(art.class_at(q))!=role or not Rect2(p.minimum,p.maximum-p.minimum).has_point(q):return _fail("source canopy class or coordinates changed")
		var h:=float(row.source_crown_height_p90_m)
		var width:=float(row.source_equiv_crown_width_m)
		var best:=""
		var cost:=INF
		var fit:=Vector3.ONE
		var options:=["norway-spruce","scots-pine"] if role==15 else ["grey-alder","rowan","silver-birch"]
		for id in options:
			var proof:Dictionary=models[id].proof
			var sy:=h/float(proof.source_height_above_ground_m)
			var sx:=width/float(proof.source_width_equivalent_m)
			var ratio:=sx/sy
			if ratio<.45 or ratio>(1.8 if role==15 else 2.):continue
			var rank:=absf(log(ratio))-(.1 if role==18 and id=="rowan" else 0.)
			if rank<cost:
				best=id
				cost=rank
				fit=Vector3(sx,sy,sx)
		if best.is_empty():
			rejected_shape.append(row.id)
			continue
		var y:float=p.height(q.x,q.y)
		var seat:float=w.surface_fx_height(q.x,q.y)
		if absf(y-float(row.source_dtm_y_m))>.003 or absf(seat-y)>.025:return _fail("physical source root seat mismatch "+str(row.id))
		var yaw:=float(int(row.source_row_col[0])*31+int(row.source_row_col[1])*71)*.021
		var basis:=Basis(Vector3.UP,yaw)*Basis.from_scale(fit)
		var root:=Vector3(q.x,seat,q.y)
		var pose:=Transform3D(basis,root)
		var trunk_extent:=0.
		var segments:Array=[]
		for seg in models[best].proof.solid_segments:
			var a:Vector3=basis*_vec(seg.a)
			var b:Vector3=basis*_vec(seg.b)
			var radius:=float(seg.source_radius_m)*minf(fit.x,fit.y)
			trunk_extent=maxf(trunk_extent,maxf(Vector2(a.x,a.z).length(),Vector2(b.x,b.z).length())+radius)
			segments.append({"a":a,"b":b,"radius":radius})
		var overlap:=false
		for obj in occupied:
			if q.distance_to(Vector2(obj.x,obj.y))<obj.z+trunk_extent:
				overlap=true
				break
		if overlap:
			rejected_conflict.append(row.id)
			continue
		for seg in segments:
			shape_count+=1
			min_radius=minf(min_radius,float(seg.radius))
			max_radius=maxf(max_radius,float(seg.radius))
		var cell:=Vector2i((q/CELL).floor())
		sites.append({"id":row.id,"model":best,"role":role,"pose":pose,"cell":cell,"source_height":h,"source_width":width,"source_seat":y,"physical_seat":seat,"fit":fit,"segments":segments})
		max_seat_error=maxf(max_seat_error,absf(seat-y))
		model_counts[best]=int(model_counts.get(best,0))+1
		role_counts[str(role)]=int(role_counts.get(str(role),0))+1
	if seen!=398 or rejected_shape.size()!=10 or sites.size()+rejected_shape.size()+rejected_conflict.size()!=398 or sites.size()<360:return _fail("source site accounting")
	# Source descriptors persist for all trees; physical StaticBody3D nodes
	# resident wherever an actual tire/debris can reach in the streamed world.
	# Do not preallocate hundreds of unrelated Jolt bodies before tire creation:
	# preserve existing solver ordering in unvisited terrain.
	physics_material=PhysicsMaterial.new()
	physics_material.friction=.82
	physics_material.bounce=.12
	active=true
	status="verified predictive resident physical historical source crown proxies"
	focus=Vector3(-12.,p.height(-12.,0.),0.)
	_rebuild(focus)
	sync(focus,Vector3.ZERO)
	setup_ms=float(Time.get_ticks_usec()-start)/1000.
	return true

func _activate(site:Dictionary)->void:
	var body:=StaticBody3D.new()
	body.name=str(site.id)
	body.add_to_group("terrain_obstacle")
	body.add_to_group("highland_source_tree")
	body.set_meta("scenery_kind","tree")
	body.set_meta("source_canopy_id",site.id)
	body.set_meta("source_canopy_role",site.role)
	body.collision_layer=1
	body.collision_mask=4|8
	body.physics_material_override=physics_material
	body.position=site.pose.origin
	for seg in site.segments:
		var a:Vector3=seg.a
		var b:Vector3=seg.b
		var axis:Vector3=(b-a).normalized()
		var shape:=CylinderShape3D.new()
		shape.radius=float(seg.radius)
		shape.height=a.distance_to(b)
		var node:=CollisionShape3D.new()
		node.shape=shape
		node.transform=Transform3D(Basis(Quaternion(Vector3.UP,axis)),(a+b)*.5)
		body.add_child(node)
		active_shapes+=1
	add_child(body)
	bodies[site.id]=body
	source_physics_ids[site.id]=true
	activations+=1
	peak_bodies=maxi(peak_bodies,bodies.size())
	peak_active_shapes=maxi(peak_active_shapes,active_shapes)

func sync(p:Vector3,v:Vector3=Vector3.ZERO)->void:
	focus=p
	if not active:return
	var a:=Vector2(p.x,p.z)
	var vel:=Vector2(v.x,v.z)
	var b:=a+vel*PHYSICS_FORECAST_SEC
	protected_radius=PHYSICS_RADIUS+minf(180.,vel.length())
	for site in sites:
		var origin:Vector3=site.pose.origin
		var q:=Vector2(origin.x,origin.z)
		var distance:=q.distance_to(Geometry2D.get_closest_point_to_segment(q,a,b)) if a.distance_squared_to(b)>.0001 else q.distance_to(a)
		if distance<=protected_radius and not bodies.has(site.id):
			_activate(site)
		elif distance>protected_radius+PHYSICS_RETIRE_MARGIN and bodies.has(site.id):
			var old:StaticBody3D=bodies[site.id]
			active_shapes-=old.get_child_count()
			remove_child(old)
			old.queue_free()
			bodies.erase(site.id)
			retirements+=1

func _process(delta:float)->void:
	if not active:return
	refresh+=delta
	if refresh<.45:return
	refresh=0.
	var c:=get_viewport().get_camera_3d()
	_rebuild(c.global_position if c!=null else focus)

func _key(site:Dictionary,level:int)->String:
	var c:Vector2i=site.cell
	return "%d:%d:%s:%d"%[c.x,c.y,str(site.model),level]

func _rebuild(camera:Vector3)->void:
	var start:=Time.get_ticks_usec()
	var ranked:Array=[]
	for i in sites.size():
		var pos:Vector3=sites[i].pose.origin
		ranked.append({"i":i,"d":minf(pos.distance_to(camera),pos.distance_to(focus))})
	ranked.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.d<b.d)
	var counts:=[0,0,0]
	var cost:=0
	# All source models start at original low LOD; genuine full/medium upgrades
	# are allocated by distance to camera or actual tire with explicit budget.
	for site in sites:cost+=int(models[site.model].lods[2].tris)
	if cost>MAX_TRIANGLES:
		push_error("source base forest triangle budget")
		return
	var desired:Dictionary={}
	for r in ranked:
		var site:Dictionary=sites[r.i]
		var base:=int(models[site.model].lods[2].tris)
		var level:=2
		if r.d<85. and counts[0]<MAX_FULL and cost-base+int(models[site.model].lods[0].tris)<=MAX_TRIANGLES:level=0
		elif r.d<220. and counts[1]<MAX_MEDIUM and cost-base+int(models[site.model].lods[1].tris)<=MAX_TRIANGLES:level=1
		counts[level]+=1
		cost+=int(models[site.model].lods[level].tris)-base
		var key:=_key(site,level)
		if not desired.has(key):desired[key]={"ids":[],"model":site.model,"level":level}
		desired[key].ids.append(r.i)
	for key in groups.keys():
		if not desired.has(key):
			_remove_group(key)
	for key in desired:
		var d:Dictionary=desired[key]
		d.ids.sort()
		if groups.has(key) and groups[key].ids==d.ids:continue
		if groups.has(key):_remove_group(key)
		var lod:Dictionary=models[d.model].lods[d.level]
		var nodes:Array=[]
		for part in lod.parts:
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=part.mesh
			mm.instance_count=d.ids.size()
			for i in d.ids.size():mm.set_instance_transform(i,sites[d.ids[i]].pose*part.pose)
			var node:=MultiMeshInstance3D.new()
			node.multimesh=mm
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d.level<2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			nodes.append(node)
		groups[key]={"nodes":nodes,"ids":d.ids}
	current_triangles=cost
	peak_triangles=maxi(peak_triangles,cost)
	lod_count=counts
	max_rebuild_ms=maxf(max_rebuild_ms,float(Time.get_ticks_usec()-start)/1000.)

func _remove_group(key:String)->void:
	for node in groups[key].nodes:
		remove_child(node)
		node.queue_free()
	groups.erase(key)

func snapshot()->Dictionary:
	return {"status":status,"active":active,"source_plan_hash":PLAN_HASH,"trunk_proof_hash":TRUNK_HASH,"playable_source_records":398,"actual_playable_physical_tree_proxies":sites.size(),"source_physical_collider_recipes":sites.size(),"actual_live_collision_bodies":bodies.size(),"source_trunk_collision_shape_recipes":shape_count,"actual_live_trunk_collision_shapes":active_shapes,"peak_live_collision_bodies":peak_bodies,"peak_live_collision_shapes":peak_active_shapes,"unique_source_resident_ids":source_physics_ids.size(),"activations":activations,"retirements":retirements,"current_protected_radius_m":protected_radius,"predictive_forecast_seconds":PHYSICS_FORECAST_SEC,"unmatched_source_shape_ids":rejected_shape,"source_conflict_ids":rejected_conflict,"source_role_counts":role_counts,"original_model_counts":model_counts,"max_physical_source_seat_delta_m":max_seat_error,"min_trunk_radius_m":min_radius,"max_trunk_radius_m":max_radius,"current_source_triangles":current_triangles,"peak_source_triangles":peak_triangles,"lod_counts":lod_count,"visual_cell_groups":groups.size(),"max_rebuild_ms":max_rebuild_ms,"setup_ms":setup_ms}
