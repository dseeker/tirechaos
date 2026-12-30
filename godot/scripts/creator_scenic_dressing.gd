extends RefCounted
## Pure Creator visual environment. Existing playable EditableHill shape,
## bounds, props, import/layout, scoring and physics remain authoritative.
const GROUND=preload("res://shaders/creator_scenic_ground.gdshader")
const RINGS=[0.0,4.0,12.0,30.0,65.0,140.0,280.0,480.0]
const TREE_NEAR="res://assets/models/upland_mature/scots-pine/scots-pine_lod2.glb"
const TREE_FAR="res://assets/models/upland_mature/silver-birch/silver-birch_lod2.glb"
static func material_for(bounds:Rect2)->ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=GROUND
	m.set_shader_parameter("editable_min",bounds.position)
	m.set_shader_parameter("editable_max",bounds.end)
	for item in [
		["leaf_color","leafy_grass_albedo"],["leaf_normal","leafy_grass_normal"],["leaf_roughness","leafy_grass_roughness"],
		["short_color","short_grass_albedo"],["short_normal","short_grass_normal"],["short_roughness","short_grass_roughness"],
		["path_color","grass_path_2_albedo"],["path_normal","grass_path_2_normal"],["path_roughness","grass_path_2_roughness"]]:
		m.set_shader_parameter(String(item[0]),load("res://assets/terrain/"+String(item[1])+".jpg"))
	return m
static func _height(p:Vector2,bounds:Rect2,hill:Callable,noise:FastNoiseLite)->float:
	var e:=p.clamp(bounds.position,bounds.end)
	var distance:=p.distance_to(e)
	var base:=float(hill.call(e.x,e.y))
	if distance<=.0001:return base-.008
	var stretch:=smoothstep(0.0,38.0,distance)
	var hills:=noise.get_noise_2d(p.x,p.y)*clampf(15.0+distance*.09,15.0,39.0)
	var far_y:=-15.0-distance*.038+hills
	return lerpf(base-.008,far_y,stretch)
static func _normal(p:Vector2,bounds:Rect2,hill:Callable,noise:FastNoiseLite)->Vector3:
	var d:=.35
	return Vector3(_height(p-Vector2(d,0),bounds,hill,noise)-_height(p+Vector2(d,0),bounds,hill,noise),2.0*d,_height(p-Vector2(0,d),bounds,hill,noise)-_height(p+Vector2(0,d),bounds,hill,noise)).normalized()
static func _ring_p(edge:Vector2,bounds:Rect2,offset:float)->Vector2:
	var half:=bounds.size*.5;var center:=bounds.get_center()
	return center+(edge-center)*((half+Vector2.ONE*offset)/half)
static func _vertex(st:SurfaceTool,p:Vector2,bounds:Rect2,hill:Callable,noise:FastNoiseLite)->void:
	st.set_normal(_normal(p,bounds,hill,noise));st.set_uv(p/3.2)
	st.add_vertex(Vector3(p.x,_height(p,bounds,hill,noise),p.y))
static func _mesh_entries(n:Node,tr:Transform3D,rows:Array[Dictionary])->void:
	var local:=tr
	if n is Node3D:local=tr*(n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh!=null:
		var mi:=n as MeshInstance3D
		rows.append({"mesh":mi.mesh,"local":local,"material":mi.material_override})
	for child in n.get_children():_mesh_entries(child,local,rows)
static func _populate_trees(owner:Node3D,path:String,points:Array[Dictionary])->int:
	if points.is_empty():return 0
	var scene:=load(path) as PackedScene
	if scene==null:return 0
	var source:=scene.instantiate();var parts:Array[Dictionary]=[]
	_mesh_entries(source,Transform3D.IDENTITY,parts);source.free()
	if parts.is_empty():return 0
	var bounds:=AABB();var first:=true
	for item in parts:
		var tr:Transform3D=item.local
		var mesh:Mesh=item.mesh
		var b:=tr*mesh.get_aabb()
		bounds=b if first else bounds.merge(b);first=false
	if bounds.size.y<.03:return 0
	var foot:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	for index in parts.size():
		var part:Dictionary=parts[index];var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=part.mesh;mm.instance_count=points.size()
		for i in points.size():
			var item:Dictionary=points[i]
			var basis:=Basis(Vector3.UP,float(item.angle)).scaled(Vector3.ONE*float(item.height)/bounds.size.y)
			var position:Vector3=item.position
			var mount:=Transform3D(basis,position-basis*foot)
			mm.set_instance_transform(i,mount*part.local)
		var inst:=MultiMeshInstance3D.new();inst.name="ScenicTreeBatch_%d"%index;inst.multimesh=mm;inst.material_override=part.material
		owner.add_child(inst)
	return points.size()
static func add_scenery(terrain:Node3D,bounds:Rect2,columns:int,rows:int,hill:Callable,material:ShaderMaterial)->Node3D:
	var root:=Node3D.new();root.name="CreatorScenicBackdrop";terrain.add_child(root)
	var noise:=FastNoiseLite.new();noise.seed=62031;noise.frequency=.014;noise.fractal_octaves=4
	var edge:Array[Vector2]=[]
	for i in columns:edge.append(Vector2(bounds.position.x+float(i)*bounds.size.x/columns,bounds.position.y))
	for j in rows:edge.append(Vector2(bounds.end.x,bounds.position.y+float(j)*bounds.size.y/rows))
	for i in columns:edge.append(Vector2(bounds.end.x-float(i)*bounds.size.x/columns,bounds.end.y))
	for j in rows:edge.append(Vector2(bounds.position.x,bounds.end.y-float(j)*bounds.size.y/rows))
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS.size()-1:
		for i in edge.size():
			var j:=(i+1)%edge.size()
			var a:=_ring_p(edge[i],bounds,float(RINGS[r]));var b:=_ring_p(edge[j],bounds,float(RINGS[r]))
			var c:=_ring_p(edge[i],bounds,float(RINGS[r+1]));var d:=_ring_p(edge[j],bounds,float(RINGS[r+1]))
			# Same clockwise top-facing convention as the existing playable
			# mesh; actual normals are computed from the same analytic field.
			for p in [a,c,b,b,c,d]:_vertex(st,p,bounds,hill,noise)
	st.generate_tangents()
	var mesh:=st.commit();var hills:=MeshInstance3D.new();hills.name="DistantHills";hills.mesh=mesh;hills.material_override=material;root.add_child(hills)
	var rng:=RandomNumberGenerator.new();rng.seed=62032
	var near:Array[Dictionary]=[];var far:Array[Dictionary]=[]
	for i in 108:
		var e:Vector2=edge[rng.randi_range(0,edge.size()-1)]
		var offset:=rng.randf_range(15.0,52.0) if i<32 else rng.randf_range(55.0,210.0)
		var p:=_ring_p(e,bounds,offset)+Vector2(rng.randf_range(-4.0,4.0),rng.randf_range(-4.0,4.0))
		if bounds.grow(10.0).has_point(p):continue
		if _normal(p,bounds,hill,noise).y<.60:continue
		var item:Dictionary={"position":Vector3(p.x,_height(p,bounds,hill,noise),p.y),"angle":rng.randf_range(0,TAU),"height":rng.randf_range(4.0,9.5) if i<32 else rng.randf_range(5.0,12.0)}
		if i<32:near.append(item)
		else:far.append(item)
	var trees:=Node3D.new();trees.name="DistantTrees";root.add_child(trees)
	var near_count:=_populate_trees(trees,TREE_NEAR,near);var far_count:=_populate_trees(trees,TREE_FAR,far)
	root.set_meta("actual_scenic_tree_count",near_count+far_count)
	root.set_meta("actual_scenic_mesh_faces",mesh.get_faces().size()/3)
	root.set_meta("scenic_noninteractive_outside_editable_hill",true)
	return root
static func _box(root:Node3D,size:Vector3,pos:Vector3,mat:Material)->void:
	var body:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=size;body.mesh=mesh;body.material_override=mat;body.position=pos;root.add_child(body)
static func ramp_visual()->Node3D:
	# All render pieces fit inside the unchanged 3x.23x1.8m ramp hull.
	var root:=Node3D.new();root.name="CreatorTimberRamp"
	var timber:=StandardMaterial3D.new();timber.albedo_texture=load("res://assets/terrain/farm_wood_albedo.jpg")
	timber.normal_enabled=true;timber.normal_texture=load("res://assets/terrain/farm_wood_normal.jpg")
	timber.roughness_texture=load("res://assets/terrain/farm_wood_roughness.jpg");timber.roughness=.91
	timber.uv1_scale=Vector3(1.0,1.3,1.0)
	var steel:=StandardMaterial3D.new();steel.albedo_color=Color("#41484a");steel.metallic=.55;steel.roughness=.74
	_box(root,Vector3(2.96,.04,1.78),Vector3(0,-.095,0),steel)
	for i in 10:
		_box(root,Vector3(.294,.19,1.68),Vector3(-1.35+float(i)*.30,.015,0),timber)
	for side:float in [-1.0,1.0]:
		_box(root,Vector3(3.0,.13,.06),Vector3(0,-.035,side*.867),steel)
	for i in 6:
		for side:float in [-1.0,1.0]:
			var bolt:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
			mesh.top_radius=.025;mesh.bottom_radius=.025;mesh.height=.006;mesh.radial_segments=12
			bolt.mesh=mesh;bolt.material_override=steel;bolt.position=Vector3(-1.25+float(i)*.5,.111,side*.75);root.add_child(bolt)
	return root
