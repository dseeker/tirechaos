extends Node3D
## Genuine Poly Haven CC0 model replacements at existing physical bodies.
## No creation of a new collision obstacle and no target identity/pose changes.
const ASSET:="res://assets/swiss_last_light/"
const FIR_FULL:=ASSET+"fir_tree_01/fir_tree_01_c_full.gltf"
const PINE_FULL:=ASSET+"pine_sapling_small/pine_sapling_small_b_full.gltf"
const ROCK_FACE:=ASSET+"rock_face_02/rock_face_02_2k.gltf"
const ROCK_MOSS:=ASSET+"rock_moss_set_01/rock_moss_set_01_2k.gltf"
const TILE_LO:=Vector2(3040,720)
const TILE_HI:=Vector2(4040,1720)
const FULL_LIMIT:=2
var world:SwissTerrain
var landmarks:SwissLandmarks
var targets:SwissTargetField
var full:Mesh
var pine_full:Mesh
var rocks:Array[Mesh]=[]
var tree_nodes:Dictionary={}
var saplings:Dictionary={}
var tree_sites:Dictionary={}
var rock_specs:Dictionary={}
var replaced_rocks:Dictionary={}
var source_ready:=false
var active:=false
var last:=Vector3.INF
var tree_triangles:=0
var rock_triangles:=0
var _radius_cache:Dictionary={}
var _face_cache:Dictionary={}

static func requested()->bool:return not WebProfile.compatibility() and "--swiss-last-light-slice" in OS.get_cmdline_user_args()

func _meshes(path:String)->Array[Mesh]:
	var result:Array[Mesh]=[]
	if not ResourceLoader.exists(path):return result
	var packed:=load(path) as PackedScene
	if packed==null:return result
	var n:=packed.instantiate()
	for child in n.find_children("*","MeshInstance3D",true,false):
		if child.mesh!=null:result.append(child.mesh)
	n.free()
	return result

func configure(w:SwissTerrain,l:SwissLandmarks,t:SwissTargetField)->bool:
	world=w;landmarks=l;targets=t
	var a:=_meshes(FIR_FULL);var b:=_meshes(PINE_FULL)
	rocks=_meshes(ROCK_FACE);rocks.append_array(_meshes(ROCK_MOSS))
	if a.size()!=1 or b.size()!=1 or rocks.size()<2:
		push_warning("Last Light exact scan assets missing; preserve legacy tree/rock art")
		return false
	full=a[0];pine_full=b[0]
	for k in landmarks.tree_sites:
		for site in landmarks._all_tree_sites(k):tree_sites[site.id]=site
	for k in landmarks.forest_fill_sites:
		for site in landmarks._all_tree_sites(k):tree_sites[site.id]=site
	for k in targets.placements:
		for spec in targets.placements[k]:
			if spec.category=="rock":rock_specs[spec.id]=spec
	source_ready=true
	return true

func _in_tile(p:Vector2)->bool:return p.x>=TILE_LO.x and p.x<=TILE_HI.x and p.y>=TILE_LO.y and p.y<=TILE_HI.y
func _faces(mesh:Mesh)->int:
	var key:=mesh.get_instance_id()
	if _face_cache.has(key):return _face_cache[key]
	var count:=0
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		count+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
	_face_cache[key]=count
	return count
func _enclosing_radius(mesh:Mesh)->float:
	var key:=mesh.get_instance_id()
	if _radius_cache.has(key):return _radius_cache[key]
	var center:=mesh.get_aabb().get_center()
	var longest:=0.0
	for i in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(i)
		for p in a[Mesh.ARRAY_VERTEX]:longest=maxf(longest,p.distance_to(center))
	_radius_cache[key]=longest
	return longest
func _hide_slot(batch:MultiMeshInstance3D,index:int)->void:
	if not is_instance_valid(batch) or index<0 or index>=batch.multimesh.visible_instance_count:return
	batch.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),Vector3(0,-100000,0)))

func sync(p:Vector3)->void:
	if not source_ready:return
	var inside:=_in_tile(Vector2(p.x,p.z))
	if not inside:
		if active:
			# Restore old visual slots by requesting existing landmark redraw.
			landmarks.last_sync=Vector3.INF;landmarks.sync(p)
			for id in tree_nodes:
				if is_instance_valid(tree_nodes[id]):tree_nodes[id].queue_free()
			tree_nodes.clear()
			for id in saplings:
				if is_instance_valid(saplings[id]):saplings[id].queue_free()
			saplings.clear()
		active=false;last=Vector3.INF;return
	if active and last.is_finite() and p.distance_squared_to(last)<225.0:return
	active=true
	# Existing near tree site placements and collision cylinders stay intact.
	# At most two closest isolated tree sites use original full provider meshes.
	# The source preview rejected lower tree LODs (bare trunks); leave the
	# existing genuine Swiss conifer meshes on all remaining sites.
	# Legacy near mesh remains only at other sites, never an overlapping copy.
	var sorted:Array[Dictionary]=[]
	for id in landmarks.near_lookup:
		if not tree_sites.has(id) or not landmarks.active_trunks.has(id):continue
		var site:Dictionary=tree_sites[id]
		var q:Vector3=site.p
		if not _in_tile(Vector2(q.x,q.z)):continue
		sorted.append({"id":id,"distance":Vector2(q.x-p.x,q.z-p.z).length()})
	sorted.sort_custom(func(a,b):return a.distance<b.distance)
	var used:Dictionary={};tree_triangles=0
	for i in mini(sorted.size(),FULL_LIMIT):
		var id:String=sorted[i].id;var site:Dictionary=tree_sites[id]
		used[id]=true
		var model:MeshInstance3D=tree_nodes.get(id)
		if model==null:
			model=MeshInstance3D.new();model.name="AuthenticFir_"+id;add_child(model);tree_nodes[id]=model
		model.mesh=full
		var box:=model.mesh.get_aabb()
		var scale:float=site.height/maxf(.1,box.size.y)
		var basis:=Basis(Vector3.UP,site.yaw).scaled(Vector3.ONE*scale)
		var q:Vector3=site.p;q.y=world.height(q.x,q.z)
		model.transform=Transform3D(basis,q-basis*Vector3(0,box.position.y,0))
		model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var index:int=landmarks.near_lookup[id]
		_hide_slot(landmarks.near_forest,index)
		_hide_slot(landmarks.near_trunks_visual,index)
		tree_triangles+=_faces(model.mesh)
		# One small genuine source sapling as decorative undergrowth per
		# selected existing tree; it is not a new scored/rigid obstacle.
		var seedling:MeshInstance3D=saplings.get(id)
		if seedling==null:
			seedling=MeshInstance3D.new();seedling.name="ActualPineUnderstory_"+id;seedling.mesh=pine_full;add_child(seedling);saplings[id]=seedling
		var sprout:=q+Vector3(cos(site.yaw),0,sin(site.yaw))*(float(site.radius)+.65)
		sprout.y=world.height(sprout.x,sprout.z)-pine_full.get_aabb().position.y
		seedling.transform=Transform3D(Basis(Vector3.UP,site.yaw+.8),sprout)
		tree_triangles+=_faces(pine_full)
	for id in tree_nodes.keys():
		if not used.has(id):
			if is_instance_valid(tree_nodes[id]):tree_nodes[id].queue_free()
			tree_nodes.erase(id)
			if saplings.has(id):
				if is_instance_valid(saplings[id]):saplings[id].queue_free()
				saplings.erase(id)
	# Existing finite-mass rock body is authoritative. Only replace its mesh
	# with the provider object constrained inside existing nominal radius.
	rock_triangles=0
	for id in targets.live:
		var body:RigidBody3D=targets.live[id]
		if not is_instance_valid(body) or not rock_specs.has(id):continue
		if not _in_tile(Vector2(body.position.x,body.position.z)):continue
		var model:MeshInstance3D=body.get_node_or_null("LastLightRockScan")
		if model==null:
			var src:Mesh=rocks[posmod(id.hash(),rocks.size())]
			var box:=src.get_aabb()
			var r:float=rock_specs[id].radius
			# Fit entire AABB into physical radius, not just component extent.
			var scale:=r/maxf(.001,_enclosing_radius(src))
			for child in body.get_children():
				if child is MeshInstance3D:child.visible=false
			model=MeshInstance3D.new();model.name="LastLightRockScan";model.mesh=src
			model.scale=Vector3.ONE*scale;model.position=-box.get_center()*scale
			body.add_child(model);replaced_rocks[id]=true
		rock_triangles+=_faces(model.mesh)
	last=p

func snapshot()->Dictionary:
	return {"source_ready":source_ready,"active":active,"full_source_tree_count":tree_nodes.size(),"full_source_understory_count":saplings.size(),"rejected_reduced_tree_lods_used":false,"rock_replaced_unique":replaced_rocks.size(),"replacement_tree_triangles":tree_triangles,"replacement_rock_triangles":rock_triangles}
