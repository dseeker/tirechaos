extends SceneTree
const Settings=preload("res://scripts/player_settings.gd")
var checks:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func run() -> void:
	var settings:=root.get_node_or_null("PlayerSettings")
	check(settings!=null,"persistent settings autoload exists")
	if settings==null: quit(1);return
	check(settings.values==settings.DEFAULTS,"new isolated profile has default values")
	check(not settings.panel.visible and not paused,"menu is initially invisible and gameplay unpaused")
	var probe:=SubViewport.new();root.add_child(probe)
	for i in 3:
		var optional:=Settings.compatibility_quality(i,true,true)
		check(is_equal_approx(optional.scale,[.60,.70,.80][i]) and optional.msaa==(Viewport.MSAA_2X if i==2 else Viewport.MSAA_DISABLED),"optional Web request only High 2× and original scale %d"%i)
		Settings.apply_compatibility_viewport(probe,i,true)
		check(is_equal_approx(probe.scaling_3d_scale,[.60,.70,.80][i]) and probe.msaa_3d==Viewport.MSAA_DISABLED and not probe.use_taa,"Web budget tier %d distinct, at most 80 percent and no MSAA/TAA"%i)
		Settings.apply_compatibility_viewport(probe,i,false)
		check(is_equal_approx(probe.scaling_3d_scale,[.60,.80,1.0][i]) and probe.msaa_3d==i and not probe.use_taa,"native Compatibility tier %d applies scale and real supported MSAA policy"%i)
	probe.queue_free()

	var event:=InputEventKey.new()
	event.keycode=KEY_F12
	event.pressed=true
	settings._input(event)
	check(paused and settings.panel.visible,"F12 opens settings and pauses game")
	check(settings.set_value("master",0.5),"master volume saves")
	check(absf(AudioServer.get_bus_volume_db(0)-linear_to_db(0.5))<0.01,"actual master bus volume")
	var impact:=AudioServer.get_bus_index("Impact")
	var rolling:=AudioServer.get_bus_index("Rolling")
	var ambience:=AudioServer.get_bus_index("Ambience")
	check(impact>0 and rolling>0 and ambience>0 and impact!=rolling and rolling!=ambience,"independent engine sound buses")
	settings.set_value("impact",0.0)
	check(AudioServer.is_bus_mute(impact) and not AudioServer.is_bus_mute(rolling),"impact mute independent of rolling")
	settings.set_value("rolling",0.2)
	check(absf(AudioServer.get_bus_volume_db(rolling)-linear_to_db(0.2))<0.01,"rolling mix updates engine bus")
	settings.set_value("ambience",0.4)
	check(absf(AudioServer.get_bus_volume_db(ambience)-linear_to_db(0.4))<0.01,"ambient mix updates engine bus")
	settings.set_value("quality",1)
	settings.set_value("lens_strength",0.25)
	settings.set_value("reduce_motion",true)
	check(settings.values["quality"]==1 and settings.values["reduce_motion"]==true and settings.values["lens_strength"]==0.25,"cinematic comfort and render profile values")
	settings.values.clear()
	settings.load_settings()
	check(settings.values["master"]==0.5 and settings.values["impact"]==0.0 and settings.values["quality"]==1,"saved choices reload from disk")
	check(settings.values["reduce_motion"]==true and settings.values["lens_strength"]==0.25,"lens and motion choices persist")
	var config:=ConfigFile.new()
	config.set_value("format","version",1)
	config.set_value("settings","master",-50.0)
	config.set_value("settings","quality",100)
	config.set_value("settings","lens_strength","bad")
	config.set_value("settings","reduce_motion",13)
	config.save(settings.SAVE_PATH)
	settings.load_settings()
	check(settings.values["master"]==0.0 and settings.values["quality"]==settings.max_quality_index(),"corrupt numeric values clamped")
	check(settings.values["lens_strength"]==1.0 and settings.values["reduce_motion"]==false,"invalid data types reset safely")
	settings.restore_defaults()
	check(settings.values==settings.DEFAULTS and not AudioServer.is_bus_mute(impact),"restoring defaults updates all audio buses")
	check(float(settings.controls["master"].value)==1.0,"reset syncs displayed slider")
	event.keycode=KEY_ESCAPE
	settings._input(event)
	check(not paused and not settings.panel.visible,"Escape closes menu and resumes previous pause state")
	paused=true
	settings.toggle_menu()
	settings.toggle_menu()
	check(paused,"closing settings preserves pre-existing pause")
	paused=false
	var foley:=DescentAudio.new()
	root.add_child(foley)
	await process_frame
	check(foley.roll.bus=="Rolling" and foley.wind.bus=="Ambience" and foley.ambience.bus=="Ambience","actual shared Foley uses independent mix")
	check(foley.voices[0].bus=="Impact","spatial impact voices use effect bus")
	foley.queue_free()
	await process_frame
	print("PLAYER SETTINGS QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
