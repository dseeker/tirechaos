class_name RegionalGroundEcology
extends Node3D
## Deterministic, metric-cell near botanical geometry. Terrain-wide
## habitat sampling; camera changes choose the LOD of a fixed cell, not
## the plant positions. Entire field is cosmetic, no generated collider.
const CELL:=16.0
const GRID:=22
const LEGACY_DETAIL_INNER_LOW:=280
const LEGACY_DETAIL_INNER_NATIVE:=360
const LEGACY_DETAIL_OUTER_LOW:=95
const LEGACY_DETAIL_OUTER_NATIVE:=185
const CLEAR:=8.0
const CLOSE_CELL:=8.0
const CLOSE_GRID:=18
var world:MountainWorld
var geo:RegionalUplandLandscape
var profile:RegionalTerrainScale
var low:=true
var stage:=0
var models:Array[Dictionary]=[]
var mats:Array[ShaderMaterial]=[]
var clear_grid:Dictionary={}
var wood_grid:Dictionary={}
var live:Dictionary={}
var close_live:Dictionary={}
var close_instances:=0
var close_triangles:=0
var close_pending:=0
var peak_total_instances:=0
var peak_total_triangles:=0
var pending:int=0
var budget_blocked:Dictionary={}
var budget_anchor:=Vector2.INF
var budget_rejections:=0
var center:=Vector2.INF
var clock:=0.0
var next_sync:=0.
var last_center:=Vector2.INF
var peak_cells:=0
var peak_instances:=0
var peak_triangles:=0
var instances:=0
var triangles:=0
var rebuilds:=0
var max_build_ms:=0.
var role_counts:Dictionary={}
var habitat_noise:=FastNoiseLite.new()
var fine_noise:=FastNoiseLite.new()
# Future review is explicit opt-in; unflagged production keeps the exact
# legacy stream. Opt-in persistent visual cells keep physical world roots fixed.
var stable_stream:=false
var open_grass_enabled:=false
var open_grass:RegionalOpenGrass
var stream_camera:=Vector3.ZERO
var last_tire_prime:=Vector3.INF
var stable_layers:Array[Dictionary]=[{}, {}, {}]
var stable_natural_empty:Array[Dictionary]=[{}, {}, {}]
var stable_plan_cache:Array[Dictionary]=[{}, {}, {}]
var stable_core_cache:Dictionary={}
var ranked_flora_requested:=false
var ranked_flora_active:=false
var ranked_flora_stats:Dictionary={"cells":0,"rank_candidates":0,"source_candidates":0,"terrain_queries":0,"accepted_detail":0,"retained_flora":0,"fallbacks":0}
var stable_reclaimed_hold:Array[Dictionary]=[{}, {}, {}]
var stable_counts:Array[int]=[0,0,0]
var stable_triangles:Array[int]=[0,0,0]
var stable_builds:=0
var stable_evictions:=0
var stable_primes:=0
var stable_priming:=false
var stable_near_added:=0
var stable_near_removed:=0
var stable_prime_near_added:=0
var max_incremental_build_ms:=0.
var stable_faded_reclaims:=0
var stable_faded_reclaimed_roots:=0
var stable_borrowed_builds:=0
# Exact verified V4 low close camera+tire-seat guard c969ad83, adapted
# only for optional OpenGrass; legacy stable V3 path remains unchanged.
const TIRE_CLOSE_GUARD_M:=22.5
var stable_tire:=Vector3.INF
var stable_last_tire_guard:=Vector2.INF
var stable_tire_guard_builds:=0
var stable_tire_guard_roots:=0

# Independent source stream timing diagnostic. No change to source
# records, chosen strata, physics, pressure, upload or renderer caps.
var stable_perf_enabled:=false
var stable_perf:Dictionary={}
func reset_stable_perf()->void:
	stable_perf={"plan_cache_hits":0,"plan_records":{"us":0,"max_us":0,"calls":0,"instances":0},"plan_grouping":{"us":0,"max_us":0,"calls":0,"instances":0},"individual_upload_aabb":{"us":0,"max_us":0,"calls":0,"instances":0},"group_total":{"us":0,"max_us":0,"calls":0,"instances":0},"sync_prime":{"us":0,"max_us":0,"calls":0,"instances":0},"sync_incremental":{"us":0,"max_us":0,"calls":0,"instances":0}}
func _stable_perf_start()->int:return Time.get_ticks_usec() if stable_perf_enabled else 0
func _stable_perf_record(category:String,started:int,count:int=0)->void:
	if not stable_perf_enabled:return
	var elapsed:=Time.get_ticks_usec()-started
	var row:Dictionary=stable_perf[category];row.us+=elapsed;row.max_us=maxi(row.max_us,elapsed);row.calls+=1;row.instances+=count
func stable_perf_snapshot()->Dictionary:
	return {"enabled":stable_perf_enabled,"timing":stable_perf.duplicate(true),"ranked_flora_requested":ranked_flora_requested,"ranked_flora_active":ranked_flora_active and _ranked_flora_known_source(),"ranked_flora":ranked_flora_stats.duplicate()}

func configure(owner:RegionalUplandLandscape)->bool:
	geo=owner;world=geo.world;profile=geo.profile;low=geo.low_budget;stage=geo.stage
	open_grass_enabled=("--open-grass-tread" in OS.get_cmdline_user_args()) and not ("--legacy-ground-stream" in OS.get_cmdline_user_args())
	stable_stream=("--stable-regional-ground-stream" in OS.get_cmdline_user_args() or open_grass_enabled) and not ("--legacy-ground-stream" in OS.get_cmdline_user_args())
	var args:=OS.get_cmdline_user_args()
	ranked_flora_requested="--open-grass-ranked-flora" in args and not "--no-open-grass-ranked-flora" in args
	ranked_flora_active=ranked_flora_requested and open_grass_enabled and not "--no-open-grass-tread" in args and not "--legacy-ground-stream" in args and _ranked_flora_known_source()
	stable_perf_enabled=open_grass_enabled and "--open-grass-stream-profile" in args and not "--no-open-grass-stream-profile" in args
	if stable_perf_enabled:reset_stable_perf()
	habitat_noise.seed=52483+stage*293;habitat_noise.frequency=.031;habitat_noise.fractal_octaves=3
	fine_noise.seed=81917+stage*797;fine_noise.frequency=.19;fine_noise.fractal_octaves=2
	if not _load_assets():return false
	_build_clearance()
	if open_grass_enabled:
		open_grass=RegionalOpenGrass.new();open_grass.configure(self);open_grass.append_models(models)
	return true

func _material(color:Texture2D,normal:Texture2D,h:float,wind:float,kind:String)->ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=preload("res://shaders/regional_ground_ecology.gdshader")
	m.set_shader_parameter("plant_color",color);m.set_shader_parameter("plant_normal",normal)
	m.set_shader_parameter("use_normal",not low and normal!=null)
	m.set_shader_parameter("height_m",h);m.set_shader_parameter("wind_response",wind)
	m.set_shader_parameter("base_dark",.82 if kind in ["grass","turf"] else .78)
	m.set_shader_parameter("alpha_cutoff",.34 if kind in ["grass","turf"] else .42)
	m.set_shader_parameter("leaf_gain",1.17 if kind in ["grass","turf"] else (.86 if kind=="fern" else 1.08))
	m.set_shader_parameter("leaf_backlight",.10 if kind in ["grass","turf"] else (.035 if kind=="fern" else .09))
	m.set_shader_parameter("stable_stream",stable_stream)
	m.set_shader_parameter("core_fade",_stable_ranges(0));m.set_shader_parameter("detail_fade",_stable_ranges(1));m.set_shader_parameter("close_fade",_stable_ranges(2))
	mats.append(m);return m

func _grass_assets(id:String,lod:String)->Dictionary:
	var path:="res://assets/models/upland_ground/"+id+"-"+lod+".glb"
	var scene:PackedScene=load(path)
	if scene==null:return {}
	var source:=scene.instantiate();var out:Dictionary={}
	for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		out[str(mi.name)]=_root_mesh(mi.mesh,mi.transform)
	source.free();return out

func _root_mesh(source:Mesh,pose:Transform3D)->Mesh:
	var result:=ArrayMesh.new()
	var bounds:AABB=pose*source.get_aabb()
	var base:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var normal_basis:=pose.basis.inverse().transposed()
	for i in source.get_surface_count():
		var data:=source.surface_get_arrays(i)
		var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=data[Mesh.ARRAY_TANGENT] if data[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
		for j in points.size():
			points[j]=pose*points[j]-base
			if j<normals.size():normals[j]=(normal_basis*normals[j]).normalized()
			if j*4+3<tangents.size():
				var xyz:Vector3=(pose.basis*Vector3(tangents[j*4],tangents[j*4+1],tangents[j*4+2])).normalized()
				tangents[j*4]=xyz.x;tangents[j*4+1]=xyz.y;tangents[j*4+2]=xyz.z
		data[Mesh.ARRAY_VERTEX]=points;data[Mesh.ARRAY_NORMAL]=normals
		if not tangents.is_empty():data[Mesh.ARRAY_TANGENT]=tangents
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		result.surface_set_material(result.get_surface_count()-1,source.surface_get_material(i))
	return result

func _botanical(id:String,lod:int)->Mesh:
	var path:="res://assets/models/upland_ground/"+id+"/"+id+"_lod"+str(lod)+".glb"
	var source:Node3D=load(path).instantiate()
	var result:Mesh
	for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		result=_root_mesh(mi.mesh,mi.transform);break
	source.free();return result

func _register(kind:String,near:Mesh,far:Mesh,source_color:Texture2D=null,source_normal:Texture2D=null)->bool:
	if near==null or far==null:return false
	for mesh:Mesh in [near,far]:
		for i in mesh.get_surface_count():
			var color:=source_color;var normal:=source_normal
			if color==null:
				var src:=mesh.surface_get_material(i) as StandardMaterial3D
				if src==null:return false
				color=src.albedo_texture;normal=src.normal_texture
			if color==null:return false
			mesh.surface_set_material(i,_material(color,normal,mesh.get_aabb().size.y,1.0 if kind=="grass" else .43,kind))
	models.append({"kind":kind,"near":near,"far":far,"near_tris":near.get_faces().size()/3,"far_tris":far.get_faces().size()/3,"height":near.get_aabb().size.y})
	return true

func _load_assets()->bool:
	for id in ["grass_medium_01","grass_medium_02"]:
		var near:=_grass_assets(id,"near");var far:=_grass_assets(id,"far")
		var inds:=near.keys();inds.sort()
		for variant in inds:
			if not far.has(variant):return false
			if not _register("grass",near[variant],far[variant],load("res://assets/models/upland_ground/"+id+"_padded_color.png"),load("res://assets/irish_surface/"+id+"_normal.jpg")):return false
	for id in ["heather-clump","bracken-fern"]:
		if not _register("heather" if id.begins_with("heather") else "fern",_botanical(id,1),_botanical(id,2)):return false
	# Real photographed dense tuft cards from the original tiny source
	# meshes, preserved UV/geometry; use plausible short-turf dimensions.
	var source:Node=load("res://assets/irish_surface/grass_medium_01.glb").instantiate()
	var variants:Array[Mesh]=[]
	for name in ["tiny_a","tiny_e","tiny_f"]:
		for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if str(mi.name)==name and mi.mesh!=null:variants.append(_root_mesh(mi.mesh,mi.transform))
	source.free()
	if variants.size()!=3:return false
	for mesh in variants:
		if not _register("turf",mesh,mesh.duplicate() as Mesh,load("res://assets/models/upland_ground/grass_medium_01_padded_color.png"),load("res://assets/irish_surface/grass_medium_01_normal.jpg")):return false
	return models.size()==10

func _key(p:Vector2,size:=CELL)->Vector2i:return Vector2i(floori(p.x/size),floori(p.y/size))

func _build_clearance()->void:
	var actual:Dictionary={}
	for d in geo.plans:
		var p:Vector2=d.p;actual[p]=d.physical_radius
		if geo.models[d.sku].tree:
			var key:=_key(p,32.)
			if not wood_grid.has(key):wood_grid[key]=[]
			wood_grid[key].append(p)
	for v in geo.occupancy:
		var p:=Vector2(v.x,v.y);var rad:float=actual.get(p,v.z)
		var a:=_key(p-Vector2.ONE*(rad+.3),CLEAR)
		var b:=_key(p+Vector2.ONE*(rad+.3),CLEAR)
		for x in range(a.x,b.x+1):
			for z in range(a.y,b.y+1):
				var key:=Vector2i(x,z)
				if not clear_grid.has(key):clear_grid[key]=[]
				clear_grid[key].append(Vector3(p.x,p.y,rad+.12))

func _is_clear(p:Vector2)->bool:
	for v:Vector3 in clear_grid.get(_key(p,CLEAR),[]):
		if p.distance_squared_to(Vector2(v.x,v.y))<v.z*v.z:return false
	return true

func _grove(p:Vector2)->float:
	var key:=_key(p,32.);var best:=0.0
	for x in range(key.x-1,key.x+2):
		for z in range(key.y-1,key.y+2):
			for q:Vector2 in wood_grid.get(Vector2i(x,z),[]):
				best=maxf(best,1.0-smoothstep(3.,25.,p.distance_to(q)))
	return best

func records(cell:Vector2i,tier:int)->Array[Dictionary]:
	var groups:Array[Dictionary]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=562773+stage*33529+cell.x*73856093+cell.y*19349663
	var origin:=Vector2(cell)*CELL
	# All tiers draw the same fixed RNG sequence. Far grass is a stable
	# subset of near plants, not a camera-directed location generator.
	for x in GRID:
		for z in GRID:
			var p:=origin+Vector2(x+rng.randf(),z+rng.randf())*(CELL/GRID)
			var chance:=rng.randf();var selector:=rng.randf();var size:=rng.randf();var yaw:=rng.randf()*TAU;var fade:=rng.randf();var hue:=rng.randf();var rank:=rng.randf()
			if tier==1 and (x%4!=0 or z%4!=0):continue
			if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not _is_clear(p) or world.in_lake(p.x,p.y):continue
			if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:continue
			var h:=world.surface_fx_height(p.x,p.y)
			var n:=profile.normal_at(p.x,p.y)
			if n.y<.72:continue
			var cover:Color
			var altitude:=clampf((h-profile.valley_y)/profile.drop,0.0,1.35)
			var broad:=geo.broad_noise.get_noise_2dv(p)
			# Shared terrain's exact material mask, without recomputing the
			# unused three route-channel distances for every decorative blade.
			if is_instance_valid(geo.landcover):cover=geo.landcover.weights(p,h,n)
			else:cover=geo._habitat(p,h,n).cover
			var wet:float=clampf(cover.g+cover.b*.35 if stage==0 else cover.r+cover.b*.35,0.,1.)
			var grove:=_grove(p)
			var patch:=habitat_noise.get_noise_2dv(p)*.5+.5
			var detail:=fine_noise.get_noise_2dv(p)*.5+.5
			var density:=clampf(.42+.30*patch+.22*wet-.75*cover.a+.13*grove,0.07,.88)*smoothstep(.72,.93,n.y)
			if chance>density:continue
			var variant_base:=absi(cell.x*4117+cell.y*5911+stage*59)%5
			var role:=7+variant_base%3 if selector<.74 else (3+variant_base%2)
			if selector>.95 and wet<.38:role=variant_base%3
			var factor:=lerpf(.78,1.45,size)*(1.0+.30*detail)
			if role>=7:factor=lerpf(1.7,2.5,size)*(1.0+.15*detail)
			# Source grass is 0.15--0.31m. Tall patches, not all giant blades.
			if stage==1:factor*=lerpf(.66,1.05,wet)
			var heath:bool=stage==1 and altitude<.82 and cover.a<.55 and broad>-.25 and patch>.53
			var fern:bool=altitude<(.58 if stage==0 else .38) and wet>.17 and cover.a<.38 and grove>.22 and patch>.43
			if fern and fade<.13:
				role=6;factor=lerpf(.45,.86,size)
			elif heath and fade<.24:
				role=5;factor=lerpf(.67,1.20,size)
			# Near fern/heather authored LOD1 is much heavier than the
			# true source far cards; keep sparse and coherent, not carpets.
			var root:=Vector3(p.x,h-.025,p.y)
			var orientation:=Basis(Vector3.UP,yaw).scaled(Vector3(factor*(1.45 if role<5 or role>=7 else 1.10),factor,factor*(1.45 if role<5 or role>=7 else 1.10)))
			var pose:=Transform3D(orientation,root)
			groups.append({"role":role,"p":p,"pose":pose,"color":Color(hue,wet,fade,1.),"wet":wet,"patch":patch,"cover":cover,"grove":grove,"rank":rank})
	if tier==2 and groups.size()>(LEGACY_DETAIL_INNER_LOW if low else LEGACY_DETAIL_INNER_NATIVE):
		groups.sort_custom(func(a,b):return a.rank<b.rank)
		groups.resize(LEGACY_DETAIL_INNER_LOW if low else LEGACY_DETAIL_INNER_NATIVE)
	return groups

func _remove(key:Vector2i)->void:
	var d:Dictionary=live[key]
	for root in d.records:
		if center.distance_to(root.p)<=12.0:stable_near_removed+=1
	for node in d.nodes:remove_child(node);node.queue_free()
	instances-=int(d.count);triangles-=int(d.tris)
	for role in d.roles:role_counts[role]=int(role_counts.get(role,0))-int(d.roles[role])
	live.erase(key)

func _fits_coarse(count:int,tris:int)->bool:
	return instances+count<=(2900 if low else 7000) and triangles+tris+close_triangles<=(590000 if low else 1450000)

func _create(key:Vector2i,tier:int,plants:Array[Dictionary])->bool:
	var by_role:Dictionary={};var tris:=0;var roles:Dictionary={}
	# Web uses actual low-poly card LOD for most large botanicals, even
	# in the near tier; retain full source near fern/heather within 12m.
	for d in plants:
		var model:Dictionary=models[d.role]
		var high:bool=tier==2 and (d.role<5 or d.role>=7 or d.p.distance_to(center)<(12.0 if low else 24.0))
		var group_key:=Vector2i(d.role,1 if high else 0)
		if not by_role.has(group_key):by_role[group_key]=[]
		by_role[group_key].append(d)
		tris+=int(model.near_tris if high else model.far_tris)
		roles[model.kind]=int(roles.get(model.kind,0))+1
	# Prioritize close source geometry when a distant group already
	# occupies its budget. Real source LOD2 remains at mid range.
	if not _fits_coarse(plants.size(),tris) and tier==2:
		var victims:Array[Vector2i]=[]
		for old in live:
			if live[old].tier==1:victims.append(old)
		victims.sort_custom(func(a,b):return center.distance_squared_to((Vector2(a)+Vector2.ONE*.5)*CELL)>center.distance_squared_to((Vector2(b)+Vector2.ONE*.5)*CELL))
		for old in victims:
			_remove(old);budget_blocked[old]=1
			if _fits_coarse(plants.size(),tris):break
	if not _fits_coarse(plants.size(),tris):return false
	var nodes:Array[MultiMeshInstance3D]=[]
	for index in by_role:
		var arr:Array=by_role[index];var model:Dictionary=models[index.x]
		var mesh:Mesh=model.near if index.y>0 else model.far
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=arr.size()
		var origin:=Vector3(key.x*CELL,0,key.y*CELL)
		for i in arr.size():
			var t:Transform3D=arr[i].pose;t.origin-=origin
			mm.set_instance_transform(i,t);mm.set_instance_custom_data(i,arr[i].color)
		var node:=MultiMeshInstance3D.new();node.name="Ground_%d_%d_%d_%d"%[key.x,key.y,index.x,index.y]
		node.multimesh=mm
		# Actual directional cast shadows for larger very-near botanicals
		# on Web; desktop near plants cast normally. No artificial discs.
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier==2 and index.y>0 and (not low or index.x in [5,6]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=70.0 if low else 105.0;node.visibility_range_end_margin=8.
		add_child(node);node.position=origin;nodes.append(node)
	live[key]={"tier":tier,"nodes":nodes,"count":plants.size(),"tris":tris,"roles":roles,"records":plants}
	for root in plants:
		if center.distance_to(root.p)<=12.0:stable_near_added+=1
	instances+=plants.size();triangles+=tris
	for role in roles:role_counts[role]=int(role_counts.get(role,0))+int(roles[role])
	rebuilds+=1;return true

func sync(pos:Vector3,force:=false)->void:
	if stable_stream:
		_stable_sync(pos,force);return
	if models.is_empty():return
	center=Vector2(pos.x,pos.z)
	if not force and last_center.is_finite() and center.distance_to(last_center)<4.0 and pending==0 and close_pending==0:return
	last_center=center
	if force or not budget_anchor.is_finite() or center.distance_to(budget_anchor)>=4.0:
		budget_blocked.clear();budget_anchor=center
	var start:=Time.get_ticks_usec()
	var close_built:=_sync_close(center,force)
	var wanted:Dictionary={}
	var radius:=58.0 if low else 84.0
	var near_radius:=23.0 if low else 35.0
	var first:=_key(center-Vector2.ONE*radius);var end:=_key(center+Vector2.ONE*radius)
	var keys:Array[Vector2i]=[]
	for x in range(first.x,end.x+1):
		for z in range(first.y,end.y+1):
			var key:=Vector2i(x,z)
			var pt:=(Vector2(key)+Vector2.ONE*.5)*CELL
			var dist:=center.distance_to(pt)
			if dist>radius:continue
			if not Rect2(profile.minimum-Vector2.ONE*CELL,profile.dimensions()+Vector2.ONE*CELL*2).has_point(pt):continue
			keys.append(key);wanted[key]=2 if dist<near_radius else 1
	keys.sort_custom(func(a,b):return center.distance_squared_to((Vector2(a)+Vector2.ONE*.5)*CELL)<center.distance_squared_to((Vector2(b)+Vector2.ONE*.5)*CELL))
	var released:=false
	for key in live.keys():
		if not wanted.has(key) or live[key].tier!=wanted[key]:
			_remove(key);released=true
	if released:budget_blocked.clear()
	var builds:=0;pending=0
	for key in keys:
		if live.has(key):continue
		var tier:int=wanted[key]
		if budget_blocked.get(key,-1)==tier:continue
		if not force and (builds>=3 or ((builds>0 or close_built>0) and Time.get_ticks_usec()-start>=12000)):
			pending+=1;continue
		var data:=records(key,tier)
		if not _create(key,tier,data):
			budget_blocked[key]=tier;budget_rejections+=1;continue
		builds+=1
	peak_cells=maxi(peak_cells,live.size());peak_instances=maxi(peak_instances,instances);peak_triangles=maxi(peak_triangles,triangles)
	peak_total_instances=maxi(peak_total_instances,instances+close_instances);peak_total_triangles=maxi(peak_total_triangles,triangles+close_triangles)
	max_build_ms=maxf(max_build_ms,float(Time.get_ticks_usec()-start)/1000.)

func close_records(key:Vector2i)->Array[Dictionary]:
	# A second independently seeded dense short turf stratum in 8m
	# metric cells. Never generated from actual tire/recorded camera path.
	# Near only, and sparse or absent on exposed rock/dry Highland masks.
	var rng:=RandomNumberGenerator.new();rng.seed=792431+stage*1931+key.x*73856093+key.y*19349663
	var list:Array[Dictionary]=[]
	var corner:=Vector2(key)*CLOSE_CELL
	var variant:=7+absi(key.x*2999+key.y*4973)%3
	# Shared terrain masks sampled at real metric cell corners. Their
	# smooth interpolated habitat influences density; every accepted root
	# still evaluates actual physical height and slope individually.
	var covers:Array[Color]=[]
	for offset in [Vector2.ZERO,Vector2(CLOSE_CELL,0),Vector2(0,CLOSE_CELL),Vector2.ONE*CLOSE_CELL]:
		var site:Vector2=corner+offset
		var h:=world.surface_fx_height(site.x,site.y);var n:=profile.normal_at(site.x,site.y)
		var cover:Color
		if is_instance_valid(geo.landcover):cover=geo.landcover.weights(site,h,n)
		else:cover=geo._habitat(site,h,n).cover
		covers.append(cover)
	for x in CLOSE_GRID:
		for z in CLOSE_GRID:
			var p:=corner+Vector2(x+rng.randf(),z+rng.randf())*(CLOSE_CELL/CLOSE_GRID)
			var chance:=rng.randf();var size:=rng.randf();var yaw:=rng.randf()*TAU;var hue:=rng.randf();var toss:=rng.randf();var rank:=rng.randf()
			var uv:=(p-corner)/CLOSE_CELL
			var cover:=covers[0].lerp(covers[1],uv.x).lerp(covers[2].lerp(covers[3],uv.x),uv.y)
			var wet:float=clampf(cover.r+cover.g*.8 if stage==0 else cover.r+cover.b*.35,0.,1.)
			var patch:=habitat_noise.get_noise_2dv(p)*.5+.5
			var fine:=fine_noise.get_noise_2dv(p)*.5+.5
			var area:=smoothstep(.20,.72,patch*.46+fine*.54)
			var density:=clampf(.20+.74*wet-1.10*cover.a,0.0,.90)*lerpf(.25,1.10,area)
			if stage==1:density*=.68
			if chance>density:continue
			if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not _is_clear(p) or world.in_lake(p.x,p.y):continue
			if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:continue
			var h:=world.surface_fx_height(p.x,p.y);var n:=profile.normal_at(p.x,p.y)
			if n.y<.80:continue
			var role:=variant if toss<.83 else 7
			var factor:=lerpf(1.7,2.7,size)
			# Actual short turf source photos maintain their alpha texture
			# and height; a broader natural tuft footprint (0.2--0.4m).
			var basis:=Basis(Vector3.UP,yaw).scaled(Vector3(factor*2.15,factor,factor*2.15))
			list.append({"role":role,"p":p,"pose":Transform3D(basis,Vector3(p.x,h-.019,p.y)),"color":Color(hue,wet,toss,1.),"rank":rank})
	list.sort_custom(func(a,b):return a.rank<b.rank)
	return list

func _remove_close(key:Vector2i)->void:
	var d:Dictionary=close_live[key]
	for root in d.get("records",[]):
		if center.distance_to(root.p)<=12.0:stable_near_removed+=1
	for node in d.nodes:remove_child(node);node.queue_free()
	close_instances-=int(d.count);close_triangles-=int(d.tris);close_live.erase(key)

func _create_close(key:Vector2i,plants:Array[Dictionary])->bool:
	var by:Dictionary={};var tris:=0;var count:=0
	var actual_records:Array[Dictionary]=[]
	var max_close:=1300 if low else 2500
	for d in plants:
		var model:Dictionary=models[d.role]
		var cost:int=model.near_tris
		if close_instances+count>=max_close or instances+close_instances+count>= (4200 if low else 9500) or triangles+close_triangles+tris+cost> (590000 if low else 1450000):break
		if not by.has(d.role):by[d.role]=[]
		by[d.role].append(d);actual_records.append(d);tris+=cost;count+=1
	var nodes:Array[MultiMeshInstance3D]=[]
	for role in by:
		var arr:Array=by[role];var model:Dictionary=models[role]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=model.near;mm.instance_count=arr.size()
		var origin:=Vector3(key.x*CLOSE_CELL,0,key.y*CLOSE_CELL)
		for i in arr.size():
			var t:Transform3D=arr[i].pose;t.origin-=origin
			mm.set_instance_transform(i,t);mm.set_instance_custom_data(i,arr[i].color)
		var node:=MultiMeshInstance3D.new();node.name="DenseTurf_%d_%d_%d"%[key.x,key.y,role];node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if low else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.visibility_range_end=23.0 if low else 32.0;node.visibility_range_end_margin=4.
		add_child(node);node.position=origin;nodes.append(node)
	close_live[key]={"nodes":nodes,"count":count,"tris":tris,"records":actual_records}
	for root in actual_records:
		if center.distance_to(root.p)<=12.0:stable_near_added+=1
	close_instances+=count;close_triangles+=tris
	return true

func _sync_close(at:Vector2,force:bool)->int:
	var radius:=16.5 if low else 23.0
	var first:=_key(at-Vector2.ONE*radius,CLOSE_CELL);var end:=_key(at+Vector2.ONE*radius,CLOSE_CELL)
	var keys:Array[Vector2i]=[]
	var desired:Dictionary={}
	for x in range(first.x,end.x+1):
		for z in range(first.y,end.y+1):
			var key:=Vector2i(x,z)
			var p:=(Vector2(key)+Vector2.ONE*.5)*CLOSE_CELL
			if p.distance_to(at)>radius:continue
			keys.append(key);desired[key]=true
	keys.sort_custom(func(a,b):return at.distance_squared_to((Vector2(a)+Vector2.ONE*.5)*CLOSE_CELL)<at.distance_squared_to((Vector2(b)+Vector2.ONE*.5)*CLOSE_CELL))
	for key in close_live.keys():
		if not desired.has(key):_remove_close(key)
	var built:=0;close_pending=0
	for key in keys:
		if close_live.has(key):continue
		if not force and built>=1:close_pending+=1;continue
		_create_close(key,close_records(key));built+=1
	return built

func step(delta:float,tire:Vector3,motion:float)->void:
	if open_grass_enabled:stable_tire=tire
	clock+=delta;next_sync+=delta
	for m in mats:
		m.set_shader_parameter("clock",clock);m.set_shader_parameter("tire_position",tire);m.set_shader_parameter("tire_motion",motion)
	var camera:=get_viewport().get_camera_3d()
	var eye:=camera.global_position if is_instance_valid(camera) else tire
	if is_instance_valid(open_grass):open_grass.step(delta,eye)
	if stable_stream:
		_stable_set_camera(eye)
		# Actual free camera teleport/orbit jump gets world-anchored near cells
		# before the regular throttled streamer, not after visible frames.
		if not last_center.is_finite() or Vector2(eye.x,eye.z).distance_to(last_center)>14.0:
			_stable_sync(eye,false,true);next_sync=0.;return
	if next_sync<.15:return
	next_sync=0.
	sync(eye)

func snapshot()->Dictionary:
	var blocked_near:=0
	for tier in budget_blocked.values():
		if tier==(1 if stable_stream else 2):blocked_near+=1
	var result:Dictionary={"stable_stream":stable_stream,"stable_counts":stable_counts.duplicate(),"stable_triangles":stable_triangles.duplicate(),"stable_builds":stable_builds,"stable_evictions":stable_evictions,"stable_primes":stable_primes,"near_stream_added":stable_near_added,"near_stream_removed":stable_near_removed,"prime_near_added":stable_prime_near_added,"max_incremental_build_ms":max_incremental_build_ms,"fully_faded_reclaims":stable_faded_reclaims,"fully_faded_reclaimed_roots":stable_faded_reclaimed_roots,"reserve_borrowed_builds":stable_borrowed_builds,"stage":stage,"low":low,"live_cells":live.size(),"instances":instances,"triangles":triangles,"roles":role_counts,"peak_cells":peak_cells,"peak_instances":peak_instances,"peak_triangles":peak_triangles,"rebuilds":rebuilds,"pending":pending,"budget_blocked":budget_blocked.size(),"blocked_near":blocked_near,"budget_rejections":budget_rejections,"close_pending":close_pending,"close_cells":close_live.size(),"close_instances":close_instances,"close_triangles":close_triangles,"total_instances":instances+close_instances,"total_triangles":triangles+close_triangles,"peak_total_instances":peak_total_instances,"peak_total_triangles":peak_total_triangles,"max_build_ms":max_build_ms}
	if is_instance_valid(open_grass):
		result["open_grass"]=open_grass.snapshot()
		result["tire_close_guard_active"]=_stable_tire_guard_center().is_finite()
		result["tire_close_guard_builds"]=stable_tire_guard_builds
		result["tire_close_guard_roots"]=stable_tire_guard_roots
		if stable_perf_enabled:result["stable_stream_perf"]=stable_perf_snapshot()
		if ranked_flora_requested:result["ranked_flora"]={"requested":true,"active":ranked_flora_active and _ranked_flora_known_source(),"counters":ranked_flora_stats.duplicate()}
	return result

func observe_open_grass(tire:TireDeformableBody,spec:Dictionary,active:bool)->void:
	if is_instance_valid(open_grass):open_grass.observe(tire,spec,active)

# Stable visual streaming policy: independent deterministic root strata. The
# sparse core never changes mesh as the camera moves. Additional detail and
# short turf have distinct roots and explicit alpha-cutout range transitions.
# Resident chunks are larger than the fade envelope + tile half diagonal;
# no budget-driven removal of a potentially visible cell.
func _stable_ranges(layer:int)->Vector2:
	if open_grass_enabled:
		match layer:
			0:return Vector2(30.,45.) if low else Vector2(44.,65.)
			1:return Vector2(9.,17.) if low else Vector2(13.,25.)
			_:return Vector2(4.,8.) if low else Vector2(5.,10.)
	match layer:
		0:return Vector2(40.,54.) if low else Vector2(58.,78.)
		1:return Vector2(12.,21.) if low else Vector2(18.,30.)
		_:return Vector2(7.,13.) if low else Vector2(9.,17.)

func _stable_size(layer:int)->float:return (4.0 if open_grass_enabled else CLOSE_CELL) if layer==2 else CELL
func _stable_limits(layer:int)->Vector2i:
	# Per-blade profiles have only 3/5/7 triangles, replacing grouped
	# meshes. Keep the existing overall triangle ceilings; instance cap
	# explicitly reflects individually counted roots.
	if open_grass_enabled:
		if low:return [Vector2i(11000,120000),Vector2i(24000,220000),Vector2i(122000,365000)][layer]
		return [Vector2i(23000,220000),Vector2i(45000,450000),Vector2i(150000,780000)][layer]
	# Separate reserves: coarse geometry can never consume the turf budget.
	if low:return [Vector2i(1000,150000),Vector2i(1400,250000),Vector2i(1800,190000)][layer]
	return [Vector2i(2000,300000),Vector2i(3500,800000),Vector2i(4000,350000)][layer]

func _stable_cell_center(key:Vector2i,layer:int)->Vector2:
	return (Vector2(key)+Vector2.ONE*.5)*_stable_size(layer)

func _stable_load_radius(layer:int)->float:
	return _stable_ranges(layer).y+_stable_size(layer)*.707107+6.0

func _stable_exit_radius(layer:int)->float:return _stable_load_radius(layer)+6.0
func _stable_priority_radius(layer:int)->float:
	# Reserve enough for the actual near-camera footprint, even during a late
	# frame or a legitimate large camera/Free Explore jump.
	return ([30.,27.,24.] if low else [32.,32.,20.])[layer] if open_grass_enabled else [32.0,32.0,24.0][layer]

func _stable_tire_guard_center()->Vector2:
	if not open_grass_enabled or not low or not stable_stream or not stable_tire.is_finite():return Vector2.INF
	var t:=Vector2(stable_tire.x,stable_tire.z)
	return t if center.distance_to(t)<=12.0 else Vector2.INF

func _stable_tire_guard_has(pt:Vector2,layer:int)->bool:
	if layer!=2:return false
	var t:=_stable_tire_guard_center()
	return t.is_finite() and pt.distance_to(t)<=TIRE_CLOSE_GUARD_M

func _stable_set_camera(pos:Vector3)->void:
	stream_camera=pos
	for mat in mats:mat.set_shader_parameter("stream_camera",pos)
	if is_instance_valid(open_grass):open_grass.set_camera(pos)

func _stable_core_records(key:Vector2i)->Array[Dictionary]:
	if not stable_core_cache.has(key):stable_core_cache[key]=records(key,1)
	return stable_core_cache[key]

func _stable_records(key:Vector2i,layer:int)->Array[Dictionary]:
	if not is_instance_valid(open_grass):return _legacy_stable_records(key,layer)
	var data:=open_grass.records(key,layer,_stable_size(layer))
	# Existing actual ferns/heather retain the exact stable V3 root IDs,
	# roles and rank allocation. Legacy grouped grass/turf is not rendered.
	if layer<2:
		var flora:Array[Dictionary]=_ranked_flora_detail(key) if layer==1 and ranked_flora_active and _ranked_flora_known_source() else _legacy_stable_records(key,layer)
		for d in flora:
			if d.role in [5,6]:data.append(d)
	return data

func _ranked_flora_known_source()->bool:
	if not is_instance_valid(geo) or not is_instance_valid(world) or world.regional_profile!=profile or not is_instance_valid(geo.landcover):return false
	var source:Script=profile.get_script();var art:Script=geo.landcover.get_script()
	if source==null or art==null:return false
	if source.resource_path=="res://scripts/irish_mapped_terrain.gd":
		return profile is IrishMappedTerrain and profile.loaded and art.resource_path=="res://scripts/irish_mapped_landcover_art.gd"
	return source.resource_path in ["res://scripts/regional_terrain_scale.gd","res://scripts/irish_regional_terrain.gd"] and art.resource_path=="res://scripts/regional_landcover_art.gd"

func _ranked_flora_candidates(key:Vector2i)->Array[Dictionary]:
	# Original RNG draw order, exact rank and coordinate values. If either
	# rank or position is tied, the original opaque sort/core behavior wins.
	var all:Array[Dictionary]=[];var ranks:Dictionary={};var positions:Dictionary={}
	var rng:=RandomNumberGenerator.new()
	rng.seed=562773+stage*33529+key.x*73856093+key.y*19349663
	var origin:=Vector2(key)*CELL
	for x in GRID:
		for z in GRID:
			var p:=origin+Vector2(x+rng.randf(),z+rng.randf())*(CELL/GRID)
			var chance:=rng.randf();var selector:=rng.randf();var size:=rng.randf();var yaw:=rng.randf()*TAU;var fade:=rng.randf();var hue:=rng.randf();var rank:=rng.randf()
			if ranks.has(rank) or positions.has(p):return []
			ranks[rank]=true;positions[p]=true
			all.append({"p":p,"chance":chance,"size":size,"yaw":yaw,"fade":fade,"hue":hue,"rank":rank})
	all.sort_custom(func(a,b):return a.rank<b.rank)
	return all

func _ranked_flora_detail(key:Vector2i)->Array[Dictionary]:
	var selected:Array[Dictionary]=[]
	ranked_flora_stats.cells+=1
	var candidates:=_ranked_flora_candidates(key)
	# Exact bound: old tier2 truncation is 360/280; at most 36 sparse
	# positions are removed, then only 185/95 non-core rows can survive.
	# Unique positions/ranks established above. Even the worst removed
	# prefix cannot make original tier2 cutoff relevant (221<360,131<280).
	var core:Dictionary={}
	for d in _stable_core_records(key):core[d.p]=true
	var limit:=LEGACY_DETAIL_OUTER_LOW if low else LEGACY_DETAIL_OUTER_NATIVE
	if candidates.is_empty() or core.size()+limit>(LEGACY_DETAIL_INNER_LOW if low else LEGACY_DETAIL_INNER_NATIVE):
		ranked_flora_stats.fallbacks+=1
		for d in _legacy_stable_records(key,1):
			if d.role in [5,6]:selected.append(d)
		return selected
	ranked_flora_stats.rank_candidates+=candidates.size()
	var accepted:=0
	for d in candidates:
		var p:Vector2=d.p
		if core.has(p):continue
		ranked_flora_stats.source_candidates+=1
		# Exact original tier2 source eligibility. All accepted nonflora
		# still count against the same global rank cap before role filtering.
		if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not _is_clear(p) or world.in_lake(p.x,p.y):continue
		if profile is IrishMappedTerrain and not profile.class_at(p) in [1,2,3,4,6,7,8,9,10,11,17,18,19,23]:continue
		ranked_flora_stats.terrain_queries+=1
		var h:=world.surface_fx_height(p.x,p.y)
		var n:=profile.normal_at(p.x,p.y)
		if n.y<.72:continue
		var cover:Color
		var altitude:=clampf((h-profile.valley_y)/profile.drop,0.0,1.35)
		var broad:=geo.broad_noise.get_noise_2dv(p)
		if is_instance_valid(geo.landcover):cover=geo.landcover.weights(p,h,n)
		else:cover=geo._habitat(p,h,n).cover
		var wet:float=clampf(cover.g+cover.b*.35 if stage==0 else cover.r+cover.b*.35,0.,1.)
		var grove:=_grove(p)
		var patch:=habitat_noise.get_noise_2dv(p)*.5+.5
		var density:=clampf(.42+.30*patch+.22*wet-.75*cover.a+.13*grove,0.07,.88)*smoothstep(.72,.93,n.y)
		if float(d.chance)>density:continue
		accepted+=1
		var heath:bool=stage==1 and altitude<.82 and cover.a<.55 and broad>-.25 and patch>.53
		var fern:bool=altitude<(.58 if stage==0 else .38) and wet>.17 and cover.a<.38 and grove>.22 and patch>.43
		var role:=0;var factor:=0.
		# Other original base roles are only 0..4,7..9. For retained 5/6,
		# overriding factor is exact; nonflora detail noise/pose is unused.
		if fern and float(d.fade)<.13:
			role=6;factor=lerpf(.45,.86,float(d.size))
		elif heath and float(d.fade)<.24:
			role=5;factor=lerpf(.67,1.20,float(d.size))
		if role in [5,6]:
			var root:=Vector3(p.x,h-.025,p.y)
			var orientation:=Basis(Vector3.UP,float(d.yaw)).scaled(Vector3(factor*(1.45 if role<5 or role>=7 else 1.10),factor,factor*(1.45 if role<5 or role>=7 else 1.10)))
			selected.append({"role":role,"p":p,"pose":Transform3D(orientation,root),"color":Color(float(d.hue),wet,float(d.fade),1.),"wet":wet,"patch":patch,"cover":cover,"grove":grove,"rank":d.rank})
		if accepted>=limit:break
	ranked_flora_stats.accepted_detail+=accepted
	ranked_flora_stats.retained_flora+=selected.size()
	return selected

func _legacy_stable_records(key:Vector2i,layer:int)->Array[Dictionary]:
	if layer==0:return _stable_core_records(key)
	var data:Array[Dictionary]=[]
	if layer==2:
		data=close_records(key)
		data.resize(mini(data.size(),55 if low else 95))
		return data
	# The old near tier included most sparse far roots, but swapped entire
	# MultiMeshes. Keep the far/core roots exactly identical; detail is a
	# disjoint, deterministic additional stratum (no duplicate blades).
	var core:Dictionary={}
	for d in _stable_core_records(key):core[d.p]=true
	for d in records(key,2):
		if not core.has(d.p):data.append(d)
	data.sort_custom(func(a,b):return a.rank<b.rank)
	data.resize(mini(data.size(),LEGACY_DETAIL_OUTER_LOW if low else LEGACY_DETAIL_OUTER_NATIVE))
	return data

func _stable_mesh(role:int,layer:int)->Mesh:
	var m:Dictionary=models[role]
	# The same actual core representation is kept at every distance. The
	# extra near stratum restores close silhouettes, including native ferns.
	if layer==0:return m.far if low or role in [5,6] else m.near
	if low and layer==1 and role in [5,6]:return m.far
	return m.near

func _stable_plan(key:Vector2i,layer:int)->Dictionary:
	if stable_plan_cache[layer].has(key):
		if stable_perf_enabled:stable_perf.plan_cache_hits+=1
		return stable_plan_cache[layer][key]
	var record_start:=_stable_perf_start()
	var data:=_stable_records(key,layer)
	if stable_perf_enabled:_stable_perf_record("plan_records",record_start,data.size())
	var group_start:=_stable_perf_start()
	var groups:Dictionary={};var roles:Dictionary={};var tris:=0
	for d in data:
		var role:int=d.role;var model:Dictionary=models[role]
		if not groups.has(role):groups[role]=[]
		groups[role].append(d)
		tris+=int(model.near_tris if _stable_mesh(role,layer)==model.near else model.far_tris)
		roles[model.kind]=int(roles.get(model.kind,0))+1
	var plan:Dictionary={"groups":groups,"records":data,"count":data.size(),"tris":tris,"roles":roles}
	stable_plan_cache[layer][key]=plan
	if stable_perf_enabled:_stable_perf_record("plan_grouping",group_start,data.size())
	return plan

func _stable_global_limit()->Vector2i:return (Vector2i(165000,590000) if low else Vector2i(210000,1450000)) if open_grass_enabled else (Vector2i(4200,590000) if low else Vector2i(9500,1450000))

func _stable_minimum_reserve(layer:int)->Vector2i:
	if open_grass_enabled:
		if low:return [Vector2i(5000,50000),Vector2i(12000,100000),Vector2i(70000,210000)][layer]
		return [Vector2i(10000,80000),Vector2i(25000,180000),Vector2i(85000,425000)][layer]
	# Minimum protected capacity for another stratum's real foreground.
	# Extra allocations may borrow only beyond these reserves and always
	# remain under the original global instance + triangle ceilings.
	if low:return [Vector2i(550,80000),Vector2i(900,150000),Vector2i(1300,100000)][layer]
	return [Vector2i(1100,100000),Vector2i(2400,500000),Vector2i(2500,170000)][layer]

func _stable_within_layer(layer:int,plan:Dictionary,dist:float)->bool:
	var cap:=_stable_limits(layer)
	var allowance:=1.0 if dist<=_stable_priority_radius(layer) else .77
	return stable_counts[layer]+int(plan.count)<=int(cap.x*allowance) and stable_triangles[layer]+int(plan.tris)<=int(cap.y*allowance)

func _stable_fits(layer:int,plan:Dictionary,dist:float)->bool:
	var quota:=_stable_global_limit();var need_count:=instances+close_instances+int(plan.count);var need_tris:=triangles+close_triangles+int(plan.tris)
	for other in 3:
		if other==layer:continue
		var reserve:=_stable_minimum_reserve(other)
		need_count+=maxi(0,reserve.x-stable_counts[other]);need_tris+=maxi(0,reserve.y-stable_triangles[other])
	if need_count>quota.x or need_tris>quota.y:return false
	if _stable_within_layer(layer,plan,dist):return true
	# Only urgent prefetch can borrow unused global capacity. Distant
	# streaming remains in its assigned quota to protect the close field.
	return dist<=_stable_priority_radius(layer)

func _stable_reclaim_faded(layer:int,plan:Dictionary,dist:float)->void:
	if dist>_stable_priority_radius(layer):return
	# A blocked foreground request may reclaim a fully faded far resident
	# even inside its normal cache shell. Validate every actual plant root,
	# with a conservative tile diagonal and outer guard before removal.
	for donor in [layer,(layer+1)%3,(layer+2)%3]:
		var candidates:Array[Vector2i]=[]
		var far_guard:=maxf(_stable_priority_radius(donor)+1.0,_stable_ranges(donor).y+_stable_size(donor)*.707107+1.0)
		for k in stable_layers[donor]:
			if _stable_cell_center(k,donor).distance_to(center)>far_guard and not _stable_tire_guard_has(_stable_cell_center(k,donor),donor):candidates.append(k)
		candidates.sort_custom(func(a,b):return _stable_cell_center(a,donor).distance_squared_to(center)>_stable_cell_center(b,donor).distance_squared_to(center))
		for k in candidates:
			if _stable_fits(layer,plan,dist):return
			var part:Dictionary=stable_layers[donor][k]
			if donor!=layer:
				var reserve:=_stable_minimum_reserve(donor)
				if stable_counts[donor]-int(part.count)<reserve.x or stable_triangles[donor]-int(part.tris)<reserve.y:continue
			var fully_faded:=true
			for plant in part.records:
				if center.distance_to(plant.p)<_stable_ranges(donor).y+.5:fully_faded=false;break
			if not fully_faded:continue
			stable_faded_reclaims+=1;stable_faded_reclaimed_roots+=int(part.count)
			stable_reclaimed_hold[donor][k]=true
			_stable_drop(k,donor)

func _stable_reindex(key:Vector2i)->void:
	var nodes:Array[MultiMeshInstance3D]=[];var data:Array[Dictionary]=[];var roles:Dictionary={};var count:=0;var tris:=0
	for layer in [0,1]:
		if not stable_layers[layer].has(key):continue
		var part:Dictionary=stable_layers[layer][key]
		nodes.append_array(part.nodes);data.append_array(part.records);count+=int(part.count);tris+=int(part.tris)
		for k in part.roles:roles[k]=int(roles.get(k,0))+int(part.roles[k])
	if nodes.is_empty():live.erase(key)
	else:live[key]={"tier":2 if stable_layers[1].has(key) else 1,"nodes":nodes,"records":data,"count":count,"tris":tris,"roles":roles}

func _stable_add(key:Vector2i,layer:int,plan:Dictionary)->void:
	var nodes:Array[MultiMeshInstance3D]=[]
	var origin:=Vector3(key.x*_stable_size(layer),0.,key.y*_stable_size(layer))
	for role:int in plan.groups:
		var all_group_start:=_stable_perf_start()
		var arr:Array=plan.groups[role];var mesh:=_stable_mesh(role,layer)
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=arr.size()
		var bounds:=AABB()
		var individual_start:=_stable_perf_start()
		for i in arr.size():
			var t:Transform3D=arr[i].pose;t.origin-=origin
			mm.set_instance_transform(i,t)
			var c:Color=arr[i].color;c.a=float(layer)*.5;mm.set_instance_custom_data(i,c)
			var b:AABB=t*mesh.get_aabb();bounds=b if i==0 else bounds.merge(b)
		if stable_perf_enabled:_stable_perf_record("individual_upload_aabb",individual_start,arr.size())
		# Include actual transformed blade meshes + conservative wind/bend
		# displacement. No renderer-specific distance fade or fake shadow.
		mm.custom_aabb=bounds.grow(.5)
		var node:=MultiMeshInstance3D.new();node.name="StableGround_%d_%d_%d_%d"%[layer,key.x,key.y,role];node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if role<10 and ((layer==1 and (not low or role in [5,6])) or (layer==2 and not low)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node);node.position=origin;nodes.append(node)
		if stable_perf_enabled:_stable_perf_record("group_total",all_group_start,arr.size())
	var part:Dictionary={"nodes":nodes,"records":plan.records,"count":plan.count,"tris":plan.tris,"roles":plan.roles}
	stable_layers[layer][key]=part;stable_counts[layer]+=int(plan.count);stable_triangles[layer]+=int(plan.tris)
	for d in plan.records:
		if center.distance_to(d.p)<=12.0:
			if stable_priming:stable_prime_near_added+=1
			else:stable_near_added+=1
	if layer==2:
		close_live[key]=part;close_instances+=int(plan.count);close_triangles+=int(plan.tris)
	else:
		instances+=int(plan.count);triangles+=int(plan.tris)
		for role in plan.roles:role_counts[role]=int(role_counts.get(role,0))+int(plan.roles[role])
		_stable_reindex(key)
	rebuilds+=1;stable_builds+=1

func _stable_drop(key:Vector2i,layer:int)->void:
	var part:Dictionary=stable_layers[layer][key]
	for d in part.records:
		if center.distance_to(d.p)<=12.0:stable_near_removed+=1
	for node in part.nodes:remove_child(node);node.queue_free()
	stable_layers[layer].erase(key);stable_counts[layer]-=int(part.count);stable_triangles[layer]-=int(part.tris)
	if layer==2:
		close_live.erase(key);close_instances-=int(part.count);close_triangles-=int(part.tris)
	else:
		instances-=int(part.count);triangles-=int(part.tris)
		for role in part.roles:role_counts[role]=int(role_counts.get(role,0))-int(part.roles[role])
		_stable_reindex(key)
	stable_evictions+=1

func _stable_sync(pos:Vector3,force:=false,prime_now:=false)->void:
	if models.is_empty():return
	_stable_set_camera(pos);center=Vector2(pos.x,pos.z)
	var moved:=center.distance_to(last_center) if last_center.is_finite() else INF
	if moved>14.0:prime_now=true
	var waiting_near:=budget_blocked.values().has(1)
	var tire_guard:=_stable_tire_guard_center()
	var tire_guard_moved:=tire_guard.is_finite() and (not stable_last_tire_guard.is_finite() or tire_guard.distance_to(stable_last_tire_guard)>=2.0)
	if not force and not prime_now and moved<2.0 and pending==0 and close_pending==0 and not waiting_near and not tire_guard_moved:return
	stable_last_tire_guard=tire_guard
	# Near-priority budget-denied cells are not permanently cached: retry
	# after any changed residency or urgent prefetch, even at a settled eye.
	if waiting_near:
		for k in budget_blocked.keys():
			if int(budget_blocked[k])==1:budget_blocked.erase(k)
	last_center=center
	stable_priming=prime_now or force
	if force or prime_now or tire_guard_moved or not budget_anchor.is_finite() or center.distance_to(budget_anchor)>=2.0:
		budget_blocked.clear();budget_anchor=center
	var start:=Time.get_ticks_usec()
	var dropped_before:=stable_evictions
	for layer in 3:
		var exit_range:=_stable_exit_radius(layer)
		for key in stable_layers[layer].keys():
			if _stable_cell_center(key,layer).distance_to(center)>exit_range and not _stable_tire_guard_has(_stable_cell_center(key,layer),layer):
				_stable_drop(key,layer)
		for key in stable_natural_empty[layer].keys():
			if _stable_cell_center(key,layer).distance_to(center)>exit_range:stable_natural_empty[layer].erase(key)
		for key in stable_plan_cache[layer].keys():
			if _stable_cell_center(key,layer).distance_to(center)>exit_range:stable_plan_cache[layer].erase(key)
		for key in stable_reclaimed_hold[layer].keys():
			if _stable_cell_center(key,layer).distance_to(center)>exit_range:stable_reclaimed_hold[layer].erase(key)
	for key in stable_core_cache.keys():
		if _stable_cell_center(key,0).distance_to(center)>_stable_exit_radius(0):stable_core_cache.erase(key)
	if stable_evictions>dropped_before:budget_blocked.clear()
	pending=0;close_pending=0
	# Near turf first, then close detail and sparse core. Each has a separate
	# immutable density/triangle allocation; core can't evict detail or turf.
	for layer in [2,1,0]:
		var size:=_stable_size(layer);var radius:=_stable_load_radius(layer)
		var lower:=center-Vector2.ONE*radius;var upper:=center+Vector2.ONE*radius
		if layer==2 and tire_guard.is_finite():
			var a:=tire_guard-Vector2.ONE*TIRE_CLOSE_GUARD_M;var b:=tire_guard+Vector2.ONE*TIRE_CLOSE_GUARD_M
			lower=Vector2(minf(lower.x,a.x),minf(lower.y,a.y));upper=Vector2(maxf(upper.x,b.x),maxf(upper.y,b.y))
		var first:=_key(lower,size);var end:=_key(upper,size)
		var keys:Array[Vector2i]=[]
		for x in range(first.x,end.x+1):
			for z in range(first.y,end.y+1):
				var key:=Vector2i(x,z);var pt:=_stable_cell_center(key,layer)
				if pt.distance_to(center)>radius and not _stable_tire_guard_has(pt,layer):continue
				if not Rect2(profile.minimum-Vector2.ONE*size,profile.dimensions()+Vector2.ONE*size*2).has_point(pt):continue
				if stable_layers[layer].has(key) or stable_natural_empty[layer].has(key):continue
				if stable_reclaimed_hold[layer].has(key):
					# Do not recreate an invisible reclaimed cell immediately.
					# Re-enable before its nearest root can enter the fade band,
					# or earlier once actual foreground guard reaches it.
					var wake_radius:=maxf(_stable_priority_radius(layer),_stable_ranges(layer).y+size*.707107+2.0)
					if pt.distance_to(center)>wake_radius and not _stable_tire_guard_has(pt,layer):continue
					stable_reclaimed_hold[layer].erase(key)
				keys.append(key)
		keys.sort_custom(func(a,b):return _stable_cell_center(a,layer).distance_squared_to(center)<_stable_cell_center(b,layer).distance_squared_to(center))
		var built:=0
		for key in keys:
			var blocked_id:=Vector3i(layer,key.x,key.y)
			if budget_blocked.has(blocked_id):continue
			var cell_center:=_stable_cell_center(key,layer)
			var eye_dist:=cell_center.distance_to(center)
			var tire_prefetch:=_stable_tire_guard_has(cell_center,layer)
			var dist:=minf(eye_dist,cell_center.distance_to(tire_guard)) if tire_prefetch else eye_dist
			var immediate:=force or dist<=_stable_priority_radius(layer)
			var frame_cap:=1 if layer==2 else 2
			if not immediate and (built>=frame_cap or (built>0 and Time.get_ticks_usec()-start>=14000)):
				if layer==2:close_pending+=1
				else:pending+=1
				continue
			var plan:=_stable_plan(key,layer)
			if int(plan.count)==0:
				# Genuine empty habitat only. Never mark budget-denied roots.
				stable_natural_empty[layer][key]=true;continue
			if not _stable_fits(layer,plan,dist):_stable_reclaim_faded(layer,plan,dist)
			if not _stable_fits(layer,plan,dist):
				budget_blocked[blocked_id]=int(dist<=_stable_priority_radius(layer));budget_rejections+=1;continue
			if not _stable_within_layer(layer,plan,dist):stable_borrowed_builds+=1
			_stable_add(key,layer,plan);built+=1
			if tire_prefetch and eye_dist>radius:
				stable_tire_guard_builds+=1;stable_tire_guard_roots+=int(plan.count)
	if prime_now:stable_primes+=1
	stable_priming=false
	peak_cells=maxi(peak_cells,live.size());peak_instances=maxi(peak_instances,instances);peak_triangles=maxi(peak_triangles,triangles)
	peak_total_instances=maxi(peak_total_instances,instances+close_instances);peak_total_triangles=maxi(peak_total_triangles,triangles+close_triangles)
	var elapsed_ms:=float(Time.get_ticks_usec()-start)/1000.
	max_build_ms=maxf(max_build_ms,elapsed_ms)
	if not prime_now and not force:max_incremental_build_ms=maxf(max_incremental_build_ms,elapsed_ms)
	if stable_perf_enabled:_stable_perf_record("sync_prime" if prime_now or force else "sync_incremental",start)

func prime_tire(pos:Vector3)->void:
	if not stable_stream:return
	if open_grass_enabled:stable_tire=pos
	var jump:=not last_tire_prime.is_finite() or planar_gap(last_tire_prime,pos)>24.0
	last_tire_prime=pos
	if jump:_stable_sync(pos,false,true)

static func planar_gap(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()
