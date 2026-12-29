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
	var expected:=bool("--expect-textured-impact-dust" in args)
	var spec:=ExperimentalFeatures.find(&"impact_textured_dust")
	check(spec!=null and not spec.default_on,"registered separately, default OFF")
	check(ExperimentalFeatures.runtime_requested(&"impact_textured_dust")==expected,"actual startup effective requested, dependency and explicit negative")
	var world:=Node3D.new();root.add_child(world)
	var fx:=ImpactSpectacle.new();world.add_child(fx)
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
	else:check(not fx.textured_ground_gust and fx.ring_material.shader.resource_path.begins_with("res://shaders/impact_air_ring"),"original air material still bound")
	check(witness.has("type") and witness.has("actual_particle_count"),"existing chip presentation witness remains")
	world.queue_free();await process_frame
	print("SOURCE MATERIAL ASSEMBLY ONLY: ",checks-fails,"/",checks," (not actual physics/draw)")
	quit(1 if fails else 0)
