extends SceneTree
## Read-only natural route scout; no capture/forced pose/camera/target/score.
const Fit=preload("res://scripts/impact_framing.gd")
var g:AvalancheGame
var rows:Array[Dictionary]=[]
var out:=""
var trace_path:=""
var manual:=false
func _initialize()->void:call_deferred("run")
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func sample()->Dictionary:
	var cam:Camera3D=g.camera
	var visible:Array=[];var close:Array=[];var active_rows:Array=[]
	for body:RigidBody3D in g.active:
		if not body.visible or body.linear_velocity.length()<5.:continue
		var idx:=int(str(body.name).get_slice("_",1))
		var shape:CylinderShape3D=g.tire_shapes[g._variant(idx)]
		var fit:=Fit.projected(cam,body.global_position,body.global_basis,shape.radius,shape.height)
		var data={"id":str(body.name),"position":vec(body.global_position),"speed_mps":body.linear_velocity.length(),"height_ratio":fit.bounds.size.y,"full":fit.full}
		active_rows.append(data)
		if fit.full and fit.bounds.size.y>=.018:visible.append(data)
		if body.global_position.distance_to(g._storm_camera_target())<=30.:close.append(data)
	var subject:RigidBody3D=g.formation_subject
	return {"tick":Engine.get_physics_frames(),"elapsed":g.elapsed,"front":g.tracked_front_x,"furthest_x":g.furthest_x,"hits":g.hits,"camera":g.camera_mode,"manual":g.camera_view,"formation_active":g.formation.active,"subject":str(subject.name) if is_instance_valid(subject) else "","subject_position":vec(subject.global_position) if is_instance_valid(subject) else [],"subject_velocity":vec(subject.linear_velocity) if is_instance_valid(subject) else [],"storm_target":vec(g._storm_camera_target()),"camera_position":vec(cam.global_position),"camera_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"fov":cam.fov,"visible":visible,"actual_group_near_source_focus":close,"all_active_moving":active_rows}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scout-out="):out=a.trim_prefix("--scout-out=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if DisplayServer.get_name()!="headless" or out.is_empty() or trace_path.is_empty() or not "--avalanche-summit-run" in OS.get_cmdline_user_args() or not "--dev-all-tires" in OS.get_cmdline_user_args():quit(2);return
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/avalanche.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 3:await physics_frame
	if not g.select_map(2) or not g.summit_active() or g.targets.size()!=75 or g.layout.size()!=75 or g.budget_used!=270 or not g._storm_recordless():quit(2);return
	for i in 3:await physics_frame
	g.tire_count=100;g.pattern=1
	if not g.begin():quit(2);return
	var raw:=FileAccess.open(out+".rows.jsonl",FileAccess.WRITE)
	if raw==null:quit(3);return
	var previous_hits:=0
	for i in 10800:
		await process_frame
		if g.phase=="RESULTS":break
		if g.phase!="RELEASE":continue
		if not manual and g.furthest_x>=0.:
			var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key);manual=true
			print("Actual public C near field entry tick=",Engine.get_physics_frames()," elapsed=",g.elapsed," focus=",g._storm_camera_target())
		if g.furthest_x>=-150. and (i%6==0 or g.hits!=previous_hits):
			var actual:=sample();rows.append(actual);raw.store_line(JSON.stringify(actual));raw.flush();previous_hits=g.hits
		if i%300==0:print("SUMMIT SCOUT t=",g.elapsed," front=",g.tracked_front_x," hits=",g.hits," active=",g.active.size()," camera=",g.camera_mode)
	raw.close();g.trace.close()
	var events:Array=[]
	for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var x=JSON.parse_string(l)
		if x is Dictionary and x.event in ["target_hit","crate_fractured","barrel_burst","storm_section_first_arrival","camera_manual","storm_result"]:events.append(x)
	var q:Dictionary={"source_commit":"440c9b90f74aeed8bd1e540b7c3cb5632999c4ed","availability":"unpublished_candidate","headless_read_only_scout":true,"actual_natural_result":g.phase=="RESULTS","actual_manual_public_c":manual,"actual_source_results":g.result,"events":events,"trace_sha256":FileAccess.get_sha256(trace_path),"rows":rows}
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(q,"\t")+"\n")
	print("SUMMIT SCOUT actual natural finish=",g.phase=="RESULTS"," samples=",rows.size()," events=",events.size()," hits=",g.hits)
	quit(0 if g.phase=="RESULTS" else 1)
