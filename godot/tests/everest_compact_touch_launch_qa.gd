extends SceneTree
## Actual original Everest panel, public Garage route, genuine raw touch.
## Explicit disposable read-only prior-five-stage history is test input,
## not a natural unlock/user progression nor a physical device proof.
const EVEREST:="res://scenes/everest_nextgen_stage.tscn"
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
			# 98d8 actual 720x400 RED: an 86-high scroll viewport and 44-high
			# target allowed offsets 60..102, but fixed 52-unit swipes went
			# 52 <-> 104 forever. Choose the next genuine drag from measured
			# target/scroll centers, retaining the actual binder drag threshold
			# and all real clipping/44-unit gates. Never set scroll directly.
			var center_delta:=target.get_center().y-r.get_center().y
			var direction:=1.0 if center_delta<0.0 else -1.0
			var travel:=clampf(absf(center_delta),14.0,r.size.y*.60)
			var start:=r.get_center()-Vector2(0,direction*travel*.5)
			var end:=r.get_center()+Vector2(0,direction*travel*.5)
			var before:=scroll.scroll_vertical
			await touch(start,8,true);await drag(end,8,end-start);await touch(end,8,false)
			raw_swipes+=1
			print("EVEREST TOUCH SCROLL ",before," -> ",scroll.scroll_vertical," target ",c.name," requested_raw_travel ",travel," center_delta ",center_delta," visible ",visible_rect(c))
			if scroll.scroll_vertical!=before:moved=true;break
		if not moved:return false
	return safe(c)
func tap(c:Control)->bool:
	if not await reveal(c):
		check(false,"actual reachable visible 44-logical touch target "+str(c.name if is_instance_valid(c) else "missing"));return false
	var r:=visible_rect(c)
	print("EVEREST TOUCH TARGET ",c.name," actual ",c.get_global_rect()," clipped ",r)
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
	# Same existing geographic prior-history QA pattern: no Stage 6 award,
	# no saved medals or user profile edits.
	for i in range(5):
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv"
	return runtime

func enter_from_garage(runtime:CareerRuntime)->bool:
	var game:Variant=current_scene
	check(game.scene_file_path==CAREER and game.career==runtime and game.career_panel.visible,"actual existing Garage same read-only prior-history runtime")
	if game.scene_file_path!=CAREER or not game.career_panel.visible:return false
	var garage:Variant=game.career_panel
	var picker:OptionButton=garage.stage_picker
	check(not picker.is_item_disabled(5),"actual prior-five-history entitlement to Everest")
	if picker.is_item_disabled(5):return false
	if not await option(picker,5):return false
	if not await tap(button(garage,"LOAD MOUNTAIN")):return false
	return await wait_scene(EVEREST)

func rects(panel:EverestLaunchPanel)->Dictionary:
	var viewport:=root.get_visible_rect()
	var rect:=panel.get_global_rect()
	var actual:Dictionary={}
	var all_inside:=viewport.encloses(rect)
	for c in [panel.tire_picker,panel.aim_slider,panel.power_slider,panel.launch_button,panel.garage_button,panel.camera_button,panel.reset_button]:
		var control:=c as Control
		var parents:Array[String]=[]
		var p:=control.get_parent()
		while is_instance_valid(p):
			parents.append(str(p.name));p=p.get_parent()
		actual[str(control.name)+"#"+str(control.get_instance_id())]={"rect":str(control.get_global_rect()),"clip":str(visible_rect(control)),"inside":full(control),"parents":parents,"minimum":str(control.custom_minimum_size)}
	var nav_clear:=true
	if is_instance_valid(nav):
		for c in [nav.main_menu_button,review.get_node_or_null("TouchActionToggle") if is_instance_valid(review) else null]:
			var control:=c as Control
			if is_instance_valid(control) and control.is_visible_in_tree() and rect.intersects(control.get_global_rect()):nav_clear=false
	var output:Dictionary={"viewport":str(viewport),"panel":str(rect),"panel_inside":all_inside,"nav_clear":nav_clear,"controls":actual}
	if panel is EverestCompactTouchLaunchPanel:
		var compact:=panel as EverestCompactTouchLaunchPanel
		output["compact"]=compact.compact_active
		if compact.compact_active:
			output["scroll"]=str(compact.configuration_scroll.get_global_rect())
			output["scroll_visible"]=str(visible_rect(compact.configuration_scroll))
	print("EVEREST TOUCH RECT ",JSON.stringify(output))
	return output

func layout_ok(panel:EverestLaunchPanel)->bool:
	var evidence:=rects(panel)
	var floor_value:float=review.target_minimum()
	var fixed:=full(panel.launch_button) and full(panel.garage_button)
	var actions_proper:=visible_rect(panel.launch_button).size.x>=floor_value and visible_rect(panel.launch_button).size.y>=floor_value and visible_rect(panel.garage_button).size.x>=floor_value and visible_rect(panel.garage_button).size.y>=floor_value
	var condition:bool=evidence.panel_inside and evidence.nav_clear and fixed and actions_proper and not panel.launch_button.get_global_rect().intersects(panel.garage_button.get_global_rect())
	if panel is EverestCompactTouchLaunchPanel and (panel as EverestCompactTouchLaunchPanel).compact_active:
		var compact:=panel as EverestCompactTouchLaunchPanel
		condition=condition and compact.launch_button.get_parent()==compact.fixed_actions and compact.garage_button.get_parent()==compact.fixed_actions and visible_rect(compact.configuration_scroll).size.y>=floor_value
		for c in [panel.tire_picker,panel.aim_slider,panel.power_slider,panel.camera_button,panel.reset_button]:condition=condition and compact.configuration_scroll.is_ancestor_of(c)
	return condition

func controls_ids(panel:EverestLaunchPanel)->Array:
	return [panel.tire_picker.get_instance_id(),panel.aim_slider.get_instance_id(),panel.power_slider.get_instance_id(),panel.launch_button.get_instance_id(),panel.garage_button.get_instance_id(),panel.camera_button.get_instance_id(),panel.reset_button.get_instance_id()]

func qualified()->void:
	var runtime:=fixture_profile()
	var before_records:Dictionary=runtime.progress.records.duplicate(true)
	var before_stars:Array=runtime.progress.clean_stars.duplicate()
	var before_save:=saved_hash()
	set_meta("everest_return_runtime",runtime);set_meta("everest_return_stage",4)
	var err:=change_scene_to_file(CAREER);check(err==OK,"actual Career scene entry")
	if err!=OK:return
	await scene_changed;await frames(8)
	if not await enter_from_garage(runtime):return
	var stage:Variant=current_scene
	var panel:EverestLaunchPanel=stage.launch_panel
	check(stage.state=="READY" and stage.career==runtime and stage.career.read_only and stage.selected_tire_id=="suv" and stage.tire.freeze,"actual Everest READY body with same read-only prior-five-stage runtime")
	if not is_instance_valid(panel):check(false,"actual original panel exists");return
	if arm=="negative" or arm=="baseline":
		check(not (panel is EverestCompactTouchLaunchPanel),"actual negative/default instantiates original panel, no compact subclass")
		var usable:=layout_ok(panel)
		check(usable,"actual stock geometry gate; inherited clipping remains RED")
		check(stage.launch_serial==0 and runtime.attempt_serial==-1 and runtime.progress.records==before_records and runtime.progress.clean_stars==before_stars and saved_hash()==before_save,"baseline/negative no launch or progression mutation")
		return
	check(panel is EverestCompactTouchLaunchPanel,"actual opt-in Everest subclass, same original inputs")
	if not (panel is EverestCompactTouchLaunchPanel):return
	var compact:=panel as EverestCompactTouchLaunchPanel
	check(compact.compact_active==(dims.x<1050 or dims.y<560),"actual narrow/short-only policy")
	check(layout_ok(panel),"actual bottom panel, fixed Launch/Return actions, navigation and measurable targets")
	check(panel.launch_button.get_signal_connection_list("pressed").size()==1 and panel.garage_button.get_signal_connection_list("pressed").size()==1 and panel.get_signal_connection_list("primary_pressed").size()==1 and panel.get_signal_connection_list("garage_pressed").size()==1 and panel.get_signal_connection_list("requested_heading").size()==1 and panel.get_signal_connection_list("requested_power").size()==1,"same original genuine callbacks exactly once")
	if failures>0:return
	# Actual READY Return, then real public re-entry; no hidden scene changes.
	if not await tap(panel.garage_button):return
	if not await wait_scene(CAREER):return
	var returned:Variant=current_scene
	check(returned.career==runtime and returned.career_panel.visible and runtime.attempt_serial==-1 and runtime.progress.records==before_records and runtime.progress.clean_stars==before_stars and saved_hash()==before_save,"actual READY Return preserves same career with no attempt/award")
	if not await enter_from_garage(runtime):return
	stage=current_scene;panel=stage.launch_panel
	check(layout_ok(panel),"actual real re-entry retains visible fixed controls")
	if failures>0:return
	var ids:=controls_ids(panel)
	var body_id:int=stage.tire.get_instance_id()
	var heading_before:float=stage.heading
	var power_before:float=stage.power
	var aim_ratio:=.74 if heading_before<180.0 else .26
	if not await slider(panel.aim_slider,aim_ratio):return
	check(absf(stage.heading-heading_before)>1.0 and is_equal_approx(stage.heading,panel.aim_slider.value),"actual visible raw aim sets authoritative heading")
	var speeds:=CareerLaunchProfile.speed_range(stage.spec)
	var power_ratio:=.80 if power_before<(speeds.x+speeds.y)*.5 else .20
	if not await slider(panel.power_slider,power_ratio):return
	check(absf(stage.power-power_before)>.05 and is_equal_approx(stage.power,panel.power_slider.value) and stage.power>=speeds.x and stage.power<=speeds.y,"actual visible raw power sets legal speed")
	check(stage.state=="READY" and stage.tire.freeze and stage.shots_left==5 and stage.launch_serial==0 and stage.tire.get_instance_id()==body_id and runtime.attempt_serial==-1,"actual sliders neither launch nor replace body")
	var aim_selected:float=stage.heading
	var power_selected:float=stage.power
	if dims.x<1050 or dims.y<560:
		root.content_scale_size=Vector2i(1280,720);root.size=Vector2i(1280,720);await frames(12)
		check(not (panel as EverestCompactTouchLaunchPanel).compact_active and controls_ids(panel)==ids and stage.heading==aim_selected and stage.power==power_selected and stage.tire.get_instance_id()==body_id and layout_ok(panel),"actual wide restoration reuses same controls, body and selected values")
		root.content_scale_size=dims;root.size=dims;await frames(12)
		check((panel as EverestCompactTouchLaunchPanel).compact_active and controls_ids(panel)==ids and stage.heading==aim_selected and stage.power==power_selected and layout_ok(panel),"actual narrow reflow restores same controls and motion-free READY")
	if failures>0:return
	# Camera/reset remain real scrollable original inputs; verify reachability
	# without triggering their gameplay action. Launch remains fixed.
	for c in [panel.camera_button,panel.reset_button]:
		check(await reveal(c),"actual raw scroll makes original secondary action reachable "+c.text)
	if failures>0:return
	var speed:float=stage.power
	var heading:float=stage.heading
	var direction:=Vector3(sin(deg_to_rad(heading)),0,-cos(deg_to_rad(heading)))
	var launch_rect:=visible_rect(panel.launch_button)
	if not full(panel.launch_button):check(false,"actual fixed launch accessible");return
	await touch(launch_rect.get_center(),0,true)
	check(stage.state=="READY" and stage.launch_serial==0,"actual touch press alone does not release")
	var released:=InputEventScreenTouch.new()
	released.position=launch_rect.get_center();released.index=0;released.pressed=false
	root.push_input(released,true);raw_actions+=1
	check(stage.state=="RUNNING" and stage.launch_serial==1 and stage.shots_left==4 and stage.tire.get_instance_id()==body_id and not stage.tire.freeze,"actual raw release starts exactly one genuine authoritative throw")
	check(stage.tire.linear_velocity.distance_to(direction*speed)<.02 and stage.tire.angular_velocity.distance_to(Vector3.UP.cross(direction)*CareerLaunchProfile.launch_spin(speed,stage.radius))<.02,"actual solver initial velocity and spin match selected physical heading and power")
	var launch_event:Dictionary={}
	for row in stage.events:
		if row.event=="launch":launch_event=row.data
	check(not launch_event.is_empty() and is_equal_approx(float(launch_event.get("speed_mps",-1)),speed) and is_equal_approx(float(launch_event.get("heading",-1)),heading) and int(stage.event_counts.get("launch",0))==1,"actual original launch trace records same selected inputs once")
	var release_position:Vector3=stage.tire.global_position
	for i in 40:await physics_frame
	check(is_instance_valid(stage.tire) and stage.tire.get_instance_id()==body_id and stage.tire.global_position.distance_to(release_position)>.05 and stage.path_length>.05 and stage.tire.linear_velocity.is_finite(),"actual body moves on real Everest world")
	check(not panel.visible and runtime.progress.records==before_records and runtime.progress.clean_stars==before_stars and saved_hash()==before_save,"running dock hides; read-only actual throw cannot fabricate awards or save")
	print("EVEREST TOUCH PHYSICAL WITNESS ",JSON.stringify({"body_id":body_id,"heading":heading,"speed_mps":speed,"path_m":stage.path_length,"actual_score":stage.stage_score,"actual_hits":stage.hit_ids.size(),"launch_count":stage.event_counts.get("launch",0),"save_before":before_save,"save_after":saved_hash()}))

func locked()->void:
	var before:=saved_hash()
	var err:=change_scene_to_file(EVEREST);check(err==OK,"actual fresh Everest scene entry")
	if err!=OK:return
	await scene_changed;await frames(8)
	var stage:Variant=current_scene
	var panel:EverestLaunchPanel=stage.launch_panel
	check(panel is EverestCompactTouchLaunchPanel and stage.state=="LOCKED" and not is_instance_valid(stage.tire),"fresh actual locked career has no tire or grant")
	if not is_instance_valid(panel):return
	check(layout_ok(panel) and panel.launch_button.disabled and panel.tire_picker.disabled and not panel.aim_slider.editable and not panel.power_slider.editable,"actual lock retained; original fixed Return remains visible")
	if failures>0:return
	var runtime:CareerRuntime=stage.career
	if not await tap(panel.garage_button):return
	if not await wait_scene(CAREER):return
	var returned:Variant=current_scene
	check(returned.career==runtime and returned.career_panel.visible and runtime.progress.clean_stars[4]==0 and saved_hash()==before,"actual locked Return preserves ordinary progression")

func ordinary()->void:
	var runtime:=fixture_profile()
	var before_save:=saved_hash()
	set_meta("everest_stage_runtime",runtime)
	var err:=change_scene_to_file(EVEREST);check(err==OK,"actual ordinary stock Everest fixture entry")
	if err!=OK:return
	await scene_changed;await frames(8)
	var stage:Variant=current_scene
	var panel:EverestLaunchPanel=stage.launch_panel
	check(is_instance_valid(panel) and not (panel is EverestCompactTouchLaunchPanel) and stage.state=="READY" and stage.career==runtime and stage.tire.freeze and stage.launch_serial==0,"ordinary/saved-OFF exact old panel, no extra touch presentation or auto launch")
	rects(panel)
	check(saved_hash()==before_save,"ordinary fixture leaves disk unchanged")

func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("everest-compact-touch-qa"):
		check(false,"explicit named disposable QA profile required");finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--everest-touch-qa-arm="):arm=arg.trim_prefix("--everest-touch-qa-arm=")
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
		check(is_instance_valid(review) and not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual direct touch profile without emulation")
		if is_instance_valid(review):
			if arm=="locked":await locked()
			elif arm in ["qualified","negative","baseline"]:
				if arm=="negative":check("--no-everest-touch-compact-launch" in OS.get_cmdline_user_args(),"actual explicit negative")
				if arm=="baseline":check("--everest-touch-compact-launch" not in OS.get_cmdline_user_args(),"actual default compact flag absent")
				if failures==0:await qualified()
			else:check(false,"known actual route arm")
	finish()
func finish()->void:
	print("EVEREST COMPACT TOUCH QA ",checks," checks, ",failures," failures raw_taps=",raw_actions," raw_swipes=",raw_swipes)
	quit(1 if failures>0 else 0)
