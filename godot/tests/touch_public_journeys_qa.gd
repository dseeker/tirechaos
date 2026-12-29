extends SceneTree
## Actual public-mode UI journeys. Every UI action is a raw screen touch on a
## measured real visible control. No synthetic mouse/key, signal emission,
## unlocked fixture save, body state or score injection. Independent arms.
var checks:=0
var failures:=0
var requested_size:=Vector2i(1280,720)
var journey:="career"
var nav:Variant
var review:Variant
var raw_actions:=0
var raw_swipes:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=4)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool,canceled:=false)->void:
	var event:=InputEventScreenTouch.new()
	event.position=p;event.index=index;event.pressed=pressed;event.canceled=canceled
	root.push_input(event,true)
	await frames(2)
func drag(p:Vector2,index:int,relative:Vector2)->void:
	var event:=InputEventScreenDrag.new()
	event.position=p;event.index=index;event.relative=relative
	root.push_input(event,true)
	await frames(2)
func visible_rect(c:Control)->Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return Rect2()
	var area:=c.get_global_rect().intersection(root.get_visible_rect())
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area
func safe(c:Control)->bool:
	var area:=visible_rect(c)
	return area.size.x>=44.0 and area.size.y>=44.0
func reveal(c:Control)->bool:
	# User-like real swipes only. No ensure_control_visible(), focus forcing,
	# hidden hit target, direct ScrollContainer value write, or scene mutation.
	if not is_instance_valid(c) or not c.is_visible_in_tree():return false
	var scrollers:Array[ScrollContainer]=[]
	var parent:=c.get_parent()
	while is_instance_valid(parent):
		if parent is ScrollContainer:scrollers.append(parent)
		parent=parent.get_parent()
	for attempt in 30:
		if safe(c):return true
		var moved:=false
		for scroll in scrollers:
			var r:=visible_rect(scroll)
			if r.size.y<90.0:continue
			var target:=c.get_global_rect()
			if r.intersection(target).size.y>=44.0:continue
			var direction:=1.0 if target.get_center().y<r.get_center().y else -1.0
			var start:=r.get_center()
			var end:=start+Vector2(0,direction*r.size.y*.32)
			var before:=scroll.scroll_vertical
			await touch(start,8,true)
			await drag(end,8,end-start)
			await touch(end,8,false)
			raw_swipes+=1
			print("JOURNEY SCROLL ",scroll.name," ",before," -> ",scroll.scroll_vertical," target ",c.name," visible ",visible_rect(c))
			if scroll.scroll_vertical!=before:moved=true;break
		if not moved:return false
	return safe(c)
func tap(c:Control)->bool:
	if not await reveal(c):
		check(false,"actual reachable visible 44-logical touch target "+str(c.name if is_instance_valid(c) else "missing"))
		return false
	var r:=visible_rect(c)
	print("JOURNEY TARGET ",c.name," ",c.get_global_rect()," clipped ",r)
	await touch(r.get_center(),0,true)
	await touch(r.get_center(),0,false)
	raw_actions+=1
	return true
func button(parent:Node,text:String,exact:=false)->Button:
	if not is_instance_valid(parent):return null
	for node in parent.get_children():
		if node is Button and (node.text==text if exact else node.text.contains(text)):return node
		var nested:=button(node,text,exact)
		if is_instance_valid(nested):return nested
	return null
func wait_scene(path:String)->bool:
	for i in 240:
		if is_instance_valid(current_scene) and current_scene.scene_file_path==path:
			await frames(8)
			return true
		await process_frame
	check(false,"actual scene entered through public Hub: "+path)
	return false
func choose_mode(index:int)->bool:
	var path:String=TireModeHub.MODES[index][4]
	if index==0:path="res://scenes/descent_next_gen.tscn"
	if not await tap(nav.main_menu_button):return false
	check(nav.hub.visible and paused,"actual visible Hub opens and pauses")
	if not await tap(nav.hub.cards[index]):return false
	if not await wait_scene(path):return false
	check(not nav.hub.visible and not paused and current_scene.scene_file_path==path,"actual public Hub card shows requested existing scene")
	return not nav.hub.visible and not paused
func action(label:String)->bool:
	var toggle:Control=review.get_node_or_null("TouchActionToggle")
	if not await tap(toggle):return false
	var sheet:Control=review.get_node_or_null("TouchActionsSheet")
	check(is_instance_valid(sheet),"actual mode action sheet opens")
	if not is_instance_valid(sheet):return false
	var target:=button(sheet,label,true)
	if not await tap(target):return false
	return true
func option(c:OptionButton,index:int,expect_allowed:bool)->bool:
	var before:=c.selected
	if not await tap(c):return false
	var sheet:Control=review.get_node_or_null("TouchChoiceSheet")
	check(is_instance_valid(sheet),"actual direct touch choice sheet for "+str(c.name))
	if not is_instance_valid(sheet):return false
	var text:=("✓  " if index==c.selected else "")+c.get_item_text(index)
	var row:=button(sheet,text,true)
	if not is_instance_valid(row):
		check(false,"actual option row "+text);return false
	check(row.disabled!=expect_allowed,"actual row respects original disabled state")
	if not await tap(row):return false
	if expect_allowed:
		check(c.selected==index,"actual original selection changes through raw touch")
		return c.selected==index
	check(c.selected==before and is_instance_valid(review.get_node_or_null("TouchChoiceSheet")),"disabled option touch neither selects nor closes")
	if not await tap(button(sheet,"CANCEL",true)):return false
	return c.selected==before
func save_hash(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func career_journey()->void:
	var game:Variant=current_scene
	check(game.next_gen_career and game.state=="READY" and not game.career.read_only and game.career.selected_id=="child_bike","actual fresh ordinary career, no developer/fixture entitlement")
	var original_id:int=game.get_instance_id()
	var records:Dictionary=game.career.progress.records.duplicate(true)
	var stars:Array=game.career.progress.clean_stars.duplicate()
	var save_before:=save_hash(CareerProgress.SAVE_PATH)
	var original_body:int=game.tire.get_instance_id()
	if not await choose_mode(0):return
	check(current_scene.get_instance_id()==original_id and game.tire.get_instance_id()==original_body,"actual same career Hub card resumes existing READY body")
	if not await tap(game.garage_button):return
	var garage:Variant=game.career_panel
	check(garage.visible and garage.rows.size()==15 and not garage.detail_view_active,"actual Garage opens with real 15 tire collection and True Scale default")
	if not await tap(garage.rows[14]):return
	check(garage.inspected==14 and game.career.selected_id=="child_bike" and not game.career.progress.can_select_tire_for_mode(CareerProgress.TIRE_IDS[14],game.career.mode),"actual locked giant inspect, no unlock or equip")
	if not await tap(garage.detail_view_button):return
	check(garage.detail_view_active,"actual Detail selection UI; not a native raster claim")
	if not await tap(garage.true_scale_button):return
	check(not garage.detail_view_active,"actual True Scale returns")
	if not await tap(garage.rows[0]):return
	check(garage.inspected==0 and game.career.selected_id=="child_bike","actual starter card selection remains authorized")
	if not await tap(garage.livery_buttons[2]):return
	check(garage.preview_design==2 and garage.livery_apply.disabled,"actual locked livery previews, Apply remains disabled")
	if not await tap(garage.preview_tabs[1]):return
	if not await tap(garage.fitting_buttons[2]):return
	check(garage.fitting_preview==2 and garage.fitting_apply.disabled,"actual locked fitting previews, Apply remains disabled")
	var locked_stage:=-1
	for i in garage.stage_picker.item_count:
		if garage.stage_picker.is_item_disabled(i):locked_stage=i;break
	check(locked_stage>=0,"actual ordinary locked route remains present")
	if locked_stage<0 or not await option(garage.stage_picker,locked_stage,false):return
	check(game.career.progress.records==records and game.career.progress.clean_stars==stars and save_hash(CareerProgress.SAVE_PATH)==save_before,"inspection and locked choices never award or save progression")
	var stage_before:int=game.biome
	var stage_picker:OptionButton=garage.stage_picker
	if not await option(stage_picker,stage_picker.selected,true):return
	if not await tap(button(garage,"LOAD MOUNTAIN")):return
	await frames(12)
	check(not garage.visible and game.state=="READY" and game.biome==stage_before and game.career.selected_id=="child_bike","actual authorized Load Mountain stays ordinary current route")
	var run_before:int=game.run_id
	var shots_before:int=game.shots
	var launch_tire:int=game.tire.get_instance_id()
	var launch_position:Vector3=game.tire.global_position
	if not await tap(game.launch_button):return
	check(game.state=="RUNNING" and game.run_id==run_before+1 and game.shots==shots_before-1 and game.tire.get_instance_id()==launch_tire,"actual original touch Launch starts exactly one authoritative career attempt")
	for i in 40:await physics_frame
	check(is_instance_valid(game.tire) and game.tire.global_position.distance_to(launch_position)>.05,"actual career physical body moves")
	print("CAREER TOUCH WITNESS ",JSON.stringify({"body_id":launch_tire,"path":game.total_path,"score":game.stage_score,"hits":game.career_hits.hits.size(),"stage":game.biome,"run_id":game.run_id,"profile":game.world.regional_profile.get_class() if is_instance_valid(game.world.regional_profile) else "none"}))
	if not await action("RETRY CURRENT RUN"):return
	await frames(12)
	check(game.state=="READY" and game.biome==stage_before and game.tire.get_instance_id()!=launch_tire,"actual retry rebuilds same authorized stage with fresh physical body")
	check(game.career.progress.records==records and game.career.progress.clean_stars==stars,"retry cannot fabricate completed records")
func settings_journey()->void:
	var settings:Variant=root.get_node("PlayerSettings")
	var game_id:int=current_scene.get_instance_id()
	if not await action("SETTINGS"):return
	check(settings.panel.visible and paused and current_scene.get_instance_id()==game_id,"actual Settings pauses same game")
	var master:Control=settings.controls["master"]
	if not await reveal(master):
		check(false,"actual master volume is reachable");return
	var r:=visible_rect(master)
	var old:float=settings.values.master
	var p:=r.position+Vector2(r.size.x*(.25 if old>.5 else .75),r.size.y*.5)
	await touch(p,0,true);await touch(p,0,false)
	check(absf(float(settings.values.master)-old)>.01 and is_equal_approx(settings.values.master,master.value),"actual touch changes authoritative master preference")
	var quality:OptionButton=settings.controls["quality"]
	var original_quality:int=settings.values.quality
	if not await option(quality,quality.selected,true):return
	check(settings.values.quality==original_quality,"reselect current quality does not lower graphic quality")
	if not await tap(settings.return_button):return
	check(not settings.panel.visible and not paused and current_scene.get_instance_id()==game_id,"actual Settings Back returns same game, no restart")
	print("TOUCH SETTINGS WITNESS ",JSON.stringify({"master":settings.values.master,"quality":settings.values.quality,"touch_saved":settings.experimental_values.get("touch_first_controls",null)}))
func explore_journey()->void:
	# Legal recordless public Atlas only. No fabricated career unlock or
	# launch-point state. Current map press behavior remains held for the
	# separate indexed pan/pinch review; this fixture uses a real tap.
	if not await choose_mode(11):return
	var game:Variant=current_scene
	var panel:Variant=game.exploration_panel
	check(game.exploration_mode and game.career.read_only and panel.visible,"actual public Free Exploration and recordless Atlas")
	var initial_stage:int=game.biome
	var before:=save_hash(CareerProgress.SAVE_PATH)
	if not await tap(panel.stage_picker.open_button):return
	check(is_instance_valid(panel.choice_overlay),"actual Atlas stage list opens")
	var desired:=2
	if not await tap(panel.choice_rows[desired]):return
	check(panel.stage_picker.selected==desired and game.biome==initial_stage,"actual stage choice is pending, source world unchanged")
	if not await tap(panel.stage_button):return
	if not await wait_scene("res://scenes/descent_explore.tscn"):return
	for i in 240:
		if is_instance_valid(current_scene) and current_scene.biome==desired and is_instance_valid(current_scene.exploration_panel) and current_scene.exploration_panel.visible:break
		await process_frame
	if not is_instance_valid(current_scene):check(false,"actual stage scene still loading");return
	game=current_scene;panel=game.exploration_panel
	check(game.biome==desired and panel.visible and game.career.read_only,"actual Atlas loads real permitted Dolomite terrain")
	if game.biome!=desired:return
	if not await tap(panel.tire_picker.open_button):return
	var row_index:=0
	if not await tap(panel.choice_rows[row_index]):return
	check(panel.tire_picker.selected==row_index,"actual recordless tire choice")
	if not await reveal(panel.map):
		check(false,"actual visible map");return
	# Current candidate selects via actual raw tap at a real map coordinate.
	# Pick a visible candidate on actual map where game legality says safe,
	# and let actual confirmation do authoritative ground/clearance test.
	var image:Rect2=panel.map.image_rect
	var map_transform:Transform2D=panel.map.get_global_transform_with_canvas()
	var map_clip:=visible_rect(panel.map)
	var found:=false
	var chosen:=Vector2.ZERO
	for y in range(2,9):
		for x in range(2,9):
			var local:=image.position+image.size*Vector2(float(x)/10.0,float(y)/10.0)
			var screen:=map_transform*local
			var world_point:Vector2=panel.map.view_bounds.position+(local-image.position)/image.size*panel.map.view_bounds.size
			var spec:Dictionary=CareerTireArt.lookup(CareerProgress.TIRE_IDS[row_index])
			if map_clip.has_point(screen) and FreeExplorePlacement.unsafe(game.world,world_point,spec).is_empty():
				chosen=screen;found=true;break
		if found:break
	check(found,"actual visible map has legal candidate ground")
	if not found:return
	await touch(chosen,0,true);await touch(chosen,0,false)
	check(panel.map.selected.is_finite() and not panel.confirm_button.disabled,"actual map raw touch shows legal proposed point")
	if not await tap(panel.confirm_button):return
	for i in 120:
		if not panel.visible and not panel.busy:break
		await process_frame
	check(not panel.visible and game.exploration_origin.is_finite(),"actual terrain confirmation legally repositions tire")
	if panel.visible:return
	if not await tap(game.launch_button):return
	check(game.state=="RUNNING" and game.career.read_only,"actual recordless physical launch")
	for i in 30:await physics_frame
	check(save_hash(CareerProgress.SAVE_PATH)==before,"actual recordless exploration cannot modify ordinary save")
func trial_journey(index:int)->void:
	if not await choose_mode(index):return
	var game:Variant=current_scene
	var body_before:int=game.get_instance_id()
	check(int(game.state)==0,"actual standalone trial AIM")
	var camera_before:int=game.camera_choice
	if not await action("CHANGE CAMERA"):return
	check(game.camera_choice==(camera_before+1)%3 and int(game.state)==0,"actual camera cycles without firing")
	var hud:Variant=game.timing_hud
	var shot_before:int=game.shot
	if not await tap(hud.set_button):return
	var body:RigidBody3D=game.active_tire if game is TireTrials else game.tire
	check(game.shot==shot_before+1 and int(game.state)==1 and is_instance_valid(body),"actual standalone trial launches one physical tire")
	if is_instance_valid(body):
		var p:=body.global_position
		for i in 25:await physics_frame
		check(is_instance_valid(body) and body.global_position.distance_to(p)>.01,"actual standalone physical body advances")
	if not await action("RETRY CURRENT TRIAL"):return
	check(current_scene.get_instance_id()==body_before and int(game.state)==0,"actual retry returns AIM without changing scene")
	if not await choose_mode(2):return
	check(current_scene.scene_file_path=="res://scenes/tire_bowling.tscn","actual return to another mode through visible Hub")
func lab_journey()->void:
	if not await choose_mode(5):return
	var game:Variant=current_scene
	var before:int=game.camera.view
	if not await action("CHANGE CAMERA"):return
	check(game.camera.view!=before and not game.active,"actual Tire Lab manual camera, no launch")
	if not await tap(game.launch_button):return
	check(game.active,"actual Tire Lab launch control starts run")
	for i in 40:await physics_frame
	check(game.elapsed>0.0 and game.path_m>0.0,"actual Tire Lab physical path advances")
	if not await action("RESET TRIAL"):return
	check(not game.active and game.outcome=="READY","actual Tire Lab reset")
	await choose_mode(2)
func creator_journey()->void:
	if not await choose_mode(4):return
	var game:Variant=current_scene
	var before:int=game.layout.size()
	var found:=false
	var at:=Vector2.ZERO
	var view:=root.get_visible_rect().size
	for x in range(6,10):
		for y in range(3,8):
			var p:=view*Vector2(float(x)/10.0,float(y)/10.0)
			if game.editor_panel.get_global_rect().has_point(p):continue
			var origin:Vector3=game.camera.project_ray_origin(p)
			var direction:Vector3=game.camera.project_ray_normal(p)
			var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*150.0,1)
			var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				var q:Vector3=hit.position
				if q.x>=ChaosCreator.START_X+2 and q.x<=ChaosCreator.X_MAX-2 and q.z>=ChaosCreator.Z_MIN+1 and q.z<=ChaosCreator.Z_MAX-1:
					at=p;found=true;break
		if found:break
	check(found,"actual visible Creator terrain ray candidate")
	if not found:return
	await touch(at,0,true);await touch(at,0,false,true)
	check(game.layout.size()==before,"canceled real Creator placement does not add object")
	await touch(at,0,true);await touch(at,0,false)
	check(game.layout.size()==before+1,"actual touch terrain ray adds one real object")
	if game.layout.size()!=before+1:return
	if not await tap(game.launch_button):return
	check(game.running and is_instance_valid(game.tire),"actual Creator launch starts physical tire")
	if not await action("CHANGE CAMERA"):return
	if not await action("STOP RUN"):return
	check(not game.running,"actual Creator stop returns editor")
	await choose_mode(2)
func avalanche_journey()->void:
	if not await choose_mode(1):return
	var game:Variant=current_scene
	check(game.phase=="PLANNING","actual Avalanche planning")
	var before:int=game.layout.size()
	var view:=root.get_visible_rect().size
	var found:=false
	var point:=Vector2.ZERO
	for x in range(2,9):
		for y in range(3,7):
			var p:=view*Vector2(float(x)/10.0,float(y)/10.0)
			if game._hud_covers(p):continue
			var at:Vector2=game._pointer_site(p)
			if at.is_finite() and game._valid_site(at,game.brush):point=p;found=true;break
		if found:break
	check(found,"actual visible Avalanche terrain ray candidate")
	if not found:return
	await touch(point,0,true);await touch(point,0,false,true)
	check(game.layout.size()==before,"canceled actual placement does not change planning layout")
	await touch(point,0,true);await touch(point,0,false)
	check(game.layout.size()==before+1,"actual raw world touch places one planning object")
	if game.layout.size()!=before+1:return
	if not await action("PLACEMENT TOOL: PLACE"):return
	check(game.touch_erase,"actual erase mode selected")
	await touch(point,0,true);await touch(point,0,false)
	check(game.layout.size()==before,"actual raw same terrain touch erases one object")
	if game.layout.size()!=before:return
	if not await action("PLACEMENT TOOL: ERASE"):return
	await touch(point,0,true);await touch(point,0,false)
	check(game.layout.size()==before+1,"actual raw placement restored a real target for release")
	if game.layout.size()!=before+1:return
	if not await tap(game.release_button):return
	check(game.phase!="PLANNING","actual existing Release starts Avalanche")
	# The real source countdown is 3 seconds at actual 120 Hz, and the
	# COUNTDOWN callback returns on the transition; the first physical
	# release occurs in a following solver tick. Observe the actual
	# remaining countdown plus one bounded real simulation second.
	var remaining:float=maxf(0.0,float(game.countdown))
	var tick_rate:int=Engine.physics_ticks_per_second
	var max_observation:=ceili((remaining+1.0)*float(tick_rate))
	var observed:=0
	print("AVALANCHE BEFORE RELEASE ",JSON.stringify({"phase":game.phase,"countdown":remaining,"ticks_per_second":tick_rate,"max_observation_ticks":max_observation,"released":game.released,"active":game.active.size()}))
	for i in max_observation:
		await physics_frame
		observed=i+1
		if game.released>0 and not game.active.is_empty():break
	check(game.released>0 and not game.active.is_empty(),"actual Avalanche releases physical tires")
	var first_body:RigidBody3D=game.active[0] if not game.active.is_empty() else null
	print("AVALANCHE RELEASE WITNESS ",JSON.stringify({"phase":game.phase,"countdown":game.countdown,"observed_ticks":observed,"released":game.released,"active":game.active.size(),"body_id":first_body.get_instance_id() if is_instance_valid(first_body) else 0,"body_velocity":LabTrace.vec(first_body.linear_velocity) if is_instance_valid(first_body) else []}))
	if not await action("CHANGE CAMERA"):return
	await choose_mode(2)
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		check(false,"refuse actual gameplay preference writes without explicit isolated QA profile");finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--touch-journey="):journey=arg.trim_prefix("--touch-journey=")
		if arg.begins_with("--touch-qa-size="):
			var f:=arg.trim_prefix("--touch-qa-size=").split("x")
			if f.size()==2:requested_size=Vector2i(int(f[0]),int(f[1]))
	root.content_scale_size=requested_size
	root.size=requested_size
	await frames(5)
	check(root.get_visible_rect().size==Vector2(requested_size),"actual requested logical viewport")
	if journey in ["career","explore"] and FileAccess.file_exists(CareerProgress.SAVE_PATH):
		check(false,"fresh isolated career save required; never fabricate or reuse progression");finish();return
	nav=root.get_node("ModeNavigation");review=nav.touch_review
	check(ExperimentalFeatures.runtime_requested(&"touch_first_controls") and is_instance_valid(review) and not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual touch-only session, no emulated mouse/key")
	if not is_instance_valid(review):finish();return
	var initial:="res://scenes/descent_next_gen.tscn" if journey=="career" else "res://scenes/tire_bowling.tscn"
	var err:=change_scene_to_file(initial)
	check(err==OK,"actual public initial entry "+initial)
	if err!=OK:finish();return
	if not await wait_scene(initial):finish();return
	match journey:
		"career":await career_journey()
		"settings":await settings_journey()
		"explore":await explore_journey()
		"lab":await lab_journey()
		"creator":await creator_journey()
		"avalanche":await avalanche_journey()
		"bowling":await trial_journey(2)
		"curling":await trial_journey(3)
		"derby":await trial_journey(6)
		"ring":await trial_journey(7)
		"golf":await trial_journey(8)
		"artist":await trial_journey(9)
		"speed":await trial_journey(10)
		_:check(false,"unknown journey")
	finish()
func finish()->void:
	print("PUBLIC TOUCH JOURNEY ",journey," ",checks," checks, ",failures," failures, ",raw_actions," raw UI taps, ",raw_swipes," raw swipes")
	if is_instance_valid(review):print("TOUCH OWNER WITNESS ",JSON.stringify(review.snapshot()))
	quit(1 if failures>0 else 0)
