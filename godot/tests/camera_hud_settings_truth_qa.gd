extends SceneTree
## Cheap actual UI controls fixture, no terrain/game scene. Actual headless capabilities can be supplied explicitly; this is label/geometry proof, not GPU pixels.
const CareerRuntimeProfile=preload("res://scripts/career_runtime.gd")
var checks:=0
var failures:=0
var headless_fixture:=false
var compatibility:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func sync(s:Node)->void:
	s._sync_controls()
	if headless_fixture:s._apply_film_control(compatibility,not compatibility,s._scene_optics_gate())
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var renderer:=RenderingServer.get_current_rendering_method()
	compatibility=WebProfile.compatibility()
	headless_fixture=DisplayServer.get_name()=="headless"
	if headless_fixture:
		if not ("--qa-capability-forward" in args or "--qa-capability-compatibility" in args):quit(2);return
		compatibility="--qa-capability-compatibility" in args
		check(true,"headless actual UI controls, explicit "+("Compatibility" if compatibility else "Forward+")+" capability fixture, no renderer pixel claim")
	else:check(renderer in ["forward_plus","gl_compatibility"] and compatibility==(renderer=="gl_compatibility"),"actual selected native rendering backend")
	var s:=root.get_node("PlayerSettings")
	# Actual existing UI scene lens pass, no world or game-state mutation.
	var scene:=Node3D.new();root.add_child(scene);current_scene=scene
	var fx:CinematicLensFX
	if headless_fixture:
		fx=CinematicLensFX.new();fx.allowed=CinematicLensFX.default_enabled(compatibility,args);scene.add_child(fx)
	else:fx=CinematicLensFX.create_for_scene(scene)
	for i in 2:await process_frame
	check(is_instance_valid(fx) and fx.allowed!=compatibility,"actual default scene optics gate unchanged")
	check(not s.values.film_look,"actual default film preference unchanged")
	s.toggle_menu();sync(s)
	var button:CheckButton=s.controls["film_look"]
	for i in 2:await process_frame
	check(button.is_visible_in_tree() and root.get_visible_rect().has_point(button.get_global_rect().get_center()) and not button.button_pressed,"actual visible settings checkbox on actual viewport")
	var before_time:=Engine.time_scale
	var explicit_off:bool="--no-film-look" in args
	var focus_only:bool="--film-focus" in args and not "--film-look" in args and not explicit_off
	if focus_only:
		check(not button.button_pressed and button.text.begins_with("Launch flag"),"per-kind launch request does not alter saved checkbox")
		if compatibility:check(button.text.contains("not supported on GL"),"GL physical-focus-only flag honestly unsupported")
		else:check(button.text.contains("native effects"),"native high physical-focus opt-in eligibility truthful")
	else:
		check(button.text=="Preview off","no film preview request before user opt-in")
		s.set_value("film_look",true,false);sync(s)
		await process_frame
		check(root.get_visible_rect().encloses(button.get_global_rect()),"requested film wording remains within actual settings viewport")
		check(button.button_pressed and bool(s.values.film_look),"actual checkbox reflects requested preference")
		if explicit_off:check(button.text.contains("launch disabled"),"explicit film launch disable vetoes requested checkbox without changing preference")
		else:
			if compatibility:
				check(button.text.contains("L overlay off") and button.tooltip_text.contains("not physical focus or motion blur"),"actual GL checkbox explains default disabled scene pass / no native focus motion claim")
				fx.toggle_scene();sync(s);check(fx.allowed and button.text.contains("reduced grade"),"actual L overlay toggle gate now permits reduced grade preference")
			else:
				check(button.text.contains("native effects"),"actual native high checkbox describes supported scene effects without claiming observed pixels")
				fx.toggle_scene();sync(s);check(not fx.allowed and button.text.contains("focus eligible / L off") and button.tooltip_text.contains("physical focus is separate"),"native L overlay disabled truthfully distinguishes separate physical focus")
				fx.toggle_scene();sync(s)
			s.set_value("quality",1,false);sync(s);check(button.text.contains("grade"),"actual balanced tier only grade preview eligible")
			s.set_value("quality",0,false);sync(s);check(button.text.contains("Performance off"),"actual Performance preference reports disabled optics")
			s.set_value("quality",2,false);s.set_value("reduce_motion",true,false);sync(s);check(button.text.contains("comfort off") and button.button_pressed,"actual comfort veto does not modify user film preference")
			s.set_value("reduce_motion",false,false);s.set_value("lens_strength",0.0,false);sync(s);check(button.text.contains("strength 0%") and button.button_pressed,"actual zero strength veto does not modify user film preference")
			s.set_value("lens_strength",1.0,false)
		s.set_value("film_look",false,false);sync(s);check(not button.button_pressed and button.text=="Preview off","actual preference off restored, no camera effect forced")
	# Run the shipping badge helper on actual Label and actual font sizing, without building terrain.
	var descent=load("res://scripts/descent.gd")
	check(descent!=null,"actual Descent script loaded in runtime with normal autoloads")
	if descent!=null:
		var label:=Label.new();scene.add_child(label)
		label.text=descent.camera_status_badge("FREE EXPLORATION (NO RECORDS) / ","FORMATION DRONE",true,"POWDER",2.2,.30)
		check(label.text.contains("FORMATION DRONE") and label.text.contains("POWDER") and label.text.contains("SLOW MOTION 0.3×"),"actual next-gen badge retains real camera/surface/slow-motion cues")
		var px:=DescentHUDArt.camera_badge_font_px(ThemeDB.fallback_font,label.text)
		check(px>=11 and ThemeDB.fallback_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=DescentHUDArt.TOP_IDENTITY_RIGHT-45.0,"long camera badge remains in unchanged identity ribbon")
		var all_fit:=true
		for mode in CareerRuntimeProfile.MODES:
			for shot in DescentCamera.LABELS:
				for surface in ["GRASS","POWDER","BASALT","WATER","DIRT","ICE","LAVA"]:
					var b:String=descent.camera_status_badge(mode.to_upper()+" / ",shot,true,surface,2.0,.30)
					var font_px:=DescentHUDArt.camera_badge_font_px(ThemeDB.fallback_font,b)
					all_fit=all_fit and font_px>=11 and ThemeDB.fallback_font.get_string_size(b,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x<=DescentHUDArt.TOP_IDENTITY_RIGHT-45.0
		check(all_fit,"all four actual mode labels, nine camera names and seven surfaces fit original HUD identity width")
		label.text=descent.camera_status_badge("CLEAN CAREER / ","SKATE CAM",true,"GRASS",0.0,1.0)
		check(label.text=="CLEAN CAREER / SKATE CAM  ·  GRASS","live camera badge no stale slow-motion cue")
		label.text=descent.camera_status_badge("CLEAN CAREER / ","LAUNCH",false,"GRASS",0.0,1.0)
		check(label.text=="CLEAN CAREER / LAUNCH","READY camera badge no stale ground status")
		label.text=descent.camera_status_badge("CAMPAIGN  /  ","CHASE",true,"DIRT",2.0,.30)
		check(label.text=="CAMPAIGN  /  CHASE  ·  DIRT  ·  SLOW MOTION 0.3×","legacy camera badge behavior preserved")
	check(Engine.time_scale==before_time,"actual label/preferences never alter simulation clock")
	s.toggle_menu();check(not s.panel.visible and not paused,"actual settings closes and restores pause")
	print("CAMERA HUD SETTINGS TRUTH renderer=",renderer," headless_capability_fixture=",headless_fixture," compatibility=",compatibility," checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
