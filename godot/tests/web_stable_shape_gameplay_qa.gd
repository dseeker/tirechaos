extends SceneTree
## Actual nextgen Irish gameplay with the existing projected-shadow system
## explicitly installed in headless QA. No injected physical state/score.
## Renderer pixel acceptance is separately actual WebGL, not headless.
const Shadow=preload("res://scripts/web_stable_ground_shadows.gd")
var checks:=0;var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _initialize()->void:call_deferred("run")
func press(g:Node,key:Key)->void:
	var input:=InputEventKey.new();input.pressed=true;input.keycode=key;g._unhandled_input(input)
func run()->void:
	var g:Node=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(10);g.career.read_only=true
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	if sun==null:check(false,"actual game sun found");quit(2);return
	Shadow.install(sun)
	var system:=sun.get_node_or_null("WebStableGroundShadows") as WebStableGroundShadows
	if system==null:check(false,"actual existing Web projector installed");quit(3);return
	var picked:bool=Shadow.oriented_bounds_requested(OS.get_cmdline_user_args(),true)
	check(system.oriented_shape_bounds==picked,"new projector-only flag agrees with explicit negative precedence")
	await ticks(30);press(g,KEY_SPACE)
	var physical:Array=[];var shadow:Array=[];var initial:Vector3=g.tire.global_position;var max_queries:=0;var visible:=0
	for i in 1020:
		await physics_frame
		if g.state!="RUNNING":break
		physical.append([LabTrace.vec(g.tire.global_position),LabTrace.vec(g.tire.linear_velocity),LabTrace.vec(g.tire.angular_velocity),g.stage_score,g.impact_count,g.state,Engine.time_scale,LabTrace.vec(g.camera.global_position),LabTrace.vec(g.camera.global_basis.x),LabTrace.vec(g.camera.global_basis.y),LabTrace.vec(g.camera.global_basis.z),g.camera.fov])
		var state:=system.snapshot();visible+=int(state.hero_visible);max_queries=maxi(max_queries,int(state.peak_queries_per_tick))
		var id: int=g.tire.get_instance_id();var index:int=system.active.get(id,-1)
		if index>=0 and system.slots[index].visual.visible:
			var extent:AABB=system.slots[index].mesh.get_aabb()
			shadow.append([LabTrace.vec(extent.size),state.hero_shadow_center,state.hero_body_position])
	check(physical.size()==1020 and g.tire.global_position.distance_to(initial)>20.0,"actual full legal rolling route with default camera")
	check(g.impact_count>0 and g.stage_score>0,"actual score and target events occurred")
	check(visible>=800 and max_queries<=Shadow.MAX_QUERIES_PER_TICK and not sun.shadow_enabled,"same existing bounded projected backend with visible real rolling caster")
	print("WEB_SHAPE_PHYSICS_WITNESS ",JSON.stringify(physical).sha256_text()," shadow_witness=",JSON.stringify(shadow).sha256_text()," visible=",visible," frames=",physical.size()," distance=",g.distance," score=",g.stage_score," hits=",g.impact_count," backend=",system.oriented_shape_bounds)
	print("WEB SHAPE GAMEPLAY QA ",checks-bad,"/",checks);g.trace.close();g.queue_free();await ticks(3);quit(bad)
