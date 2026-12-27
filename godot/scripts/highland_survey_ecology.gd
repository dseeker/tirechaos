class_name HighlandSurveyEcology
extends RegionalGroundEcology
## Shared exact-source mask, deterministic botanical placement and real authored source LODs.
## Plants and partially embedded microclasts are cosmetic; existing measured-rock bodies are unchanged.
var art:HighlandSurveyArt
var native_full_grass_count:=0
var source_near_turf:=false
var source_turf_mats:Array[ShaderMaterial]=[]
var actual_contact:=false
var contact_radius:=0.
var contact_width:=0.
var contact_axis:=Vector2.RIGHT
var source_turf_models:Array[Dictionary]=[]
const FULL_SOURCE:="res://assets/highland_observed_vegetation/"
const MICRO_ROCK:="res://assets/models/caldera_angular_stone_lod120.glb"
func setup(owner:MountainWorld,habitat:HighlandSurveyArt,low_budget:bool)->bool:
	world=owner;profile=world.regional_profile;art=habitat;low=low_budget;stage=1
	source_near_turf=art.observed and not OS.has_feature("web") and not low_budget and "--highland-source-near-turf" in OS.get_cmdline_user_args()
	if not _load_survey_assets():return false
	if source_near_turf and not _load_near_turf():return false
	_survey_clearance()
	return true
func _matched_far(near:Mesh,far:Mesh)->Mesh:
	# Original reduced botanical cards sometimes omit the tallest/outermost
	# blade. Match source near dimensions so the same plant does not shrink
	# or jump at the deterministic streamed LOD boundary.
	if near==null or far==null:return far
	var n:=near.get_aabb().size;var f:=far.get_aabb().size
	var scale:=Vector3(n.x/maxf(.001,f.x),n.y/maxf(.001,f.y),n.z/maxf(.001,f.z))
	return _root_mesh(far,Transform3D(Basis.from_scale(scale),Vector3.ZERO))
func _full_grass_assets(id:String)->Dictionary:
	var path:=FULL_SOURCE+id+"/"+id+"_full.gltf"
	if not ResourceLoader.exists(path):return {}
	var scene:PackedScene=load(path)
	if scene==null:return {}
	var source:=scene.instantiate();var out:Dictionary={}
	for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null:continue
		var key:=str(mi.name).trim_prefix(id+"_").trim_suffix("_LOD0")
		out[key]=_root_mesh(mi.mesh,mi.transform)
	source.free()
	return out
func _load_survey_assets()->bool:
	var full:=art.observed and not OS.has_feature("web") and "--highland-observed-full-plants" in OS.get_cmdline_user_args()
	if full and FileAccess.get_sha256(FULL_SOURCE+"SOURCES.json")!="bd7dd7798a4050ab446f97a9c0fe3eb9656690d20ac42721ef31ff3999178a5d":return false
	for id in ["grass_medium_01","grass_medium_02"]:
		var near:=_grass_assets(id,"near");var far:=_grass_assets(id,"far")
		var authored:=_full_grass_assets(id) if full else {}
		var keys:=near.keys();keys.sort()
		for variant in keys:
			if not far.has(variant):return false
			if full:
				if not authored.has(variant):return false
				near[variant]=authored[variant]
				native_full_grass_count+=1
			if not _register("grass",near[variant],_matched_far(near[variant],far[variant]),load("res://assets/models/upland_ground/"+id+"_padded_color.png"),load("res://assets/irish_surface/"+id+"_normal.jpg")):return false
	if models.size()!=5:return false
	var heath_near:=_botanical("heather-clump",1);var heath_far:=_botanical("heather-clump",2)
	if not _register("heather",heath_near,_matched_far(heath_near,heath_far)):return false
	var rock_source:PackedScene=load(MICRO_ROCK)
	if rock_source==null:return false
	var source:=rock_source.instantiate();var rock:Mesh
	for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		if mi.mesh!=null:rock=_root_mesh(mi.mesh,mi.transform);break
	source.free()
	if rock==null:return false
	models.append({"kind":"microclast","near":rock,"far":rock,"near_tris":rock.get_faces().size()/3,"far_tris":rock.get_faces().size()/3,"height":rock.get_aabb().size.y})
	return true
func _block(p:Vector2,radius:float)->void:
	var r:=radius+.25
	var a:=_key(p-Vector2.ONE*r,CLEAR);var b:=_key(p+Vector2.ONE*r,CLEAR)
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var k:=Vector2i(x,z)
			if not clear_grid.has(k):clear_grid[k]=[]
			clear_grid[k].append(Vector3(p.x,p.y,r))
func _survey_clearance()->void:
	_block(Vector2(-12,0),12.)
	for child in world.targets.get_children():
		if child is Node3D:_block(Vector2(child.position.x,child.position.z),2.6)
	for body in world.find_children("*","StaticBody3D",true,false):
		if body.has_meta("highland_survey_radius"):
			_block(Vector2(body.position.x,body.position.z),float(body.get_meta("highland_survey_radius")))
func records(cell:Vector2i,tier:int)->Array[Dictionary]:
	var groups:Array[Dictionary]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=562773+cell.x*73856093+cell.y*19349663
	var origin:=Vector2(cell)*CELL
	const SURVEY_GRID:=15
	for x in SURVEY_GRID:
		for z in SURVEY_GRID:
			var p:=origin+Vector2(x+rng.randf(),z+rng.randf())*(CELL/SURVEY_GRID)
			var chance:=rng.randf();var selector:=rng.randf();var scale:=rng.randf();var yaw:=rng.randf()*TAU
			var hue:=rng.randf();var rank:=rng.randf()
			if tier==1 and (x%3!=0 or z%3!=0):continue
			if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not _is_clear(p):continue
			if art.observed and art.class_at(p) in [-1,0,1,21,22,25,26,27,28,29]:continue
			var n:=profile.normal_at(p.x,p.y)
			var plant:=art.sample("plant_likelihood",p);var cover:=art.sample("habitat_weights",p)
			var e:=art.sample("geom_exposure",p)
			var role:=-1;var target_height:=0.
			var heath:=plant.r*smoothstep(.57,.90,n.y)*.86
			var grass:=plant.g*smoothstep(.61,.92,n.y)*.95
			var clast:=plant.b*(1.-e.r*.35)*.48
			if selector<.36 and chance<heath:
				role=5;target_height=lerpf(.18,.48,scale)
			elif selector<.82 and chance<grass:
				role=absi(cell.x*4117+cell.y*5911+x*37+z*13)%5;target_height=lerpf(.16,.42,scale)
			elif selector>=.82 and chance<clast:
				role=6;target_height=lerpf(.025,.065,scale)
			if role<0:continue
			var m:Dictionary=models[role];var factor:=target_height/maxf(.001,float(m.height))
			var h:=world.surface_fx_height(p.x,p.y)
			var root:=Vector3(p.x,h-(target_height*.37 if role==6 else .025),p.y)
			var axis:=Vector3.RIGHT.slide(n).normalized()
			if axis.length_squared()<.001:axis=Vector3.FORWARD.slide(n).normalized()
			var orientation:=Basis(axis,n,axis.cross(n)).rotated(n,yaw) if role==6 else Basis(Vector3.UP,yaw)
			var pose:=Transform3D(orientation.scaled(Vector3(factor*(1.22 if role<5 else 1.),factor,factor*(1.22 if role<5 else 1.))),root)
			groups.append({"role":role,"p":p,"pose":pose,"color":Color(hue,plant.a,rank,1.),"wet":plant.a,"cover":cover,"rank":rank,"height":target_height})
	return groups
func _load_near_turf()->bool:
	# Existing licensed original Poly Haven tiny blades and UVs, not an
	# invented green billboard, species survey or collision hull.
	const PATH:="res://assets/irish_surface/grass_medium_01.glb"
	if FileAccess.file_exists(PATH) and FileAccess.get_sha256(PATH)!="84da62172126a60d394706332a6e4c4386f5243e8df9de738edecfba85994c8b":return false
	var packed:=load(PATH) as PackedScene
	if packed==null:return false
	var source:=packed.instantiate()
	for name in ["tiny_a","tiny_e","tiny_f"]:
		var asset:Mesh
		for mi:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if str(mi.name)==name and mi.mesh!=null:asset=_root_mesh(mi.mesh,mi.transform);break
		if asset==null:source.free();return false
		var expected:int={"tiny_a":79,"tiny_e":62,"tiny_f":60}[name]
		if asset.get_faces().size()/3!=expected:source.free();return false
		if not _register("turf",asset,asset.duplicate() as Mesh,load("res://assets/models/upland_ground/grass_medium_01_padded_color.png"),load("res://assets/irish_surface/grass_medium_01_normal.jpg")):source.free();return false
		source_turf_models.append({"original_source_mesh":name,"triangles":expected,"dimensions_m":str(asset.get_aabb().size)})
	source.free()
	for mat in mats:
		mat.set_shader_parameter("source_turf_contact_response",true)
		source_turf_mats.append(mat)
	print("HIGHLAND NEAR TURF ORIGINAL SOURCE ",JSON.stringify(source_turf_models))
	return models.size()==10
func close_records(key:Vector2i)->Array[Dictionary]:
	if not source_near_turf:return []
	const N:=30
	var rng:=RandomNumberGenerator.new();rng.seed=792431+stage*1931+key.x*73856093+key.y*19349663
	var corner:=Vector2(key)*CLOSE_CELL;var records_out:Array[Dictionary]=[]
	for i in N:
		for j in N:
			var p:=corner+Vector2(i+rng.randf(),j+rng.randf())*(CLOSE_CELL/N)
			var chance:=rng.randf();var size:=rng.randf();var yaw:=rng.randf()*TAU;var hue:=rng.randf();var rank:=rng.randf()
			if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or not _is_clear(p) or world.in_lake(p.x,p.y):continue
			if art.class_at(p) in [-1,0,1,21,22,25,26,27,28,29]:continue
			var role_weight:=art.sample("habitat_weights",p);var likelihood:=art.sample("plant_likelihood",p)
			if role_weight.r<.22 or chance>clampf(likelihood.g*.85+role_weight.r*.20-role_weight.a*.55,0.,.86):continue
			var n:=profile.normal_at(p.x,p.y)
			if n.y<.80:continue
			var role:=7+absi(key.x*2999+key.y*4973+i*37+j*17)%3
			var h:=world.surface_fx_height(p.x,p.y)
			# Plausible 9-16cm turf; uniform source-proportional scaling, no inflated blades.
			var target_height:=lerpf(.09,.16,size);var factor:=target_height/maxf(.001,float(models[role].height))
			var pose:=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*factor),Vector3(p.x,h-.012,p.y))
			records_out.append({"role":role,"p":p,"pose":pose,"color":Color(hue,likelihood.a,rank,1.),"rank":rank})
	records_out.sort_custom(func(a,b):return a.rank<b.rank)
	return records_out
func _create_close(key:Vector2i,plants:Array[Dictionary])->bool:
	var ok:=super._create_close(key,plants)
	if source_near_turf and close_live.has(key):close_live[key]["source_records"]=plants.slice(0,int(close_live[key].count))
	return ok
func _sync_close(at:Vector2,force:bool)->int:
	return super._sync_close(at,force) if source_near_turf else 0
func set_source_turf_contact(radius:float,width:float,axis:Vector2,grounded:bool)->void:
	if not source_near_turf:return
	actual_contact=grounded;contact_radius=radius;contact_width=width
	contact_axis=axis.normalized() if axis.length_squared()>.0001 else Vector2.RIGHT
	for mat in source_turf_mats:
		mat.set_shader_parameter("source_turf_ground_contact",grounded)
		mat.set_shader_parameter("source_turf_radius_m",radius)
		mat.set_shader_parameter("source_turf_width_m",width)
		mat.set_shader_parameter("source_turf_axis",contact_axis)
func source_turf_witness(tire:Vector3)->Dictionary:
	var near_count:=0;var min_distance:=INF;var max_bend:=0.;var valid:=source_near_turf;var shown:=0;var actual_native_count:=0;var native_near:=0
	var p:=Vector2(tire.x,tire.z);var roller:=Vector2(-contact_axis.y,contact_axis.x)
	for d in close_live.values():
		if DisplayServer.get_name()!="headless":
			for node:MultiMeshInstance3D in d.nodes:
				for i in node.multimesh.instance_count:
					var root:Vector3=node.global_transform*node.multimesh.get_instance_transform(i).origin
					actual_native_count+=1
					var rel:=Vector2(root.x,root.z)-p
					var e:=Vector2(rel.dot(contact_axis)/maxf(.08,contact_width*.5+.08),rel.dot(roller)/maxf(.1,contact_radius*.65+.10)).length()
					if e<1.28:native_near+=1
		var records: Array=d.get("source_records",[])
		valid=valid and records.size()==int(d.count)
		for row in records:
			var q:Vector2=row.p;min_distance=minf(min_distance,p.distance_to(q));shown+=1
			var rel:=q-p;var e:=Vector2(rel.dot(contact_axis)/maxf(.08,contact_width*.5+.08),rel.dot(roller)/maxf(.1,contact_radius*.65+.10)).length()
			var bend:=1.-smoothstep(.72,1.28,e)
			if bend>0.:near_count+=1;max_bend=maxf(max_bend,bend)
	return {"enabled":source_near_turf,"exact_original_models":source_turf_models,"actual_accepted_pose_count":shown,"actual_mesh_count":close_instances,"actual_mesh_triangles":close_triangles,"nearest_source_root_m":min_distance,"within_actual_tire_footprint":near_count,"max_visual_contact_weight":max_bend if actual_contact else 0.,"actual_terrain_contact":actual_contact,"actual_tire_radius_m":contact_radius,"actual_tire_width_m":contact_width,"actual_tire_axle_xz":str(contact_axis),"all_accepted_source_records_match":valid,"actual_native_multimesh_count":actual_native_count,"actual_native_roots_in_footprint":native_near,"render_only_no_collision":true}
func _fits_coarse(count:int,tris:int)->bool:
	return instances+count<=(2500 if low else 4200) and triangles+tris<=(380000 if low else 640000)
