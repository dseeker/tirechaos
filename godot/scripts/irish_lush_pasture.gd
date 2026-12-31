class_name IrishLushPasture
extends RefCounted
## Dense true-scale source patches rather than isolated twig models.
## Only read actual terrain/contact; never create a physics node.
const ID:=&"irish_lush_pasture"
const DETAIL:=&"irish_pasture_render_detail"
const ROOT:="res://assets/models/irish_mosaic/"
var owner:Node3D
var world:Node3D
var low:=false
var detail:=false
var base_lawn_id:=-1
var high_lawn_id:=-1
var upgraded_cells:=0
var peak_upgraded_cells:=0
var field:=preload("res://scripts/irish_habitat_mosaic_field.gd").new()
var clock:=0.0
var history:Array[Dictionary]=[]
var last_contact:=Vector2.INF
var last_motion_clock:=-10.0
var material_rows:Array[ShaderMaterial]=[]
var actual_solver_support_frames:=0
var current_solver_support:=false
var current_contact:=Vector3.INF
var current_width_m:=0.0
var current_impulse_ns:=0.0
var active_segment_count:=0

func configure(meadow:Node3D,land:Node3D,small_budget:bool)->bool:
	owner=meadow;world=land;low=small_budget
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	if not field.configure(world):return false
	var lod:=2 if low else 1
	detail=ExperimentalFeatures.runtime_requested(DETAIL) and ExperimentalFeatures.unavailable_reason(DETAIL).is_empty()
	if not _catalog("lawn-tufts",lod,0):return false
	base_lawn_id=int(owner.roles[0][0])
	if detail and not low:
		if not _catalog("lawn-tufts",0,0):return false
		high_lawn_id=int(owner.roles[0][-1])
	return _catalog("meadow-grass-patch",2,1) and _catalog("wildflower-patch",2,2) and _catalog("sedge-tuft",2,3)

func _catalog(asset:String,lod:int,role:int)->bool:
	var path:=ROOT+asset+"/%s_lod%d.glb"%[asset,lod]
	if not ResourceLoader.exists(path):return false
	var scene:=load(path) as PackedScene
	if scene==null:return false
	var source:=scene.instantiate()
	var variants:=source.find_children("*","MeshInstance3D",true,false)
	if variants.is_empty():source.free();return false
	var combined:=ArrayMesh.new()
	# Multiple source mesh nodes (e.g. actual floral leaves/flowers) share
	# one patch root. Source local transforms are kept, not recentered individually.
	var bounds:=AABB();var first:=true
	var meshes:Array[Dictionary]=[]
	for child in variants:
		var mi:=child as MeshInstance3D
		if mi==null or mi.mesh==null:continue
		var pose:=Transform3D.IDENTITY
		var cur:Node=mi
		while is_instance_valid(cur) and cur!=source:
			if cur is Node3D:pose=(cur as Node3D).transform*pose
			cur=cur.get_parent()
		var box:=pose*mi.mesh.get_aabb()
		bounds=box if first else bounds.merge(box);first=false
		meshes.append({"mesh":mi.mesh,"pose":pose})
	var base:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var height:=bounds.size.y
	for row in meshes:
		var mesh:Mesh=row.mesh
		var pose:Transform3D=row.pose
		var normal_basis:=pose.basis.inverse().transposed()
		for i in mesh.get_surface_count():
			var source_mat:=mesh.surface_get_material(i) as StandardMaterial3D
			if source_mat==null or source_mat.albedo_texture==null:source.free();return false
			var a:=mesh.surface_get_arrays(i)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
			var tg:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
			for j in v.size():
				v[j]=pose*v[j]-base
				if j<n.size():n[j]=(normal_basis*n[j]).normalized()
				if j*4+3<tg.size():
					var t:Vector3=(pose.basis*Vector3(tg[j*4],tg[j*4+1],tg[j*4+2])).normalized()
					tg[j*4]=t.x;tg[j*4+1]=t.y;tg[j*4+2]=t.z
			a[Mesh.ARRAY_VERTEX]=v
			if not n.is_empty():a[Mesh.ARRAY_NORMAL]=n
			if not tg.is_empty():a[Mesh.ARRAY_TANGENT]=tg
			var source_lods:Dictionary={}
			if detail and asset=="lawn-tufts" and lod==0:
				var importer:=ImporterMesh.from_mesh(mesh)
				for k in importer.get_surface_lod_count(i):
					var threshold:=importer.get_surface_lod_size(i,k)
					var indices:=importer.get_surface_lod_indices(i,k)
					if threshold>0.0 and indices.size()>=3:source_lods[threshold]=indices
			combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],source_lods)
			var material:=ShaderMaterial.new()
			material.shader=preload("res://shaders/irish_pasture_blended.gdshader") if detail else preload("res://shaders/irish_lush_pasture.gdshader")
			if detail:
				material.set_shader_parameter("ground_short",load("res://assets/terrain/short_grass_albedo.jpg"))
				material.set_shader_parameter("ground_lush",load("res://assets/irish_meadow_material/grass001_albedo.jpg"))
				material.set_shader_parameter("ground_blend",.60 if asset=="lawn-tufts" else (.27 if asset=="meadow-grass-patch" else .13))
				material.set_shader_parameter("normal_up",.82 if asset=="lawn-tufts" else (.50 if asset=="meadow-grass-patch" else .31))
				material.set_shader_parameter("normal_strength",.34 if asset=="lawn-tufts" else (.57 if asset=="meadow-grass-patch" else .78))
			material.set_shader_parameter("leaf_color",source_mat.albedo_texture)
			material.set_shader_parameter("has_normal",source_mat.normal_texture!=null)
			if source_mat.normal_texture!=null:material.set_shader_parameter("leaf_normal",source_mat.normal_texture)
			material.set_shader_parameter("source_tint",source_mat.albedo_color)
			material.set_shader_parameter("source_roughness",source_mat.roughness)
			material.set_shader_parameter("height_m",height)
			material.set_shader_parameter("bend_response",.45 if role==0 else .7)
			material.set_shader_parameter("lod_near",10.0 if low else 12.0)
			material.set_shader_parameter("lod_far",13.0 if low else 16.0)
			combined.surface_set_material(combined.get_surface_count()-1,material)
			# Source normal texture and alpha .5 preserved, no extra dark AO.
			material_rows.append(material)
	source.free()
	if combined.get_surface_count()==0:return false
	var tris:=floori(float(combined.get_faces().size())/3.0)
	owner.roles[role].append(owner.models.size())
	owner.models.append({"mesh":combined,"role":role,"triangles":tris,"height":height,"source":path,"variant":"source_patch","footprint_m":Vector2(bounds.size.x,bounds.size.z)})
	return true

func _patch_pose(p:Vector2,yaw:float,scale:Vector3)->Transform3D:
	var n:Vector3=world.normal_at(p.x,p.y).normalized()
	var x:Vector3=(Vector3.RIGHT-n*n.x).normalized()
	var z:=x.cross(n).normalized()
	var body:=Basis(x,n,z).rotated(n,yaw).scaled(scale)
	var elevation:float=world.surface_fx_height(p.x,p.y)-.008
	return Transform3D(body,Vector3(p.x,elevation,p.y))

func _safe_patch(p:Vector2,radius:float,transitional_dirt:bool=false)->bool:
	if not owner._safe(p):
		if not transitional_dirt or not detail:return false
		if not Rect2(owner.profile.minimum+Vector2.ONE,owner.profile.dimensions()-Vector2.ONE*2.0).has_point(p):return false
		if world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)!="DIRT" or world.earth_exposure(p.x,p.y)>.71 or world.normal_at(p.x,p.y).y<.83:return false
		for v:Vector3 in owner.clearance.get(owner._key(p,8.0),[]):
			if p.distance_squared_to(Vector2(v.x,v.y))<v.z*v.z:return false
		if not is_finite(world.surface_fx_height(p.x,p.y)):return false
	# True wet banks: reject source footprints that overhang actual water.
	for sign_v in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
		var q:Vector2=p+sign_v*radius
		if world.in_lake(q.x,q.y) or world.normal_at(q.x,q.y).y<.78:return false
	return true

func plan(key:Vector2i)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=341528+key.x*73856093+key.y*19349663
	var origin:=Vector2(key)*8.0
	var rows:Array[Dictionary]=[]
	var floral:Array[Vector2]=[]
	var tris:=0
	var ids:Array=owner.roles[0]
	var pitch:=1.0
	# Genuine 1m grassy patches at source metre scale with tiny world-stable
	# offset and near-contiguous footprints. Terrain macro color fills real gaps.
	for i in 8:
		for j in 8:
			var jitter:=.12 if detail else .075
			var p:=origin+Vector2(float(i)+.5,float(j)+.5)*pitch+Vector2(rng.randf_range(-jitter,jitter),rng.randf_range(-jitter,jitter))
			var h:Color=field.sample(p,false)
			var yaw:=float(rng.randi_range(0,3))*PI*.5+rng.randf_range(-.10,.10)
			var scale:=Vector3(rng.randf_range(.98,1.08),rng.randf_range(.91,1.04),rng.randf_range(.98,1.08))
			var density:=clampf(.66+h.r*.43,.78,.99)
			var transitional:=false
			if detail:
				var exposure:float=world.earth_exposure(p.x,p.y)
				transitional=world.surface_kind(p.x,p.y)=="DIRT" and exposure<=.71
				if transitional:
					# Sparse natural grass roots break hard physical soil bands,
					# actual DIRT friction remains untouched and high-exposure
					# bare soil is deliberately not concealed.
					density=lerpf(.72,.18,smoothstep(.57,.71,exposure))
					scale*=Vector3(rng.randf_range(.63,.85),rng.randf_range(.70,.94),rng.randf_range(.63,.85))
				else:
					scale*=Vector3(rng.randf_range(1.02,1.12),rng.randf_range(.94,1.04),rng.randf_range(1.02,1.12))
				yaw+=rng.randf_range(-.35,.35)
			if rng.randf()>density or not _safe_patch(p,.52*maxf(scale.x,scale.z) if detail else .52,transitional):continue
			var id:int=ids[0]
			rows.append({"id":id,"pose":_patch_pose(p,yaw,scale),"p":p,"bank":false})
			tris+=int(owner.models[id].triangles)
	# Botanical communities are islands in favorable side/wet habitats,
	# not tall bunches in the central launch fan.
	for i in (3 if low else 6):
		var p:=origin+Vector2(rng.randf_range(.8,7.2),rng.randf_range(.8,7.2))
		var h:Color=field.sample(p,false)
		var bank:bool=h.b>.28
		var flank:=p.x>48.0 or absf(p.y)>17.0
		var role:=3 if bank else (1 if flank and h.a>.6 else 2)
		if (role==1 and not flank) or (role==2 and h.a<(.22 if detail else .32)) or not _safe_patch(p,.72):continue
		var size:=rng.randf_range(.78,1.02)
		if role==2 and not flank:size*=.68
		var id:int=owner.roles[role][0]
		rows.append({"id":id,"pose":_patch_pose(p,rng.randf()*TAU,Vector3.ONE*size),"p":p,"bank":bank})
		tris+=int(owner.models[id].triangles)
		if role==2:floral.append(p)
	return {"records":rows,"triangles":tris,"flowers":floral}

func _swap_lawn_tier(key:Vector2i,to_id:int)->bool:
	var d:Dictionary=owner.live[key]
	var from_id:=high_lawn_id if bool(d.get("high_lawn",false)) else base_lawn_id
	if from_id==to_id:return true
	var changed:=0
	for child in d.node.find_children("short_turf_*","MultiMeshInstance3D",true,false):
		var node:=child as MultiMeshInstance3D
		if node==null or node.multimesh.mesh!=owner.models[from_id].mesh:continue
		changed+=node.multimesh.instance_count
		node.multimesh.mesh=owner.models[to_id].mesh
		node.name="short_turf_"+str(to_id)
	if changed<=0:return false
	var delta:=changed*(int(owner.models[to_id].triangles)-int(owner.models[from_id].triangles))
	d.tris=int(d.tris)+delta;owner.live_triangles+=delta
	d["high_lawn"]=to_id==high_lawn_id
	if delta<0:owner.blocked.clear()
	for row in d.records:
		if int(row.id)==from_id:row.id=to_id
	return true

func refresh_tiers(center:Vector2)->void:
	if not detail or high_lawn_id<0:return
	# Keep exact root transforms and provider meter scale. Source imported LOD
	# index sets preserve leaf geometry; cell hysteresis swaps only at distance.
	upgraded_cells=0
	var wanted:Array[Vector2i]=[]
	for key:Vector2i in owner.live:
		var d:Dictionary=owner.live[key]
		var distance:=Vector2(owner._mid(key)).distance_to(center)
		if bool(d.get("high_lawn",false)):
			if distance>13.0:
				if not _swap_lawn_tier(key,base_lawn_id):upgraded_cells+=1
			else:upgraded_cells+=1
		elif distance<8.5:wanted.append(key)
	wanted.sort_custom(func(a,b):return Vector2(owner._mid(a)).distance_squared_to(center)<Vector2(owner._mid(b)).distance_squared_to(center))
	for key in wanted:
		var d:Dictionary=owner.live[key];var roots:=0
		for row in d.records:
			if int(row.id)==base_lawn_id:roots+=1
		var increase:=roots*(int(owner.models[high_lawn_id].triangles)-int(owner.models[base_lawn_id].triangles))
		if roots>0 and int(owner.live_triangles)+increase<=int(owner._max_triangles()):
			if _swap_lawn_tier(key,high_lawn_id):upgraded_cells+=1
	peak_upgraded_cells=maxi(peak_upgraded_cells,upgraded_cells)

func detail_snapshot()->Dictionary:
	return {"active":detail,"source_lawn_lod0_cells":upgraded_cells,"peak_source_lawn_lod0_cells":peak_upgraded_cells,"source_model_id":high_lawn_id,"physics_or_score_writes":0}

func step(dt:float,tire_position:Vector3,motion:float)->void:
	clock+=dt
	var game:Node=world.get_parent()
	var supported:=0.0
	var axle:=Vector2(0,1)
	var half_width:=.025
	var half_length:=.05
	var actual_point:=tire_position
	current_solver_support=false;current_contact=Vector3.INF;current_width_m=0.0;current_impulse_ns=0.0
	# The force integrator already owns real solver ground manifolds.
	# Observe actual world.surface contact, never infer contact from
	# analytic slope or alter physics state. Only real tread contact
	# creates a memory segment; no airborne interpolation.
	if motion>.005 and is_instance_valid(game) and game.has_method("effective_spec"):
		var spec:Dictionary=game.effective_spec()
		var actor:=game.get("tire") as TireDeformableBody
		if is_instance_valid(actor):
			var axis:Vector3=actor.global_basis.z.normalized()
			axle=Vector2(axis.x,axis.z).normalized()
			if axle.length_squared()<.001:axle=Vector2(0,1)
			half_width=maxf(.008,float(spec.get("width",.05))*.5)
			var radius:=maxf(.04,float(spec.get("radius",.25)))
			var best:Dictionary={}
			for manifold in actor.surface_manifolds:
				if not is_instance_valid(manifold.collider) or manifold.collider!=world.surface:continue
				var point:Vector3=manifold.point
				if not point.is_finite() or float(manifold.impulse)<=.00001 or world.outside_map(point):continue
				var local:Vector3=actor.global_basis.inverse()*(point-actor.global_position)
				var normal:Vector3=world.normal_at(point.x,point.z)
				# A broad sidewall slap is not a tread strip. Keep the actual
				# radial source footprint, with generous valid Jolt edge tolerance.
				if Vector2(local.x,local.y).length()<radius*.66 or absf(local.z)>half_width*1.22 or absf(axis.dot(normal))>.72:continue
				var support_height:float=world.surface_fx_height(point.x,point.z)
				if absf(point.y-support_height)>maxf(.085,minf(.18,radius*.14)):continue
				if best.is_empty() or float(manifold.impulse)>float(best.impulse):best=manifold
			if not best.is_empty():
				actual_point=best.point
				var normal_impulse:=float(best.impulse)
				var reference:=maxf(.0005,actor.mass*9.81*maxf(.001,float(best.dt)))
				supported=clampf(normal_impulse/reference,.35,1.0)
				actual_solver_support_frames+=1;current_solver_support=true;current_contact=actual_point
				current_width_m=half_width*2.0;current_impulse_ns=normal_impulse
				var depth:=lerpf(.016,.038,supported)
				half_length=sqrt(maxf(.0004,2.0*radius*depth))
	var p:=Vector2(actual_point.x,actual_point.z)
	if supported>.05 and (not last_contact.is_finite() or p.distance_to(last_contact)>.18 or clock-last_motion_clock>.10):
		var linked:=last_contact.is_finite() and p.distance_to(last_contact)<1.25 and clock-last_motion_clock<.12
		history.push_front({"a":last_contact if linked else p,"p":p,"width":half_width,"clock":clock,"support":supported})
		if history.size()>24:history.pop_back()
		last_contact=p;last_motion_clock=clock
	elif supported<=.05 and clock-last_motion_clock>.12:
		last_contact=Vector2.INF
	var samples:=PackedVector4Array();var directions:=PackedVector4Array()
	var min_p:=Vector2.INF;var max_p:=-Vector2.INF
	active_segment_count=0
	for j in 24:
		if j<history.size():
			var row:Dictionary=history[j]
			var a:Vector2=row.a;var b:Vector2=row.p
			var age:float=clock-float(row.clock)
			var weight:=float(row.support)*(1.0-smoothstep(.35,3.8,age))
			var width:=float(row.width)
			samples.append(Vector4(a.x,a.y,b.x,b.y))
			directions.append(Vector4(width,weight,0.0,1.0))
			if weight>.002:
				active_segment_count+=1
				min_p=min_p.min(a.min(b)-Vector2.ONE*(width+.04));max_p=max_p.max(a.max(b)+Vector2.ONE*(width+.04))
		else:
			samples.append(Vector4(-999,-999,-999,-999));directions.append(Vector4(0,0,0,0))
	var bounds:=Vector4(min_p.x,min_p.y,max_p.x,max_p.y) if min_p.is_finite() and max_p.is_finite() else Vector4(-999,-999,-999,-999)
	for mat in material_rows:
		mat.set_shader_parameter("wind_clock",clock);mat.set_shader_parameter("tire_center",actual_point)
		mat.set_shader_parameter("tread_axis",axle);mat.set_shader_parameter("tread_half_width",half_width)
		mat.set_shader_parameter("tread_half_length",half_length);mat.set_shader_parameter("supported",supported)
		mat.set_shader_parameter("tread_history",samples);mat.set_shader_parameter("tread_directions",directions)
		mat.set_shader_parameter("tread_bounds",bounds)

func solver_tread_snapshot()->Dictionary:
	return {"actual_solver_support_frames":actual_solver_support_frames,"current_solver_support":current_solver_support,"contact_point":LabTrace.vec(current_contact) if current_contact.is_finite() else [],"contact_width_m":current_width_m,"contact_impulse_ns":current_impulse_ns,"active_segments":active_segment_count,"history_capacity":24,"physics_or_score_writes":0}
