extends SceneTree
const ImpactReadout=preload("res://scripts/career_impact_readout.gd")
# Actual Godot font measurement and virtual/physical safe-area policy only.
# No renderer pixel/native claim, no game state injection.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var heading:Font=load("res://assets/fonts/BebasNeue-Regular.ttf") as Font
	var normal:Font=ThemeDB.fallback_font
	var v:=Vector2(1600,900)
	for window in [Vector2(1280,720),Vector2(1600,900),Vector2(1920,1080),Vector2(2560,1080)]:
		var fit:=CareerCompactHUD.fit(v)
		var virtual_size:=v/fit
		var r:=CareerCompactHUD.top_rects(virtual_size,false)
		var span:=CareerCompactHUD.objective_span(v)
		ck("actual policy and physical readable font at "+str(window),CareerCompactHUD.eligible(v,window) and CareerCompactHUD.virtual_to_actual(v,window)*CareerCompactHUD.MIN_FONT_PX>=13.98)
		# Construct actual Label Controls so actual theme font size, not only
		# vector scale, must remain readable after content viewport scaling.
		var physical_scale:=minf(window.x/v.x,window.y/v.y)
		var label:=Label.new();label.add_theme_font_size_override("font_size",CareerCompactHUD.label_font_px(v,window,14));root.add_child(label)
		ck("actual Control label min physical pixels "+str(window),float(label.get_theme_font_size("font_size"))*physical_scale>=14.)
		label.free()
		ck("actual safe top cards and center objective span distinct "+str(window),r.identity.end.x*fit+11.99<=span.x and span.y<=r.score.position.x*fit-11.99 and span.y-span.x<=CareerCompactHUD.OBJECTIVE_MAX*fit+.01 and Rect2(Vector2.ZERO,virtual_size).encloses(r.identity) and Rect2(Vector2.ZERO,virtual_size).encloses(r.score))
	ck("portrait, short and undersized desktop choose old safe UI",not CareerCompactHUD.eligible(Vector2(900,1600),Vector2(900,1600)) and not CareerCompactHUD.eligible(Vector2(1600,600),Vector2(1600,600)) and not CareerCompactHUD.eligible(v,Vector2(1024,576)))
	for i in MountainWorld.BIOMES.size():
		var title:="%02d / 06   %s"%[i+1,MountainWorld.BIOMES[i].name]
		var measured:=CareerCompactHUD.fitted_text(heading,title,27,284.,false)
		ck("actual stage title font bound, no truncation "+title,measured.fits and not measured.truncated and measured.font_px>=CareerCompactHUD.MIN_FONT_PX)
	for n in [0,509,1100,1000000000]:
		var measured:=CareerCompactHUD.fitted_text(heading,"%06d"%n,43,190.,false)
		ck("actual full score font bound, never truncate "+str(n),measured.fits and not measured.truncated)
	for line in ["STAGE CLEAR  •  509/1100 PTS  •  1/3 HITS","RUN COMPLETE  •  NEED 591 PTS + 2 HITS","OUT OF MAP  •  REST REQUIRED","STAGE CLEARED  •  +244 DISTANCE"]:
		var m:=CareerCompactHUD.fitted_text(normal,line,20,548.,false)
		ck("actual key stage/terminal text readable no ellipsis "+line,m.fits and not m.truncated and m.font_px>=14)
	for v_kilo:float in [.016,.042,.001,1.5,99999.]:
		for label_text:String in [ImpactReadout.energy(v_kilo,true),ImpactReadout.load(v_kilo,true)]:
			var m:=CareerCompactHUD.fitted_text(normal,label_text,14,178.,false)
			ck("actual adaptive J/N key metric fits, no ellipsis "+label_text,m.fits and not m.truncated and m.font_px>=14)
	var oversized:=CareerCompactHUD.fitted_text(normal,"secondary ".repeat(100),18,190.,true)
	ck("secondary-only long text supports bounded actual ellipsis",oversized.fits and oversized.truncated and oversized.font_px>=14)
	ck("default OFF and explicit negative always wins",not ExperimentalFeatures.requested(CareerCompactHUD.ID,PackedStringArray([]),false) and ExperimentalFeatures.requested(CareerCompactHUD.ID,PackedStringArray(["--career-compact-hud-review"]),false) and not ExperimentalFeatures.requested(CareerCompactHUD.ID,PackedStringArray(["--career-compact-hud-review","--no-career-compact-hud-review"]),false))
	ck("actual compact requires both existing mission and units features",not ExperimentalFeatures.effective_requested(CareerCompactHUD.ID,PackedStringArray(["--career-compact-hud-review"]),false) and ExperimentalFeatures.effective_requested(CareerCompactHUD.ID,PackedStringArray(["--career-compact-hud-review","--career-mission-readout-review","--career-impact-readout-review"]),false) and not ExperimentalFeatures.effective_requested(CareerCompactHUD.ID,PackedStringArray(["--career-compact-hud-review","--career-mission-readout-review","--career-impact-readout-review","--no-career-mission-readout-review"]),false))
	print("CAREER_COMPACT_HUD_POLICY_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
