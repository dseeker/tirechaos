extends SceneTree
## Actual headless vector HUD Control and font/geometry fixture. No terrain, GPU, screenshot or gameplay claim.
## Run after camera HUD truth badge patch; optional HUD activation remains startup-latched.
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var explicit_cap:=DisplayServer.get_name()=="headless"
	if explicit_cap and not ("--qa-capability-forward" in args or "--qa-capability-compatibility" in args):quit(2);return
	var compatibility:= "--qa-capability-compatibility" in args if explicit_cap else WebProfile.compatibility()
	var expected_active:bool="--hud-motion-review" in args and not "--no-hud-motion-review" in args
	check(HUDMotionReview.active()==expected_active,"actual registry startup optional HUD default/explicit negative unchanged")
	var before_time:=Engine.time_scale
	var scene:=Node.new();root.add_child(scene);current_scene=scene
	var hud:=CinematicHUDArt.new();scene.add_child(hud)
	await process_frame
	check(is_instance_valid(hud.font_normal) and hud.mouse_filter==Control.MOUSE_FILTER_IGNORE,"actual optional vector HUD control and actual font ready, input pass-through")
	var descent=load("res://scripts/descent.gd")
	check(descent!=null,"actual composed Descent script loaded with normal autoloads")
	if descent==null:quit(3);return
	var all_fit:=true;var all_cues:=true;var modes_preserved:=true;var max_width:=0.;var min_px:=14;var count:=0;var compacted:=0
	for mode in Runtime.MODES:
		for shot in DescentCamera.LABELS:
			for surface in ["GRASS","POWDER","BASALT","WATER","DIRT","ICE","LAVA"]:
				for slow in [false,true]:
					var full:String=descent.camera_status_badge(mode.to_upper()+" / ",shot,true,surface,2.0 if slow else 0.0,.30 if slow else 1.0)
					var shown:=CinematicHUDArt.camera_badge_display(hud.font_normal,full)
					var text:String=shown.text
					count+=1
					if text!=full:compacted+=1
					max_width=maxf(max_width,shown.width);min_px=mini(min_px,shown.px)
					all_fit=all_fit and shown.px>=11 and shown.width<=390.0 and 26.0+shown.width<=CinematicHUDArt.ID_RIGHT-12.0
					all_cues=all_cues and text.contains(shot) and text.contains(surface) and (text.contains("0.3×") and text.contains("SLOW") if slow else not text.contains("SLOW"))
					modes_preserved=modes_preserved and (text.contains("EXPLORE") or text.contains("EXPLORATION") if "exploration" in mode else text.contains(mode.get_slice(" ",0).to_upper())) and (text.contains("NO RECORDS") if "no records" in mode else true)
	check(count==504 and all_fit and min_px>=11,"all 504 actual composed mode/camera/surface/slow labels fit fixed optional ribbon using actual font")
	check(all_cues and modes_preserved,"all actual camera, surface, slow factor, mode and no-record cues retained; no current tail truncation")
	var ready:String=descent.camera_status_badge("CLEAN CAREER / ","LAUNCH",false,"GRASS",0.,1.)
	check(CinematicHUDArt.camera_badge_display(hud.font_normal,ready).text=="CLEAN CAREER / LAUNCH","READY badge unchanged, no stale cues")
	var footer:=CinematicHUDArt.camera_footer_text(compatibility)
	check(footer.contains("L  OPTICS") and footer.contains("REDUCED")==compatibility and footer.contains("C  CAMERA") and footer.contains("P  PAUSE") and footer.contains("M  AUDIO"),"actual footer capability resolver preserves controls and qualifies Compatibility optics")
	var footer_width:=hud.font_normal.get_string_size(footer,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	for viewport:Vector2 in [Vector2(1280,720),Vector2(1920,1080),Vector2(2560,1080),Vector2(1024,576),Vector2(900,600),Vector2(390,700)]:
		hud.size=viewport
		var witness:=hud.visual_snapshot();var fit:float=witness.fit;var virtual:=viewport/fit;var span:Array=witness.objective_span
		var badge_right:float=(26.0+max_width)*fit
		var footer_left:float=(virtual.x*.5-footer_width*.5)*fit;var footer_right:float=(virtual.x*.5+footer_width*.5)*fit
		check(fit>0 and witness.viewport==[viewport.x,viewport.y] and badge_right< identity_right(fit) and float(span[0])<float(span[1]) and footer_left>260.0*fit and footer_right<viewport.x-274.0*fit,"actual optional HUD geometry safe at %dx%d (badge, objective gap, centered footer)"%[viewport.x,viewport.y])
	check(Engine.time_scale==before_time,"optional UI geometry never alters simulation time")
	print("OPTIONAL CAMERA HUD TRUTH capability=", "compatibility" if compatibility else "forward_plus", " headless=",explicit_cap," registry_active=",HUDMotionReview.active()," labels=",count," compacted=",compacted," max_badge_px=",max_width," min_font_px=",min_px," footer_px=",footer_width," checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
func identity_right(fit:float)->float:return CinematicHUDArt.ID_RIGHT*fit
