extends SceneTree
# Source logic only, synthetic prescribed contact inputs. Not actual solver,
# native raster or real terrain. Genuine natural legal route separate.
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func step(s:RollingSurfaceParticles,kind:String)->void:
	s.observe(kind,Vector3(1.,.04,2.),Vector3.UP,Vector3.RIGHT,12.,1.2,3.,1.,.2075,.055,.36,1./120.,{"quad_m":.18,"alpha":.24},true)
	s._process(1./120.)
func run()->void:
	var requested:=SurfaceParticleAtlas.rolling_granular_spray_requested()
	var expected:=OS.get_cmdline_user_args().has("--expect-granular-spray")
	check(requested==expected,"actual positive/negative/hybrid source dependency request")
	var baseline:=RollingSurfaceParticles.new();root.add_child(baseline);baseline.configure(false,false,true,false)
	var spray:=RollingSurfaceParticles.new();root.add_child(spray);spray.configure(false,false,true,requested)
	for i in 120:
		step(baseline,"GRASS");step(spray,"GRASS")
	var b:=baseline.snapshot();var a:=spray.snapshot()
	check(b.emitted_dust==0 and a.emitted_dust==0,"released original stock plume not duplicated by textured atlas")
	check(baseline.rng.state==spray.rng.state,"independent supplemental RNG leaves actual base RNG stream exact")
	check(b.caps==a.caps and a.physical_colliders==0 and a.visual_only,"existing exact pool caps and visual only")
	if requested:
		check(a.granular_spray and a.actual_supplemental_grass>0 and a.actual_supplemental_soil>0,"actual extra granular source samples emitted from prescribed positive dry contact")
		check(a.emitted_grass_blades-b.emitted_grass_blades==a.actual_supplemental_grass and a.emitted_dry_grains-b.emitted_dry_grains==a.actual_supplemental_soil,"actual source base dry emission plus independent supplemental counts exactly")
	else:check(a==b,"actual no-supplement source snapshot exact baseline")
	var before:Dictionary=spray.snapshot()
	for i in 20:
		baseline.no_contact();spray.no_contact();baseline._process(1./120.);spray._process(1./120.)
	var after:Dictionary=spray.snapshot()
	check(before.emitted_grass_blades==after.emitted_grass_blades and before.emitted_dry_grains==after.emitted_dry_grains and spray.supplement_budgets==PackedFloat32Array([0.,0.]),"no prescribed new source particles or retained fractional budget in unsupported gap")
	var wet_before_b:=baseline.snapshot();var wet_before_a:=spray.snapshot()
	baseline.note_water_contact(true,1./120.);spray.note_water_contact(true,1./120.)
	for i in 90:
		step(baseline,"MUD");step(spray,"MUD")
	var wet_b:=baseline.snapshot();var wet_a:=spray.snapshot()
	check(wet_b.emitted_wet_mud>wet_before_b.emitted_wet_mud and wet_b.emitted_wet_mud-wet_before_b.emitted_wet_mud==wet_a.emitted_wet_mud-wet_before_a.emitted_wet_mud and baseline.rng.state==spray.rng.state,"actual wet source base emission and RNG unchanged")
	if requested:check(wet_a.actual_supplemental_grass==after.actual_supplemental_grass and wet_a.actual_supplemental_soil==after.actual_supplemental_soil,"no optional granular supplemental emission in wet source")
	for i in 90:
		step(baseline,"POWDER");step(spray,"POWDER")
	var snow_b:=baseline.snapshot();var snow_a:=spray.snapshot()
	check(snow_b.emitted_legacy_snow_powder>0 and snow_b.emitted_legacy_snow_powder==snow_a.emitted_legacy_snow_powder and snow_b.emitted_legacy_snow_grain==snow_a.emitted_legacy_snow_grain and baseline.rng.state==spray.rng.state,"actual snow source unchanged")
	var granular:=SurfaceParticleAtlas.quad(SurfaceParticleAtlas.GRASS_BLADE,false,1.,.07,requested).material as ShaderMaterial
	check(granular.shader.resource_path==("res://shaders/surface_contact_granular_particle.gdshader" if requested else "res://shaders/surface_contact_particle.gdshader"),"actual source shader distinct only under explicit optional dry granular request")
	check((granular.get_shader_parameter("particle_atlas") as Texture2D).resource_path=="res://assets/surface_fx/contact_atlas.png","actual same licensed source atlas")
	var web:=SurfaceParticleAtlas.quad(SurfaceParticleAtlas.GRASS_BLADE,true,1.,.07,requested).material as ShaderMaterial
	var wet:=SurfaceParticleAtlas.quad(SurfaceParticleAtlas.WET_MUD,false,1.,.07,requested).material as ShaderMaterial
	check(web.shader.resource_path=="res://shaders/surface_contact_particle_web.gdshader" and wet.shader.resource_path=="res://shaders/surface_contact_particle.gdshader","old actual Web and wet shader source bound")
	print("GRANULAR SOURCE LOGIC ",JSON.stringify({"checks":checks,"fails":fails,"requested":requested,"baseline":b,"spray":a,"actual_physical_claim":false,"actual_native_claim":false}))
	baseline.free();spray.free();quit(0 if fails==0 else 1)
