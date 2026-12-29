extends SceneTree
## Material assembly only; no physical route, runtime draw or art claim.
var fails:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:=args.has("--expect-textured-impact-dust")
	var expect_scope:=args.has("--expect-scope")
	var expect_surface:=args.has("--expect-shared-surface")
	var expect_dependency_blocked:=args.has("--expect-dependency-blocked")
	var settings_ui:=root.get_node("PlayerSettings")
	if args.has("--seed-dust-saved-on") or args.has("--seed-dust-saved-off") or args.has("--seed-dust-saved-dependency-blocked"):
		var save_dust:=not args.has("--seed-dust-saved-off")
		check(settings_ui.set_experimental_value("impact_material_only",true),"actual UI sets dependency before new feature")
		check(settings_ui.set_experimental_value("impact_textured_dust",save_dust),"actual UI sets dust preference")
		check(settings_ui.set_experimental_value("surface_fx_textured",false),"actual UI keeps shared rolling off")
		if args.has("--seed-dust-saved-dependency-blocked"):
			check(settings_ui.set_experimental_value("impact_material_only",false),"actual UI disables dependency without clearing saved dust")
		check(settings_ui.experimental_persistence_snapshot().config_matches_preferences,"actual saved ConfigFile")
		print("DUST SAVED ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
		quit(1 if fails else 0);return
	var spec:=ExperimentalFeatures.find(&"impact_textured_dust")
	check(spec!=null and not spec.default_on,"registered separately, default OFF")
	check(ExperimentalFeatures.runtime_requested(&"impact_textured_dust")==expected,"actual startup effective requested, dependency and explicit negative")
	check(ExperimentalFeatures.runtime_requested(&"impact_material_only")==expect_scope and ImpactContactAtlas.scoped_impact_only_active()==expect_scope,"actual scope state independent")
	check(SurfaceParticleAtlas.enabled()==expect_surface,"actual shared rolling state independent")
	check(settings_ui.experimental_controls.has("impact_textured_dust") and settings_ui.experimental_controls["impact_textured_dust"].name=="Feature_impact_textured_dust","actual independent UI toggle")
	var status:Dictionary=settings_ui.experimental_snapshot()["impact_textured_dust"]
	check(bool(status.dependency_blocked)==expect_dependency_blocked and bool(status.runtime_effective)==expected,"actual typed UI dependency/active status")
	if args.has("--expect-saved-dust-on") or args.has("--expect-saved-dust-off"):
		var want:=args.has("--expect-saved-dust-on")
		var config:=ConfigFile.new();check(config.load("user://tirechaos-settings.cfg")==OK and config.get_value("experimental","impact_textured_dust",not want)==want and settings_ui.experimental_values["impact_textured_dust"]==want,"actual saved boolean survives restart/CLI")
		print("DUST SAVED RESTART ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	# Actual existing MountainWorld visual-height source, but deliberately no
	# scene build/target/rigid body: material setup and read-only parent query.
	var world:=MountainWorld.new();root.add_child(world)
	var xz:=Vector2(7.25,-2.5);var ground_y:float=world.surface_fx_height(xz.x,xz.y)
	check(is_finite(ground_y),"actual MountainWorld existing visual terrain-height read")
	var fx:=ImpactSpectacle.new();world.add_child(fx);fx.global_position=Vector3(xz.x,ground_y+.40,xz.y)
	var settings:=ImpactSpectacle.profile(47.,5.,false,.30,0)
	settings.energy_j=47.;settings.impulse_ns=0.;settings.actual_tire_radius_m=.30
	var witness:=fx.configure(Vector3(3.,.1,1.),0,settings)
	var dust:CPUParticles3D
	for child in fx.get_children():
		if child is CPUParticles3D and is_equal_approx(child.lifetime,1.10):dust=child
	check(is_instance_valid(dust),"actual material assembly found plume by lifetime, not position")
	if is_instance_valid(dust):
		var quad:=dust.mesh as QuadMesh
		var mat:=quad.material as ShaderMaterial if quad!=null else null
		var expected_path:="res://shaders/impact_textured_dust.gdshader" if expected else "res://shaders/impact_dust.gdshader"
		if expected and WebProfile.compatibility():expected_path="res://shaders/impact_textured_dust_web.gdshader"
		check(mat!=null and mat.shader.resource_path==expected_path,"actual bound dust resource exact")
		check(dust.amount==int(settings.dust) and is_equal_approx(dust.lifetime,1.10) and is_equal_approx(quad.size.x,float(settings.dust_quad_m)),"existing count/lifetime/base extent unchanged")
		if expected:
			var atlas:=mat.get_shader_parameter("particle_atlas") as Texture2D
			check(atlas!=null and atlas.resource_path==SurfaceParticleAtlas.SOURCE,"actual bound existing procedural atlas")
			check(dust.direction.y<.65 and dust.direction.x>.70 and dust.anim_offset_max>.99,"actual lower directional plume and source shape variation")
		else:check(is_equal_approx(dust.spread,75.) and is_equal_approx(dust.gravity.y,.35),"OFF original plume configuration")
	check(witness.has("textured_dust_presentation")==expected,"new visual metadata only under positive flag")
	check(is_instance_valid(fx.ring) and is_instance_valid(fx.ring_material),"existing timed air gesture retained")
	if expected and not "--legacy-impact-air-ring" in args:
		check(fx.textured_ground_gust and fx.ring_material.shader.resource_path.begins_with("res://shaders/impact_textured_dust"),"actual directional source-textured ground gust material")
		check(is_equal_approx(fx.gust_height_local,-.34) and absf(fx.ring.global_position.y-(ground_y+.06))<.0001,"actual ground gust aligns to parent visual surface, not target center")
		var prior_origin:=fx.global_position;fx._process(.10)
		check(fx.global_position==prior_origin and fx.ring.position.dot(fx.gust_direction)>.01 and fx.ring.scale.x<fx.ring.scale.y and absf(fx.ring.global_position.y-(ground_y+.06))<.0001,"actual decorative gust forward growth without moving source contact")
	else:
		check(not fx.textured_ground_gust and fx.ring_material.shader.resource_path.begins_with("res://shaders/impact_air_ring"),"original air material still bound")
		check(is_equal_approx(fx.ring.position.y,.12),"OFF or legacy ring keeps original target-center height")
		if args.has("--legacy-impact-air-ring"):check(fx.ring_material.shader.resource_path=="res://shaders/impact_air_ring_legacy.gdshader","explicit old air override remains exact even with textured dust")
	check(witness.has("type") and witness.has("actual_particle_count"),"existing chip presentation witness remains")
	# MountainWorld constructor creates two unparented containers before build.
	if is_instance_valid(world.targets) and world.targets.get_parent()==null:world.targets.free()
	if is_instance_valid(world.debris) and world.debris.get_parent()==null:world.debris.free()
	world.queue_free();await process_frame
	print("SOURCE MATERIAL ASSEMBLY ONLY: ",checks-fails,"/",checks," (not actual physics/draw)")
	quit(1 if fails else 0)
