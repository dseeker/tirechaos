extends SceneTree
# Original MIT plugin source, no demo scene/asset. Actual existing CC0
# scanned grass source variant, procedural inclined box collider.
const CreateRandom=preload("res://addons/proton_scatter/src/modifiers/create_inside_random.gd")
const Project=preload("res://addons/proton_scatter/src/modifiers/project_on_geometry.gd")
var build_count:=0
func _initialize()->void:call_deferred("run")
func on_build()->void:build_count+=1
func wait_build(target:int)->bool:
	for i in 300:
		await physics_frame
		if build_count>=target:return true
	return false
func snapshot(scatter:ProtonScatter)->Dictionary:
	var count:=0;var batches:=0
	for m in scatter.find_children("*","MultiMeshInstance3D",true,false):
		count+=m.multimesh.instance_count;batches+=1
	var placements:Array=Array(scatter.transforms.list) if scatter.transforms!=null else []
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
	var max_y_error:=0.0
	for tr:Transform3D in placements:
		digest.update(PackedFloat32Array([tr.origin.x,tr.origin.y,tr.origin.z]).to_byte_array())
		# inclined box upper surface: y = tan(.12)*x + (half thickness / cos(.12)) - .5
		max_y_error=maxf(max_y_error,absf(tr.origin.y-(tan(.12)*tr.origin.x+.5/cos(.12)-.5)))
	return {"count":count,"batches":batches,"cache":placements.size(),"digest":digest.finish().hex_encode(),"max_y_error":max_y_error}
func run()->void:
	var source:Node3D=load("res://assets/irish_surface/grass_medium_01.glb").instantiate()
	var first:MeshInstance3D=source.find_children("*","MeshInstance3D",true,false)[0]
	var mesh:Mesh=first.mesh
	ResourceSaver.save(mesh,"user://source_grass.res")
	source.free()
	var ground:=StaticBody3D.new();ground.collision_layer=1
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(32,1,32);shape.shape=box
	ground.add_child(shape);root.add_child(ground);ground.position=Vector3(0,-.5,0);ground.rotation.z=.12
	await physics_frame
	var scatter:=ProtonScatter.new()
	scatter.force_rebuild_on_load=false
	scatter.dbg_disable_thread=true
	scatter.global_seed=197315
	scatter.chunk_dimensions=Vector3(12,12,12)
	var s:=ProtonScatterShape.new();var cube:=ProtonScatterBoxShape.new();cube.size=Vector3(24,1,24);s.shape=cube;s.position.y=5
	scatter.add_child(s)
	var item:=ProtonScatterItem.new();item.source=1;item.path="user://source_grass.res";scatter.add_child(item)
	var stack:=ProtonScatterModifierStack.new()
	var mod:=CreateRandom.new();mod.amount=240;mod.restrict_height=true
	stack.add(mod)
	var project:=Project.new();project.ray_direction=Vector3.DOWN;project.ray_length=15;project.max_slope=30
	stack.add(project)
	scatter.modifier_stack=stack
	scatter.build_completed.connect(on_build)
	root.add_child(scatter)
	await physics_frame
	var time:=Time.get_ticks_msec()
	scatter.rebuild()
	var done:=await wait_build(1)
	print("PROTON FIRST done=",done," ms=",Time.get_ticks_msec()-time," output=",snapshot(scatter))
	var first_output:Dictionary=snapshot(scatter)
	scatter.rebuild()
	done=await wait_build(2)
	print("PROTON SECOND done=",done," output=",snapshot(scatter))
	quit(0 if done and first_output.count==240 and snapshot(scatter).count==first_output.count and snapshot(scatter).digest==first_output.digest and first_output.max_y_error<.02 else 1)
