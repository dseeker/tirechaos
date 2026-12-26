class_name HighlandSurveyEcology
extends RegionalGroundEcology
## Shared exact-source mask, deterministic botanical placement and real authored source LODs.
## Plants and partially embedded microclasts are cosmetic; existing measured-rock bodies are unchanged.
var art:HighlandSurveyArt
var summer_moor:bool=false
const MICRO_ROCK:="res://assets/models/caldera_angular_stone_lod120.glb"
func setup(owner:MountainWorld,habitat:HighlandSurveyArt,low_budget:bool)->bool:
	world=owner;profile=world.regional_profile;art=habitat;low=low_budget;stage=1
	summer_moor=HighlandSurveyArt.summer_moor_enabled()
	if not _load_survey_assets():return false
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
func _load_survey_assets()->bool:
	for id in ["grass_medium_01","grass_medium_02"]:
		var near:=_grass_assets(id,"near");var far:=_grass_assets(id,"far")
		var keys:=near.keys();keys.sort()
		for variant in keys:
			if not far.has(variant):return false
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
	# Retain a clear aiming circle, but don't leave a 24m-wide lawn crater
	# in the native botanical profile. All target and rigid-rock clearance stays.
	_block(Vector2(-12,0),3.0 if summer_moor else 12.)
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
			var n:=profile.normal_at(p.x,p.y)
			var plant:=art.sample("plant_likelihood",p);var cover:=art.sample("habitat_weights",p)
			var e:=art.sample("geom_exposure",p)
			var role:=-1;var target_height:=0.
			var heath:=plant.r*smoothstep(.57,.90,n.y)*.86
			var grass:=plant.g*smoothstep(.61,.92,n.y)*.95
			var clast:=plant.b*(1.-e.r*.35)*.48
			if summer_moor:
				# Same deterministic lattice and stable LOD identities. Only
				# suitable existing skin grows denser; exposed rock stays bare.
				heath=minf(.91,heath*1.35)
				grass=minf(.96,grass*1.75)
			if selector<.36 and chance<heath:
				role=5;target_height=lerpf(.18,.48,scale)
			elif selector<.82 and chance<grass:
				role=absi(cell.x*4117+cell.y*5911+x*37+z*13)%5;target_height=lerpf(.16,.48 if summer_moor else .42,scale)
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
func _sync_close(_at:Vector2,_force:bool)->int:return 0
func _fits_coarse(count:int,tris:int)->bool:
	return instances+count<=(2500 if low else 4200) and triangles+tris<=(380000 if low else 640000)

func snapshot()->Dictionary:
	var result:=super.snapshot()
	result["summer_moor"]=summer_moor
	return result
