extends RefCounted
## Test-only wiring for existing real source QA. No renderer in headless mode.
const Recorder=preload("res://tests/native_contact_review_capture.gd")
var recorder:RefCounted
var tree:SceneTree
var game:Node3D
var world:MountainWorld
var requested:=false
var initialized:=false
var captured:=false
var target_tick:=-1
var target_trigger_tick:=-1
var revision:=""
var candidate:=false
var role:=""
var hashes:Dictionary={}
var ring:Dictionary={}
var errors:Array[String]=[]
func setup(scene_tree:SceneTree,node:Node3D,role_name:String,active:bool,asset_paths:Array)->bool:
	tree=scene_tree;game=node;world=game.world;role=role_name;candidate=active
	var folder:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):folder=a.trim_prefix("--capture-dir=")
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--capture-solver-tick="):target_tick=a.trim_prefix("--capture-solver-tick=").to_int()
		if a.begins_with("--capture-trigger-solver-tick="):target_trigger_tick=a.trim_prefix("--capture-trigger-solver-tick=").to_int()
	requested=not folder.is_empty()
	if not requested:return true
	if DisplayServer.get_name()=="headless" or revision.length()!=40 or (not candidate and (target_tick<0 or target_trigger_tick<0)):errors.append("native display, exact revision and baseline matching tick required");return false
	for item in asset_paths:
		var path:=String(item)
		if not FileAccess.file_exists(path):errors.append("missing source asset "+path);return false
		hashes[path]=FileAccess.get_sha256(path)
	recorder=Recorder.new();initialized=recorder.configure(tree,folder)
	if initialized:game.camera.manual=DescentCamera.Shot.SKATE
	return initialized
func record(owner_filter:Callable,eligible:Callable)->Dictionary:
	if not requested or not initialized:return {}
	var row:Dictionary=recorder.actual_ground_witness(game.tire,owner_filter,eligible)
	if not row.is_empty():ring[int(row.solver_tick)]=row
	# Recent exact solver witness keyed by actual body tick, not frame index.
	if ring.size()>128:ring.erase(ring.keys()[0])
	return row
func witness(tick:int)->Dictionary:return ring.get(tick,{})
func ready(trigger:Dictionary,actual_ready:bool)->bool:
	if not requested or not initialized or captured or trigger.is_empty():return false
	var tick:int=game.tire.fitting_contact_tick
	if target_trigger_tick>=0 and int(trigger.solver_tick)!=target_trigger_tick:return false
	if target_tick>=0 and tick!=target_tick:return false
	return actual_ready if candidate else target_tick==tick
func _normal(point:Array)->Vector3:return world.normal_at(float(point[0]),float(point[2]))
func _height(x:float,z:float)->float:return world.surface_fx_height(x,z)
func _clear_pose(pose:Dictionary)->bool:
	if pose.is_empty():return false
	var a:=Vector3(pose.target[0],pose.target[1],pose.target[2]);var b:=Vector3(pose.eye[0],pose.eye[1],pose.eye[2])
	var ray:=PhysicsRayQueryParameters3D.create(a,b);ray.exclude=[game.tire.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func capture(trigger:Dictionary,off:Callable,on:Callable,extra:Dictionary)->bool:
	if trigger.is_empty() or not initialized:return false
	var ctx:=extra.duplicate(true);ctx["revision"]=revision;ctx["actual_native"]=true;ctx["renderer"]=RenderingServer.get_current_rendering_method();ctx["candidate_active"]=candidate;ctx["source_asset_hashes"]=hashes;ctx["backend"]=role;ctx["flags"]=Array(OS.get_cmdline_user_args())
	ctx["gpu"]=RenderingServer.get_video_adapter_name();ctx["gpu_vendor"]=RenderingServer.get_video_adapter_vendor()
	if ctx.renderer!="forward_plus":errors.append("not actual Forward+ native renderer");return false
	var score:=func():return game.stage_score
	var n:=_normal(trigger.point)
	var views:Array=[]
	for wide in [true,false]:
		var pose:Dictionary=recorder.camera_pose(trigger,n,_height,wide)
		if not _clear_pose(pose):errors.append("actual fixed camera obstructed or invalid");return false
		views.append(pose)
	var ok:bool=await recorder.capture_actual_game_context(game.camera,game.tire,score,trigger,role+"-game-camera-context",ctx)
	for pose in views:
		var label:=role+"-"+String(pose.kind)
		if candidate:ok=(await recorder.capture_pair(game.camera,game.tire,score,trigger,pose,label,off,on,ctx)) and ok
		else:ok=(await recorder.capture_baseline(game.camera,game.tire,score,trigger,pose,label,ctx)) and ok
	captured=ok
	print("NATIVE CAPTURE GATE ",JSON.stringify({"role":role,"trigger_tick":trigger.solver_tick,"capture_tick":game.tire.fitting_contact_tick,"ok":ok,"errors":recorder.errors}))
	return ok
static func mesh_summary(nodes:Array)->Dictionary:
	# Actual emitted/committed geometry counters, not a GPU visibility/FPS
	# measurement. Deduplicate shared nodes/mesh resources before counting.
	var seen:Dictionary={};var cache:Dictionary={};var shaders:Array=[];var bounds:Array=[];var instances:=0;var vertices:=0;var triangles:=0
	for node in nodes:
		if not is_instance_valid(node) or seen.has(node.get_instance_id()):continue
		seen[node.get_instance_id()]=true
		var mesh:Mesh;var count:=1
		if node is MultiMeshInstance3D and is_instance_valid(node.multimesh):
			mesh=node.multimesh.mesh;count=node.multimesh.visible_instance_count if node.multimesh.visible_instance_count>=0 else node.multimesh.instance_count
		elif node is MeshInstance3D:mesh=node.mesh
		if not is_instance_valid(mesh):continue
		var id:=mesh.get_instance_id();var totals:=Vector2i.ZERO
		if cache.has(id):totals=cache[id]
		else:
			for i in mesh.get_surface_count():
				var arrays:=mesh.surface_get_arrays(i);var v:int=arrays[Mesh.ARRAY_VERTEX].size();var idx=arrays[Mesh.ARRAY_INDEX]
				totals.x+=v;totals.y+=int((idx.size() if idx!=null and idx.size()>0 else v)/3)
			cache[id]=totals
		instances+=count;vertices+=totals.x*count;triangles+=totals.y*count
		if node is MeshInstance3D:bounds.append(str(node.global_transform*mesh.get_aabb()))
		for i in mesh.get_surface_count():
			var mat:Material=node.material_override if node.material_override!=null else mesh.surface_get_material(i)
			if mat is ShaderMaterial and mat.shader.resource_path not in shaders:shaders.append(mat.shader.resource_path)
	return {"nodes":seen.size(),"instances":instances,"vertices":vertices,"triangles":triangles,"actual_shader_paths":shaders,"actual_mesh_bounds":bounds,"gpu_visibility_claim":false}
