extends SceneTree
## Actual headless garage controls and actual catalog/record APIs, no terrain.
const Runtime=preload("res://scripts/career_runtime.gd")
const P=Runtime.Progress
class FixtureGame extends Node3D:
	var career:=CareerRuntime.new()
	var state:="READY"
	var shots:=5
	const MAX_SHOTS:=5
	var biome:=0
	var route_hint:=-1
	func garage_route_selection()->int:return route_hint if route_hint>=0 else biome
	var livery_calls:=0
	func _select_tire(i:int)->void:career.select(i)
	func _career_set_stage(_s:int,_m:int)->bool:return true
	func _apply_career_livery()->void:livery_calls+=1
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label);if not ok:fails+=1
func qualify(p:P,stage:int,id:String)->Dictionary:
	var a:=p.begin_attempt(stage,id,P.Mode.CAREER)
	return {} if a.is_empty() else p.finish_attempt(a.serial,ceili(P.target_for(stage)*1.15),true,"RUN COMPLETE",10)
func run()->void:
	var g:=FixtureGame.new();root.add_child(g)
	var garage=load("res://scripts/career_garage.gd").new();garage.game=g;g.add_child(garage);garage.toggle();await process_frame
	check(garage.rows.size()==15 and garage.livery_buttons.size()==3 and garage.fitting_buttons.size()==3,"actual garage has 15 tire cards and exactly three independent choices each")
	check(garage.preview_design==0 and garage.fitting_preview==0,"fresh selected stock and stock fitting")
	# In-memory earlier-stage qualification, no actual career awards or file.
	for stage in 5:g.career.progress.clean_stars[stage]=2
	g.route_hint=5;garage.refresh()
	check(garage.stage_picker.selected==5 and garage.stage_picker.get_item_text(5).contains("RECOMMENDED") and garage.hero_metric_tags[2].text.contains("ICE"),"actual garage advertises authorized geographic route and correct fitting surface independent of backdrop")
	garage.stage_picker.select(2);garage.stage_picker.item_selected.emit(2);garage.refresh(true)
	check(garage.stage_picker.selected==2 and garage.hero_metric_tags[2].text.contains("BASALT"),"explicit selected route persists through tire refresh and updates fitting preview")
	g.career.progress.clean_stars.fill(0);g.route_hint=-1;garage.refresh()

	garage.livery_buttons[2].pressed.emit();garage.fitting_buttons[2].pressed.emit();await process_frame
	check(garage.preview_design==2 and garage.fitting_preview==2 and garage.livery_apply.disabled and garage.fitting_apply.disabled,"locked cosmetic and fitting inspect independently, no apply")
	garage.rows[14].pressed.emit();await process_frame
	check(garage.inspected==14 and garage.preview_design==0 and garage.fitting_preview==0 and g.career.selected_id=="child_bike","locked tire is inspectable and defaults stock, not illegally selected")
	garage.rows[0].pressed.emit();await process_frame
	var p:P=g.career.progress;var r:=qualify(p,0,"child_bike")
	check(r.liveries==[1,2],"higher true profile medal earns both lower appearance and elite")
	garage.refresh();garage.livery_buttons[2].pressed.emit();await process_frame
	check(not garage.livery_apply.disabled,"earned elite apply available in actual garage")
	var before:Dictionary=g.career.spec();garage.livery_apply.pressed.emit();await process_frame
	check(g.career.livery_for()==2 and g.livery_calls==1 and g.career.spec()==before,"actual apply persists chosen cosmetic callback; spec unchanged")
	var mat:=Runtime.livery_material(before,g.career.livery_for())
	check(mat.get_shader_parameter("livery_neutral") and mat.get_shader_parameter("livery_index")==1,"actual selected elite applied to real carcass shader")
	check(not g.career.fitting_preference_available("child_bike",1),"fittings independently locked until full clean mastery")
	for stage in range(1,6):qualify(p,stage,"child_bike")
	check(p.mastery_unlocked(),"genuine qualification fixture unlocked full clean mastery")
	garage.refresh();garage.fitting_buttons[1].pressed.emit();await process_frame
	check(garage.preview_design==2 and garage.fitting_preview==1 and not garage.fitting_apply.disabled,"fitting and livery previews combinable; eligible fitting preference can be saved")
	check(garage.hero_numbers[0].text!="%.2f kg"%float(before.mass) and "PREVIEW" in garage.hero_metric_tags[0].text,"actual fitting preview calculates effective mass and labels it preview")
	garage.fitting_apply.pressed.emit();await process_frame
	check(g.career.fitting_preference_for()==1 and g.career.livery_for()==2 and g.career.resolved_fitting_id()=="stock","saved fitting and elite are independent; scored career stays stock physical fitting")
	check(g.career.spec()==before,"fitting selection UI itself does not mutate physical spec")
	var path:="user://customization-qa-profile.cfg";check(p.save_profile(path)==OK,"both independent preferences saved in existing V2 profile")
	var reload:=P.new();check(reload.load_profile(path,"user://customization-none.cfg")==OK and reload.livery_for("child_bike")==2 and reload.fitting_preference_for("child_bike")==1,"reload preserves both choices independently")
	var cfg:=ConfigFile.new();cfg.load(path);cfg.set_value("cosmetics","fittings",{"child_bike":3,"unknown_tire":1});cfg.save(path)
	var sanitized:=P.new();check(sanitized.load_profile(path,"user://customization-none.cfg")==OK and sanitized.fitting_preference_for("child_bike")==0 and sanitized.livery_for("child_bike")==2,"invalid fourth fitting/unknown tire sanitize without erasing valid livery")
	g.career.set_mode(P.Mode.PRACTICE)
	check(g.career.resolved_fitting_id()==Runtime.Fittings.id_for_level("child_bike",1),"recordless practice can resolve earned fitting; actual physical integration is separate")
	g.career.set_mode(P.Mode.MASTERY)
	check(g.career.resolved_fitting_id()=="stock","scored mastery cannot sneak in functional fitting")
	var dev:=Runtime.new();check(not dev.set_developer_livery_preview(true),"writable normal runtime cannot enable DEV preview")
	dev.setup_exploration();check(dev.set_developer_livery_preview(true) and dev.choose_livery("ultra_mining_truck",2) and dev.choose_fitting_preference("ultra_mining_truck",2) and dev.livery_for("ultra_mining_truck")==2 and dev.fitting_preference_for("ultra_mining_truck")==2,"read-only DEV can choose both appearances/fittings without earned records")
	check(dev.progress.records.is_empty() and dev.progress.livery_selections.is_empty() and dev.progress.fitting_preferences.is_empty(),"DEV temporary preferences never mutate real profile")
	for f in [path,path+".previous",path+".tmp"]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	g.queue_free();await process_frame
	print("CAREER CUSTOMIZATION UI QA ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
