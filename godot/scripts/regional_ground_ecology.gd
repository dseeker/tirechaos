class_name RegionalGroundEcology
extends Node3D
## Deterministic, metric-cell near botanical geometry. Terrain-wide
## habitat sampling; camera changes choose the LOD of a fixed cell, not
## the plant positions. Entire field is cosmetic, no generated collider.
const CELL:=16.0
const GRID:=22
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
# Web visual-only batching: combine identical mesh/LOD submissions from
# four neighbouring metric cells; retain the exact cell ledger and cap.
var web_batching:=false
var web_batches:Dictionary={}
var web_dirty:Dictionary={}

func configure(owner:RegionalUplandLandscape)->bool:
	geo=owner;world=geo.world;profile=geo.profile;low=geo.low_budget;stage=geo.stage
	web_batching=(OS.has_feature("web") or (DisplayServer.get_name()=="headless" and "--web-ecology-batch-qa" in OS.get_cmdline_user_args())) and not "--web-unbatched-ecology" in OS.get_cmdline_user_args()
	habitat_noise.seed=52483+stage*293;habitat_noise.frequency=.031;habitat_noise.fractal_octaves=3
	fine_noise.seed=81917+stage*797;fine_noise.frequency=.19;fine_noise.fractal_octaves=2
	if not _load_assets():return false
	_build_clearance()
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
	if tier==2 and groups.size()>(280 if low else 360):
		groups.sort_custom(func(a,b):return a.rank<b.rank)
		groups.resize(280 if low else 360)
	return groups

func _web_mark(key:Vector2i,close:bool)->void:
	if web_batching:
		web_dirty[Vector3i(floori(float(key.x)/2.),floori(float(key.y)/2.),int(close))]=true

func _web_flush()->void:
	if not web_batching:return
	for cell:Vector3i in web_dirty:
		for old:MultiMeshInstance3D in web_batches.get(cell,[]):
			remove_child(old);old.queue_free()
		web_batches.erase(cell)
		var is_close:bool=cell.z==1
		var ledger:Dictionary=close_live if is_close else live
		var grouped:Dictionary={}
		for dx in 2:
			for dz in 2:
				var key:=Vector2i(cell.x*2+dx,cell.y*2+dz)
				if not ledger.has(key):continue
				var d:Dictionary=ledger[key]
				for index in d.groups:
					# Keep near/far and cast-shadow policy distinct. No
					# new/random placement, LOD selection or plant budget.
					var id:=Vector3i(int(index) if is_close else index.x,1 if is_close else index.y,0 if is_close else int(d.tier))
					if not grouped.has(id):grouped[id]=[]
					grouped[id].append_array(d.groups[index])
		var nodes:Array[MultiMeshInstance3D]=[]
		var edge:float=(CLOSE_CELL if is_close else CELL)*2.
		var origin:=Vector3(cell.x*edge,0.,cell.y*edge)
		for index:Vector3i in grouped:
			var arr:Array=grouped[index];var model:Dictionary=models[index.x]
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
			mm.mesh=model.near if index.y>0 else model.far
			mm.instance_count=arr.size()
			for i in arr.size():
				var pose:Transform3D=arr[i].pose;pose.origin-=origin
				mm.set_instance_transform(i,pose);mm.set_instance_custom_data(i,arr[i].color)
			var node:=MultiMeshInstance3D.new();node.name="WebEcology_%d_%d_%d_%d_%d_%d"%[cell.x,cell.y,cell.z,index.x,index.y,index.z]
			node.multimesh=mm
			var cast:bool=not low if is_close else (index.z==2 and index.y>0 and (not low or index.x in [5,6]))
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end=(23. if low else 32.) if is_close else (70. if low else 105.)
			node.visibility_range_end_margin=4. if is_close else 8.
			add_child(node);node.position=origin;nodes.append(node)
		if not nodes.is_empty():web_batches[cell]=nodes
	web_dirty.clear()

func _remove(key:Vector2i)->void:
	var d:Dictionary=live[key]
	for node in d.nodes:remove_child(node);node.queue_free()
	instances-=int(d.count);triangles-=int(d.tris)
	for role in d.roles:role_counts[role]=int(role_counts.get(role,0))-int(d.roles[role])
	live.erase(key)
	_web_mark(key,false)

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
	for index in ([] if web_batching else by_role.keys()):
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
	live[key]={"tier":tier,"nodes":nodes,"count":plants.size(),"tris":tris,"roles":roles,"records":plants,"groups":by_role if web_batching else {}}
	_web_mark(key,false)
	instances+=plants.size();triangles+=tris
	for role in roles:role_counts[role]=int(role_counts.get(role,0))+int(roles[role])
	rebuilds+=1;return true

func sync(pos:Vector3,force:=false)->void:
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
	_web_flush()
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
	for node in d.nodes:remove_child(node);node.queue_free()
	close_instances-=int(d.count);close_triangles-=int(d.tris);close_live.erase(key)
	_web_mark(key,true)

func _create_close(key:Vector2i,plants:Array[Dictionary])->bool:
	var by:Dictionary={};var tris:=0;var count:=0
	var max_close:=1300 if low else 2500
	for d in plants:
		var model:Dictionary=models[d.role]
		var cost:int=model.near_tris
		if close_instances+count>=max_close or instances+close_instances+count>= (4200 if low else 9500) or triangles+close_triangles+tris+cost> (590000 if low else 1450000):break
		if not by.has(d.role):by[d.role]=[]
		by[d.role].append(d);tris+=cost;count+=1
	var nodes:Array[MultiMeshInstance3D]=[]
	for role in ([] if web_batching else by.keys()):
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
	close_live[key]={"nodes":nodes,"count":count,"tris":tris,"groups":by if web_batching else {}}
	_web_mark(key,true)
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
	clock+=delta;next_sync+=delta
	for m in mats:
		m.set_shader_parameter("clock",clock);m.set_shader_parameter("tire_position",tire);m.set_shader_parameter("tire_motion",motion)
	if next_sync<.15:return
	next_sync=0.
	var camera:=get_viewport().get_camera_3d()
	sync(camera.global_position if is_instance_valid(camera) else tire)

func snapshot()->Dictionary:
	var blocked_near:=0
	for tier in budget_blocked.values():
		if tier==2:blocked_near+=1
	return {"stage":stage,"low":low,"live_cells":live.size(),"instances":instances,"triangles":triangles,"roles":role_counts,"peak_cells":peak_cells,"peak_instances":peak_instances,"peak_triangles":peak_triangles,"rebuilds":rebuilds,"pending":pending,"budget_blocked":budget_blocked.size(),"blocked_near":blocked_near,"budget_rejections":budget_rejections,"close_pending":close_pending,"close_cells":close_live.size(),"close_instances":close_instances,"close_triangles":close_triangles,"total_instances":instances+close_instances,"total_triangles":triangles+close_triangles,"peak_total_instances":peak_total_instances,"peak_total_triangles":peak_total_triangles,"max_build_ms":max_build_ms,"web_batching":web_batching,"submitted_draw_nodes":get_child_count()}
