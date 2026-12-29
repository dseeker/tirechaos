extends SceneTree
## Held next-version camera-only candidate. Actual current game/physics,
## disclosed initial staged tire from source-screened prior QA freefall.
const Fit=preload("res://scripts/impact_framing.gd")
var failed:=0
var checks:=0
var out:=""
var g:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func body()->Dictionary:
	return {"position":LabTrace.vec(g.tire.global_position),"basis":[LabTrace.vec(g.tire.global_basis.x),LabTrace.vec(g.tire.global_basis.y),LabTrace.vec(g.tire.global_basis.z)],"velocity":LabTrace.vec(g.tire.linear_velocity),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"hits":g.hit_ids.keys(),"elapsed":g.elapsed,"path_m":g.path_length,"state":g.state,"scale":Engine.time_scale}
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cliff-track-report="):out=arg.trim_prefix("--cliff-track-report=")
	var positive:bool="--persistent-geographic-wide" in OS.get_cmdline_user_args() and "--no-persistent-geographic-wide" not in OS.get_cmdline_user_args()
	check(EverestScaleDirector.cliff_track_enabled()==positive,"actual source opt-in; negative/default old camera cycle")
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(3)
	var p:=CareerProgress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,5000,6000];p.mastery_stars=[3,3,3,3,3,3];p.selected_tire="monster_truck"
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(p,CareerProgress.Mode.MASTERY,true);await ticks(5)
	check(g.state=="READY" and g.career.read_only and g.selected_tire_id==p.selected_tire,"actual eligible read-only stage launch")
	check(g.launch(8.,270.) and g.stage_score==0 and g.hit_ids.is_empty(),"actual legal stage launch before disclosed initial tire staging")
	var position:=Vector3(-100.,3716.4,-45.);var velocity:=Vector3(-35.,-15.,0.);var direction:=Vector3.LEFT;var basis:=Basis(direction,deg_to_rad(13.))*Basis(Vector3.UP,PI)
	var spin:=basis.z*(-CareerLaunchProfile.launch_spin(35.,g.radius))+direction*3.0+Vector3.UP*1.2
	g.tire.freeze=true;g.tire.global_transform=Transform3D(basis,position);g.last_position=position;g.world.request_chunks(position,velocity);g.targets.sync(position);g.director.start_measurement(g.tire)
	g.tire.freeze=false;g.tire.linear_velocity=velocity;g.tire.angular_velocity=spin;g.tire.sleeping=false
	var before:=body()
	for i in 4:
		var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._input(e)
	check(body()==before,"public C controls do not write actual tire, score, run time or time scale")
	check(g.director.manual_view==(4 if positive else 0),"four C inputs select optional persistent tracker or return to exact old AUTO")
	var rows:Array=[];var wide:=0;var framed:=0;var readable:=0;var clear:=0;var airborne:=0;var signs:Dictionary={}
	for i in 150:
		await process_frame
		var t:Dictionary=g.director.telemetry();var q:=Fit.projected(g.director,g.tire.global_position,g.tire.global_basis,g.radius,float(g.spec.width))
		if t.camera=="CLIFF TRACKER":wide+=1
		if q.full:framed+=1
		if q.bounds.size.y>=.055 and q.bounds.size.y<=.8:readable+=1
		if g.director.global_position.y-g.world.height(g.director.global_position.x,g.director.global_position.z)>.3:clear+=1
		if g.tire.global_position.y-g.world.height(g.tire.global_position.x,g.tire.global_position.z)-g.radius>22.:airborne+=1
		var detail:Dictionary=t.get("persistent_cliff_track",{})
		if detail.get("active",false):signs[detail.selected_side]=true
		rows.append({"physics_tick":Engine.get_physics_frames(),"body":body(),"view":t.camera,"camera_position":LabTrace.vec(g.director.global_position),"camera_forward":LabTrace.vec(-g.director.global_basis.z),"fov":g.director.fov,"height_ratio":q.bounds.size.y,"full":q.full,"track":detail})
	check(position.y-g.tire.global_position.y>100. and airborne>=120,"actual sustained source freefall before possible later landing; no camera force")
	if positive:
		check(wide==150 and signs.size()==1,"persistent actual selected side tracker avoids automatic vista/tumble cuts")
		check(framed>=140 and readable>=120 and clear==150,"actual whole-tire logical projection/terrain clearance; not raster acceptance")
	else:check(wide==0 and signs.is_empty(),"original auto director unchanged when feature off")
	var end:=body()
	var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._input(e)
	check(body()==end and g.director.manual_view==(0 if positive else 1),"public C leaves tracker and returns original camera cycle without physics change")
	if not out.is_empty():
		var file:=FileAccess.open(out,FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify({"positive":positive,"headless":DisplayServer.get_name()=="headless","candidate_source":true,"checks":checks,"failed":failed,"staged_initial":before,"rows":rows,"wide_frames":wide,"full_frames":framed,"readable_frames":readable,"clear_frames":clear,"airborne_frames":airborne,"actual_drop":position.y-g.tire.global_position.y,"editorial_accepted":false},"\t"))
		else:check(false,"actual witness write")
	print("PERSISTENT GEOGRAPHIC WIDE QA ",checks," checks, ",failed," failures")
	g.career.cancel();quit(failed)
