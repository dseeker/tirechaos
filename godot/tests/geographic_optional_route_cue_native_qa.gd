extends SceneTree
## Actual desktop interface and native framebuffer qualification. Does not
## move a tire, set score/progress or write any runtime gameplay state.
var g:Node3D
var out:=""
var index:=4
var expected:=false
var checks:=0
var bad:Array[String]=[]
var rows:Array[Dictionary]=[]
var saved_before:=""
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	checks+=1
	if not ok:bad.append(label);printerr("FAIL "+label)
	else:print("PASS "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func rect(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func snapshot()->Dictionary:
	var tire:RigidBody3D=g.tire
	return {"id":tire.get_instance_id(),"position":vec(tire.global_position),"basis":[vec(tire.global_basis.x),vec(tire.global_basis.y),vec(tire.global_basis.z)],"frozen":tire.freeze,"velocity":vec(tire.linear_velocity),"score":g.stage_score,"hits":g.hit_ids.keys(),"state":g.state,"selected_tire":g.career.selected_id,"recordless":g.career.read_only}
func press()->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.keycode=KEY_F7;e.pressed=down;root.push_input(e,true)
		await process_frame
	for i in 3:await process_frame
func native_frame(name:String)->Dictionary:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var file:=out.path_join(name+".png")
	var ok:=not im.is_empty() and im.get_width()==root.size.x and im.get_height()==root.size.y and draws>0 and im.save_png(file)==OK
	need(ok,"actual native "+name+" framebuffer and live draw calls")
	return {"name":name,"size":[im.get_width(),im.get_height()],"draws":draws,"sha256":FileAccess.get_sha256(file) if ok else ""}
func sample(name:String,visible:bool)->void:
	var cue:Label=g.get("free_route_cue")
	var base:Label=g.controls
	var old:Rect2=base.get_global_rect()
	var window:Rect2=root.get_visible_rect()
	var row:Dictionary={"phase":name,"original_text":base.text,"original_rect":rect(old),"root":rect(window),"cue_exists":is_instance_valid(cue),"modal_visible":g.exploration_panel.visible,"body":snapshot()}
	if expected:
		if need(is_instance_valid(cue),"actual positive cue node exists "+name):
			var source_status:String=g.route_rings.status()
			var expected_text:="OPTIONAL  "+source_status.replace(" / ","  ·  ")
			need(cue.is_visible_in_tree()==visible and (cue.text==expected_text if visible else cue.text.is_empty()),"actual optional cue matches live route status and modal "+name)
			need(cue.mouse_filter==Control.MOUSE_FILTER_IGNORE and cue.focus_mode==Control.FOCUS_NONE,"actual cue does not consume interaction "+name)
			row.merge({"cue_text":cue.text,"cue_visible":cue.is_visible_in_tree(),"cue_rect":rect(cue.get_global_rect()),"source_status":source_status})
			if visible:
				var bounds:=cue.get_global_rect()
				need(window.encloses(bounds) and not bounds.intersects(old) and cue.get_visible_line_count()==cue.get_line_count(),"actual readable full cue inside viewport and separate from original label "+name)
				var nav:=root.get_node("ModeNavigation")
				var back:Control=nav.get("main_menu_button")
				if not is_instance_valid(back):back=nav.find_child("MainMenuButton",true,false) as Control
				if need(is_instance_valid(back) and back.is_visible_in_tree(),"actual original Main Menu visible "+name):
					need(not bounds.intersects(back.get_global_rect()),"actual cue and Main Menu do not overlap "+name)
					row["main_menu_rect"]=rect(back.get_global_rect())
	else:need(not is_instance_valid(cue),"actual stock/negative no cue "+name)
	need(base.text.begins_with("FREE EXPLORATION  •") and base.text.contains("NO CAREER RECORD"),"actual original Free Exploration text unchanged "+name)
	row["native"]=await native_frame(name)
	rows.append(row)
func finish(code:int)->void:
	var f:=FileAccess.open(out.path_join("actual-geographic-route-cue.json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify({"actual_native_ui":true,"stage":index,"expected":expected,"rows":rows,"checks":checks,"errors":bad,"saved_before":saved_before,"saved_after":save_hash(),"public_media_eligible":false},"\t")+"\n")
	if is_instance_valid(g):g.trace.close();g.career.cancel()
	quit(code if bad.is_empty() else maxi(code,1))
func run()->void:
	var args:=OS.get_cmdline_user_args()
	expected="--geographic-cue-expect=on" in args
	for a in args:
		if a.begins_with("--geographic-cue-stage="):index=int(a.trim_prefix("--geographic-cue-stage="))
		if a.begins_with("--geographic-cue-raw="):out=a.trim_prefix("--geographic-cue-raw=")
	if index not in [4,5] or (not expected and "--geographic-cue-expect=off" not in args) or out.is_empty() or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or not OS.get_environment("XDG_DATA_HOME").contains("geographic-cue-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	saved_before=save_hash()
	if not need(ExperimentalFeatures.runtime_requested(&"geographic_branch_ring_routes")==expected,"actual independent flag"):finish(3);return
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed
	for i in 2:await physics_frame
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	if not need(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual original Free Exploration destination"):finish(3);return
	set_meta(FreeExplorePlacement.STAGE_META,index);nav.hub.cards[11].pressed.emit()
	for i in 550:
		await process_frame
		var m:=current_scene
		if is_instance_valid(m) and m.has_method("explore_stage_index") and int(m.call("explore_stage_index"))==index and m.get("state")=="READY" and is_instance_valid(m.get("exploration_panel")):g=m;break
	if not need(is_instance_valid(g),"actual geographic Free Exploration READY"):finish(3);return
	for i in 3:await process_frame
	if not need(g.career.exploring() and g.career.read_only and g.route_rings.branch_routes==expected and g.tire.freeze and g.stage_score==0 and g.hit_ids.is_empty(),"actual original recordless READY gameplay and flag"):finish(3);return
	if not need(not g.route_rings.plan.get("branch_ground",[]).is_empty() if expected else not g.route_rings.plan.has("branch_ground"),"actual independent measured branch policy"):finish(3);return
	if g.exploration_panel.visible:await press()
	if not need(not g.exploration_panel.visible,"actual original F7 close"):finish(3);return
	var before:=snapshot()
	await sample("ready",true)
	await press()
	if not need(g.exploration_panel.visible,"actual original F7 opens Atlas"):finish(3);return
	await sample("atlas",false)
	await press()
	if not need(not g.exploration_panel.visible,"actual original F7 closes Atlas again"):finish(3);return
	await sample("ready-restored",true)
	need(snapshot()==before and save_hash()==saved_before,"actual modal navigation unchanged frozen body, score, hit quota and save")
	finish(0)
