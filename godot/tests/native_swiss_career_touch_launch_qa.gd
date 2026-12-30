extends SceneTree
## Actual Swiss geographic Career UI route. Prior qualification is the same
## explicitly read-only in-memory test-history pattern as swiss_campaign_bridge;
## it is not a natural unlock, a user save or a fake gameplay/score claim.
const SWISS:="res://scenes/swiss_nextgen_stage.tscn"
const CAREER:="res://scenes/descent_next_gen.tscn"
var checks:=0
var failures:=0
var dims:=Vector2i(1280,720)
var arm:="qualified"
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
func full(c:Control)->bool:
	return safe(c) and visible_rect(c).is_equal_approx(c.get_global_rect())
func reveal(c:Control)->bool:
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
			if r.size.y<56.0:continue
			var target:=c.get_global_rect()
			if r.intersection(target).size.y>=44.0:continue
			var direction:=1.0 if target.get_center().y<r.get_center().y else -1.0
			var start:=r.get_center()-Vector2(0,direction*r.size.y*.30)
			var end:=r.get_center()+Vector2(0,direction*r.size.y*.30)
			var before:=scroll.scroll_vertical
			await touch(start,8,true);await drag(end,8,end-start);await touch(end,8,false)
			raw_swipes+=1
			print("SWISS TOUCH SCROLL ",before," -> ",scroll.scroll_vertical," target ",c.name," visible ",visible_rect(c))
			if scroll.scroll_vertical!=before:moved=true;break
		if not moved:return false
	return safe(c)
func tap(c:Control)->bool:
	if not await reveal(c):
		check(false,"actual reachable visible 44-logical touch target "+str(c.name if is_instance_valid(c) else "missing"));return false
	var r:=visible_rect(c)
	print("SWISS TOUCH TARGET ",c.name," actual ",c.get_global_rect()," clipped ",r)
	await touch(r.get_center(),0,true);await touch(r.get_center(),0,false);raw_actions+=1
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
			await frames(8);return true
		await process_frame
	check(false,"actual scene entered "+path);return false
func option(c:OptionButton,index:int)->bool:
	if not await tap(c):return false
	var sheet:Control=review.get_node_or_null("TouchChoiceSheet")
	check(is_instance_valid(sheet),"actual original option uses direct-touch choice sheet")
	if not is_instance_valid(sheet):return false
	var text:=("✓  " if index==c.selected else "")+c.get_item_text(index)
	var row:=button(sheet,text,true)
	check(is_instance_valid(row) and not row.disabled,"actual original choice row available "+text)
	if not is_instance_valid(row) or row.disabled:return false
	if not await tap(row):return false
	check(c.selected==index,"actual original OptionButton selected through raw touch")
	return c.selected==index
func slider(c:Slider,ratio:float)->bool:
	if not await reveal(c):
		check(false,"actual original slider reachable");return false
	var r:=visible_rect(c)
	var point:=r.position+Vector2(r.size.x*ratio,r.size.y*.5)
	await touch(point,1,true);await touch(point,1,false);raw_actions+=1
	return true
func saved_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func fixture_profile()->CareerRuntime:
	var runtime:=CareerRuntime.new()
	runtime.read_only=true
	# Existing swiss_campaign_bridge QA's exact in-memory prior-history
	# input. No current/future award, no disk writes, no unlocked user save.
	for i in range(4):
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv"
	return runtime
func enter_from_garage(runtime:CareerRuntime)->bool:
	var game:Variant=current_scene
	check(game.scene_file_path==CAREER and game.career==runtime and game.career_panel.visible,"actual existing Career garage same read-only prior-history runtime")
	if game.scene_file_path!=CAREER or not game.career_panel.visible:return false
	var garage:Variant=game.career_panel
	var picker:OptionButton=garage.stage_picker
	check(not picker.is_item_disabled(4) and picker.selected==4,"actual earned-profile geographic recommendation")
	if picker.is_item_disabled(4):return false
	if not await option(picker,4):return false
	if not await tap(button(garage,"LOAD MOUNTAIN")):return false
	return await wait_scene(SWISS)
func layout_ok(panel:SwissCareerTouchLaunchPanel)->bool:
	var viewport:=root.get_visible_rect()
	var rect:=panel.get_global_rect()
	var top_ok:=true
	for c in [nav.main_menu_button,review.get_node_or_null("TouchActionToggle")]:
		if is_instance_valid(c) and c.is_visible_in_tree() and rect.intersects(c.get_global_rect()):top_ok=false
	print("SWISS TOUCH LAYOUT ",JSON.stringify({"viewport":str(viewport),"panel":str(rect),"scroll":str(panel.configuration_scroll.get_global_rect()),"launch":str(panel.launch_button.get_global_rect()),"return":str(panel.return_button.get_global_rect()),"target_min":review.target_minimum()}))
	return viewport.encloses(rect) and top_ok and full(panel.launch_button) and full(panel.return_button) and visible_rect(panel.configuration_scroll).size.y>=44.0
func native_noop(stage:Variant,panel:SwissCareerTouchLaunchPanel=null)->void:
	var snapshot:Dictionary=nav.native_swiss_surface_snapshot()
	check(DisplayServer.get_name()=="headless" and not nav.native_safe_review_requested() and not is_instance_valid(nav.native_hub_safe_area) and not snapshot.configured and not snapshot.active and not snapshot.sheet_suspended and not snapshot.sheet_return_pending and str(snapshot.fault).is_empty(),"actual headless native review never creates or activates a safe-area owner")
	check(not is_instance_valid(stage.native_swiss_outer) and not is_instance_valid(stage.native_swiss_interior),"actual non-iOS stock layout does not create native safe wrappers")
	if is_instance_valid(panel):
		var minimum:=panel.native_safe_minimum()
		check(panel.get_parent() is CanvasLayer and not is_instance_valid(panel.native_safe_parent) and minimum.is_finite() and minimum.x>0.0 and minimum.y>0.0,"actual unchanged bottom dock parent and measured fixed-action minimum")

func native_noop_modal_roundtrip(stage:Variant,panel:SwissCareerTouchLaunchPanel)->bool:
	var panel_id:=panel.get_instance_id()
	var before:=saved_hash()
	var actions_button:Control=review.get_node_or_null("TouchActionToggle")
	if not await tap(actions_button):return false
	var sheet:Control=review.get_node_or_null("TouchActionsSheet")
	check(is_instance_valid(sheet) and review.native_swiss_touch_sheet_visible(),"actual existing native logical touch actions sheet opens")
	if not is_instance_valid(sheet):return false
	if not await tap(button(sheet,"SETTINGS",true)):return false
	var settings:Variant=root.get_node("PlayerSettings")
	check(settings.panel.visible and not review.native_swiss_touch_sheet_visible(),"actual Settings handoff closes the existing action sheet")
	if not settings.panel.visible:return false
	if not await tap(button(settings.panel,"RETURN TO GAME",true)):return false
	check(not settings.panel.visible and current_scene==stage and panel.get_instance_id()==panel_id and panel.visible,"actual Settings Return retains same Swiss dock")
	if not await tap(nav.main_menu_button):return false
	check(nav.menu_open and nav.hub.visible,"actual existing Hub overlays Swiss")
	if not nav.hub.visible:return false
	if not await tap(nav.hub.back_button):return false
	check(not nav.menu_open and current_scene==stage and panel.visible and panel.get_instance_id()==panel_id and stage.launch_serial==0 and saved_hash()==before,"actual Hub Return preserves same Swiss dock, no launch or save")
	native_noop(stage,panel)
	return failures==0

func qualified()->void:
	var runtime:=fixture_profile()
	var before_records:Dictionary=runtime.progress.records.duplicate(true)
	var before_stars:Array=runtime.progress.clean_stars.duplicate()
	var before_save:=saved_hash()
	set_meta("everest_return_runtime",runtime);set_meta("everest_return_stage",3)
	var err:=change_scene_to_file(CAREER);check(err==OK,"actual existing career scene entry")
	if err!=OK:return
	await scene_changed;await frames(8)
	if not await enter_from_garage(runtime):return
	var stage:Variant=current_scene
	check(stage.state=="READY" and stage.career==runtime and stage.career.read_only and stage.selected_tire_id=="suv" and stage.world.is_true_scale_swiss() and stage.tire.freeze,"actual geographic READY body same prior-history runtime")
	if arm=="negative":
		native_noop(stage)
		check(not is_instance_valid(stage.career_touch_launch_panel) and stage.stage_score==0 and stage.hit_ids.is_empty() and stage.launch_serial==0,"explicit negative leaves original Swiss READY path without new controls or launch")
		check(runtime.progress.records==before_records and runtime.progress.clean_stars==before_stars and saved_hash()==before_save,"negative does not save or grant an award")
		return
	var panel:SwissCareerTouchLaunchPanel=stage.career_touch_launch_panel
	check(is_instance_valid(panel) and panel.visible,"actual Swiss Career touch panel visible")
	if not is_instance_valid(panel):return
	check(layout_ok(panel),"actual bottom panel and fixed actions fully visible; persistent navigation unobscured")
	check(panel.launch_button.get_signal_connection_list("pressed").size()==1 and panel.return_button.get_signal_connection_list("pressed").size()==1 and panel.get_signal_connection_list("primary_pressed").size()==1 and panel.get_signal_connection_list("return_pressed").size()==1 and panel.get_signal_connection_list("requested_release").size()==1,"actual panel original intent callbacks exactly once")
	check((not is_instance_valid(stage.controls) or not stage.controls.visible) and (not is_instance_valid(stage.tire_picker) or not stage.tire_picker.visible),"no duplicate visible old keyboard-only controls in touch Career")
	native_noop(stage,panel)
	if arm=="qualified":
		if not await native_noop_modal_roundtrip(stage,panel):return
	if not await tap(panel.return_button):return
	if not await wait_scene(CAREER):return
	var returned:Variant=current_scene
	check(returned.career==runtime and returned.career_panel.visible and runtime.attempt_serial==-1 and runtime.progress.records==before_records and runtime.progress.clean_stars==before_stars and saved_hash()==before_save,"actual READY Return preserves same career runtime with no attempt/award")
	if not await enter_from_garage(runtime):return
	stage=current_scene;panel=stage.career_touch_launch_panel
	if not is_instance_valid(panel):check(false,"actual touch panel re-entry");return
	check(layout_ok(panel),"actual new panel after public re-entry still fit")
	var initial_body:int=stage.tire.get_instance_id()
	var initial_release:int=stage.release_index
	var next_release:=posmod(initial_release+1,panel.ridge_picker.item_count)
	var constants:Dictionary=stage.get_script().get_script_constant_map()
	var releases:Array=constants["RELEASES"]
	var release_names:Array=constants["RELEASE_NAMES"]
	if not await option(panel.ridge_picker,next_release):return
	check(stage.release_index==next_release and stage.world.release_m==releases[next_release] and stage.tire.get_instance_id()!=initial_body and stage.tire.freeze and stage.state=="READY","actual ridge selection resets genuine frozen body at source release seat")
	check(stage.launch_serial==0 and stage.stage_score==0 and stage.hit_ids.is_empty() and runtime.attempt_serial==-1,"ridge choice neither launches nor scores")
	var heading_before:float=stage.heading
	var power_before:float=stage.power
	var aim_ratio:=.74 if heading_before<180.0 else .26
	if not await slider(panel.aim_slider,aim_ratio):return
	check(absf(stage.heading-heading_before)>1.0 and is_equal_approx(stage.heading,panel.aim_slider.value),"actual visible aim sets authoritative heading")
	var speeds:=CareerLaunchProfile.speed_range(stage.spec)
	var power_ratio:=.80 if power_before<(speeds.x+speeds.y)*.5 else .20
	if not await slider(panel.power_slider,power_ratio):return
	check(absf(stage.power-power_before)>.05 and is_equal_approx(stage.power,panel.power_slider.value) and stage.power>=speeds.x and stage.power<=speeds.y,"actual visible release speed sets authoritative range-clamped power")
	check(stage.state=="READY" and stage.tire.freeze and stage.shots_left==5 and stage.launch_serial==0 and runtime.attempt_serial==-1,"actual slider changes never auto-launch")
	if not await reveal(panel.launch_button):
		check(false,"actual fixed Launch target reachable");return
	var body_id:int=stage.tire.get_instance_id()
	var speed:float=stage.power
	var heading:float=stage.heading
	var direction:=Vector3(sin(deg_to_rad(heading)),0,-cos(deg_to_rad(heading)))
	var launch_rect:=visible_rect(panel.launch_button)
	await touch(launch_rect.get_center(),0,true)
	check(stage.state=="READY" and stage.launch_serial==0,"actual Launch press alone has not started an attempt")
	# Input is genuine raw release dispatched by the existing binder; read
	# the actual solver body immediately before another frame, no state writes.
	var released:=InputEventScreenTouch.new()
	released.position=launch_rect.get_center();released.index=0;released.pressed=false
	root.push_input(released,true);raw_actions+=1
	check(stage.state=="RUNNING" and stage.launch_serial==1 and stage.shots_left==4 and stage.tire.get_instance_id()==body_id and not stage.tire.freeze,"actual raw Launch release starts exactly one genuine authoritative throw")
	check(stage.tire.linear_velocity.distance_to(direction*speed)<.02 and stage.tire.angular_velocity.distance_to(Vector3.UP.cross(direction)*CareerLaunchProfile.launch_spin(speed,stage.radius))<.02,"actual solver body initial velocity and spin match selected physical heading and speed")
	var launch_event:Dictionary={}
	for row in stage.events:
		if row.event=="launch":launch_event=row.data
	check(not launch_event.is_empty() and is_equal_approx(float(launch_event.get("speed_mps",-1)),speed) and is_equal_approx(float(launch_event.get("heading",-1)),heading) and launch_event.get("release_site","")==release_names[next_release] and int(stage.event_counts.get("launch",0))==1,"actual LabTrace event records the same ridge, heading and speed once")
	var release_position:Vector3=stage.tire.global_position
	for i in 40:await physics_frame
	check(is_instance_valid(stage.tire) and stage.tire.get_instance_id()==body_id and stage.tire.global_position.distance_to(release_position)>.05 and stage.path_length>.05 and stage.tire.linear_velocity.is_finite(),"actual physical body moves after release on real Swiss world")
	check(not panel.visible and runtime.progress.records==before_records and runtime.progress.clean_stars==before_stars and saved_hash()==before_save,"running dock hides; read-only genuine throw cannot fabricate prior records or save")
	native_noop(stage,panel)
	print("SWISS TOUCH PHYSICAL WITNESS ",JSON.stringify({"body_id":body_id,"release_index":next_release,"heading":heading,"speed_mps":speed,"path_m":stage.path_length,"actual_score":stage.stage_score,"actual_hits":stage.hit_ids.size(),"launch_count":stage.event_counts.get("launch",0),"save_before":before_save,"save_after":saved_hash()}))
func locked()->void:
	var before:=saved_hash()
	var err:=change_scene_to_file(SWISS);check(err==OK,"actual fresh geographic scene entry")
	if err!=OK:return
	await scene_changed;await frames(8)
	var stage:Variant=current_scene
	var panel:SwissCareerTouchLaunchPanel=stage.career_touch_launch_panel
	check(is_instance_valid(panel) and stage.state=="LOCKED" and not is_instance_valid(stage.tire),"fresh actual locked career has no tire and no grant")
	if not is_instance_valid(panel):return
	check(layout_ok(panel) and panel.launch_button.disabled and panel.ridge_picker.disabled and panel.tire_picker.disabled and not panel.aim_slider.editable and not panel.power_slider.editable,"actual locked control disabled; real fixed Return remains visible")
	native_noop(stage,panel)
	var runtime:CareerRuntime=stage.career
	if not await tap(panel.return_button):return
	if not await wait_scene(CAREER):return
	var returned:Variant=current_scene
	check(returned.career==runtime and returned.career_panel.visible and runtime.progress.clean_stars[4]==0 and saved_hash()==before,"actual locked Return preserves ordinary progression")
func ordinary()->void:
	var runtime:=fixture_profile()
	var before_save:=saved_hash()
	var before_stars:Array=runtime.progress.clean_stars.duplicate()
	var before_records:Dictionary=runtime.progress.records.duplicate(true)
	set_meta("swiss_stage_runtime",runtime)
	var err:=change_scene_to_file(SWISS);check(err==OK,"actual ordinary stock geographic fixture entry")
	if err!=OK:return
	await scene_changed;await frames(6)
	var stage:Variant=current_scene
	check(not is_instance_valid(stage.career_touch_launch_panel) and stage.state=="READY" and stage.career==runtime and stage.tire.freeze and stage.launch_serial==0,"ordinary/saved-OFF stock source has no extra touch panel or launch")
	native_noop(stage)
	check(runtime.progress.clean_stars==before_stars and runtime.progress.records==before_records and saved_hash()==before_save,"ordinary route fixture leaves progress and disk unchanged")
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("swiss-career-touch-qa"):
		check(false,"explicit named disposable QA profile required");finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--swiss-touch-qa-arm="):arm=arg.trim_prefix("--swiss-touch-qa-arm=")
		if arg.begins_with("--touch-qa-size="):
			var parts:=arg.trim_prefix("--touch-qa-size=").split("x")
			if parts.size()==2:dims=Vector2i(int(parts[0]),int(parts[1]))
	root.content_scale_size=dims;root.size=dims;await frames(6)
	check(root.get_visible_rect().size==Vector2(dims),"actual requested logical viewport")
	nav=root.get_node("ModeNavigation");review=nav.touch_review
	if arm=="ordinary":
		check(not is_instance_valid(review),"ordinary/explicit touch OFF raw adapter absent")
		if not is_instance_valid(review):await ordinary()
	else:
		check(is_instance_valid(review) and not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual direct touch profile, no synthetic mouse")
		if is_instance_valid(review):
			if arm=="locked":await locked()
			elif arm in ["qualified","negative"]:
				if arm=="negative":check("--no-swiss-career-touch-launch" in OS.get_cmdline_user_args(),"actual explicit Swiss panel negative argument")
				if failures==0:await qualified()
			else:check(false,"known actual route arm")
	finish()
func finish()->void:
	print("NATIVE SWISS CAREER TOUCH QA ",checks," checks, ",failures," failures raw_taps=",raw_actions," raw_swipes=",raw_swipes)
	quit(1 if failures>0 else 0)
