extends SceneTree
# Source-only focused selection and texture pool checks. The legal live Jolt
# rolling fixture still owns the actual physics, native images and art gate.
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS ",label)
	else:
		fails+=1
		push_error("FAIL "+label)
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var requested:=args.has("--expect-hybrid")
	var settings=root.get_node("PlayerSettings")
	if args.has("--seed-saved-false"):
		check(settings.set_experimental_value("surface_fx_textured",false),"actual UI setter saves false")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile persisted preference")
		print("ROLLING HYBRID SAVED FALSE BASE ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
		quit(0 if fails==0 else 1);return
	var saved_hash:=""
	if args.has("--expect-saved-false"):
		var config:=ConfigFile.new()
		check(config.load("user://tirechaos-settings.cfg")==OK and config.get_value("experimental","surface_fx_textured",true)==false and settings.experimental_values["surface_fx_textured"]==false,"actual restarted saved false preserved")
		saved_hash=FileAccess.get_sha256("user://tirechaos-settings.cfg")
	var fx:=TireTerrainFX.new()
	root.add_child(fx);fx.initialize(false);fx.build_rolling_dust()
	check(fx.rolling_fine_dust_hybrid==requested,"exact explicit hybrid selection")
	var dust:=fx.dust
	check(dust.mesh is QuadMesh and dust.mesh.size==Vector2(.44,.44),"unchanged released fine dust source quad")
	check(dust.amount==42 and is_equal_approx(dust.lifetime,.82) and is_equal_approx(dust.initial_velocity_min,.8) and is_equal_approx(dust.scale_amount_min,.5),"unchanged released fine dust capacity/life/velocity")
	check(fx.dust_material.shader.resource_path=="res://shaders/impact_dust.gdshader" and dust.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"unchanged released fine dust shader and shadow policy")
	if is_instance_valid(fx.surface_sprites):
		var s:RollingSurfaceParticles=fx.surface_sprites
		check(s.prefers_stock_fine_dust("GRASS")==requested and s.prefers_stock_fine_dust("DIRT")==requested,"only supported dry grass and soil hybrid roles")
		check(not s.prefers_stock_fine_dust("POWDER") and not s.prefers_stock_fine_dust("MUD") and not s.prefers_stock_fine_dust("BASALT"),"snow mud rock never use stock fine plume")
		var pres:Dictionary={"quad_m":.18,"alpha":.24}
		for i in 12:
			s.observe("GRASS",Vector3.ZERO,Vector3.UP,Vector3.FORWARD,15.,2.,3.,1.,.25,.04,2.,1./120.,pres)
		check(s.emitted[0]==0 if requested else s.emitted[0]>0,"dry source atlas dust births suppressed only if hybrid")
		check(s.emitted[1]>0 and s.emitted[2]>0,"actual alpha blade/grain source budget retained")
		check(s.hybrid_dry_contacts==12 if requested else s.hybrid_dry_contacts==0,"dry source call counter")
		s.note_water_contact(true,1./120.)
		check(not s.prefers_stock_fine_dust("GRASS"),"actual wet contact disables hybrid plume")
		var old:=s.emitted[0];var mud:=s.emitted[3]
		for i in 32:
			s.observe("GRASS",Vector3.ZERO,Vector3.UP,Vector3.FORWARD,15.,2.,3.,1.,.25,.04,2.,1./120.,pres)
		check(s.emitted[0]>old and s.emitted[3]>mud,"wet source cloud and mud retained")
		var total:=s.emitted.duplicate()
		s.no_contact()
		check(s.emitted==total,"no new particles without positive source contact")
		fx.reset_run()
		check(s.hybrid_dry_contacts==0 and s.emitted==PackedInt32Array([0,0,0,0,0,0]),"hybrid witnesses reset per run")
	else:
		check(not requested,"no hybrid without surface-texture dependency")
	fx.queue_free()
	if not saved_hash.is_empty():check(FileAccess.get_sha256("user://tirechaos-settings.cfg")==saved_hash,"hybrid flag leaves actual saved bytes unchanged")
	print("ROLLING HYBRID SOURCE ",checks-fails,"/",checks)
	quit(0 if fails==0 else 1)
