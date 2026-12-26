extends SceneTree
# Actual production lighting entry points for all seven Trials and Creator,
# with no arena build, gameplay launch, rendering, or real profile write.
# Run once without flag and once with --standalone-daylight-lighting.
const Lighting=preload("res://scripts/standalone_mode_lighting.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func close(a:float,b:float)->bool:return absf(a-b)<maxf(.0000001,absf(b)*.00001)
func azimuth(v:Vector3)->float:return fposmod(rad_to_deg(atan2(v.x,-v.z)),360.0)
func elevation(v:Vector3)->float:return rad_to_deg(asin(clampf(v.y,-1.0,1.0)))
func run()->void:
	var requested:bool=Lighting.FLAG in OS.get_cmdline_user_args()
	print("STANDALONE LIGHTING SOURCE CANDIDATE ",requested)
	check(Lighting.active(),"native physical source fixture enabled")
	check(Lighting.allowed("forward_plus",false,true),"physical Forward+ budget allowed")
	check(not Lighting.allowed("gl_compatibility",false,true),"native Compatibility untouched")
	check(not Lighting.allowed("forward_plus",true,true),"Web untouched")
	check(not Lighting.allowed("forward_plus",false,false),"nonphysical desktop untouched")
	_measure_source()
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	for kind in Lighting.ALL_MODES:
		var actor:Node3D
		if kind in ["bowling","curling"]:
			actor=TireTrials.new()
			actor.mode=TireTrials.Mode.BOWLING if kind=="bowling" else TireTrials.Mode.CURLING
			actor._setup_lights()
		elif kind=="creator":
			actor=ChaosCreator.new();actor._setup_light()
		else:
			actor=AdvancedTireTrials.new()
			var enum_names:Array=AdvancedTireTrials.Mode.keys()
			actor.mode=enum_names.find(kind.to_upper())
			actor._setup_lights()
		var en:WorldEnvironment;var sun:DirectionalLight3D
		for child in actor.get_children():
			if child is WorldEnvironment:en=child
			if child is DirectionalLight3D:sun=child
		check(actor.get_child_count()==2 and en!=null and sun!=null,kind+" invokes real source lighting only, no arena nodes")
		if en==null or sun==null:actor.free();continue
		var housing:=Node3D.new();root.add_child(housing)
		actor.remove_child(en);actor.remove_child(sun)
		housing.add_child(en);housing.add_child(sun)
		var env:=en.environment;var camera:CameraAttributesPhysical=en.camera_attributes
		check(en.is_in_group(Lighting.ENV_GROUP) and en.get_meta(Lighting.MODE_META)==kind,kind+" actual per-mode lighting resource registration")
		var indoor:bool=kind in ["bowling","curling"]
		var is_creator:bool=kind=="creator"
		var outdoor_course:bool=kind in ["derby","golf","speed"]
		var authored:Dictionary=en.get_meta(Lighting.AUTHORED_META)
		check(authored=={"ssao":true,"ssil":not is_creator,"volumetric_fog":false,"glow":indoor},kind+" High retains exactly its authored native effects")
		check(DesktopVisualQuality.outdoor_effects(env)==authored,kind+" initial actual effect flags")
		check(close(camera.exposure_aperture,5.6 if indoor else 8.0) and close(camera.exposure_shutter_speed,200.0 if indoor else (500.0 if is_creator else 400.0)) and close(camera.exposure_sensitivity,200.0 if indoor else 100.0),kind+" existing physical camera unchanged")
		var expected_lux:=5000.0 if indoor else (80000.0 if is_creator else (45000.0 if outdoor_course else 70000.0))
		check(close(sun.light_intensity_lux,expected_lux) and close(env.background_intensity,30000.0) and (indoor or close(env.background_energy_multiplier,.65 if is_creator else .58)),kind+" authored illumination unchanged")
		var before:=parameters(en,sun)
		var real_direction:=sun.basis.z.normalized()
		if indoor:
			check(env.sky==null and not en.get_meta(Lighting.SOURCE_ALIGNED_META),kind+" indoor lighting deliberately never aligns to outdoor HDR")
		elif requested:
			check(en.get_meta(Lighting.SOURCE_ALIGNED_META) and real_direction.dot(Lighting.source_direction())>.999999,kind+" actual directional basis exactly matches photographed sun")
			var material:ShaderMaterial=env.sky.sky_material
			check(material.shader==(Lighting.COURSE_SKY if outdoor_course else Lighting.FILTERED_SKY) and material.get_shader_parameter("panorama").resource_path==Lighting.SOURCE_SKY,kind+" actual HDR cubemap limiting with existing course horizon preserved")
		else:
			check(not en.get_meta(Lighting.SOURCE_ALIGNED_META) and absf(azimuth(real_direction)-(305.0 if is_creator else 310.0))<.01 and absf(elevation(real_direction)-(44.0 if is_creator else 42.0))<.01,kind+" measured authored baseline direction remains untouched")
			check(real_direction.dot(Lighting.source_direction())<.65,kind+" baseline direction confirms meaningful HDR mismatch")
			check(env.sky.sky_material is ShaderMaterial if outdoor_course else env.sky.sky_material is PanoramaSkyMaterial,kind+" authored baseline sky material retained")
		check(sun.is_in_group(DesktopVisualQuality.SUN_GROUP)==requested,kind+" responsive shadow candidate never changes unrequested baseline")
		var authored_range:=45.0 if indoor else (120.0 if is_creator else 110.0)
		if requested:check(close(float(sun.get_meta(DesktopVisualQuality.STANDALONE_SHADOW_META)),authored_range),kind+" exact authored arena shadow cap")
		for tier in [0,1,2,3,0,2]:
			settings.set_value("quality",tier,false)
			var active:=DesktopVisualQuality.outdoor_effects(env)
			check(active=={"ssao":authored.ssao and tier>=1,"ssil":authored.ssil and tier>=2,"volumetric_fog":false,"glow":authored.glow},kind+" live tier "+str(tier)+" genuine authored-effect budget")
			check(parameters(en,sun)==before,kind+" live tier "+str(tier)+" authored camera, sky and light energy invariant")
			if requested:
				var bound:=minf(authored_range,float(DesktopVisualQuality.profile(tier).shadow_distance))
				check(close(sun.directional_shadow_max_distance,bound) and sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_blend_splits and not sun.shadow_contact_shadows_allow,kind+" tier "+str(tier)+" bounded blended shadow maps")
			else:check(close(sun.directional_shadow_max_distance,authored_range),kind+" tier "+str(tier)+" no candidate shadow change")
		if requested:
			settings.set_value("contact_shadows",true,false);check(sun.shadow_contact_shadows_allow,kind+" explicit High contact option")
			settings.set_value("quality",0,false);check(not sun.shadow_contact_shadows_allow,kind+" Performance suppresses contact pass")
			settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
		var report:Dictionary=root.get_node("GPUCapture").report()
		check(report.has("standalone_lighting") and report.standalone_lighting.mode==kind and report.standalone_lighting.active==authored and report.standalone_lighting.candidate==requested,kind+" F7 reads actual standalone resources")
		print("ACTUAL STANDALONE LIGHT ",JSON.stringify(Lighting.report(en)))
		housing.free();actor.free()
	# Reject a future mode with an unfamiliar sky instead of applying this
	# one measured source's angle to a different texture.
	var en:=WorldEnvironment.new();en.environment=Environment.new();en.environment.sky=Sky.new()
	var unrelated:=PanoramaSkyMaterial.new();unrelated.panorama=GradientTexture2D.new();en.environment.sky.sky_material=unrelated
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-42,-130,0);var original:=sun.basis
	check(not Lighting.align_photometric_sun(en,sun,"speed") and sun.basis==original and en.environment.sky.sky_material==unrelated,"unmatched future sky source guarded")
	en.free();sun.free()
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false)
	print("STANDALONE LIGHTING QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)

func parameters(en:WorldEnvironment,sun:DirectionalLight3D)->Dictionary:
	var e:=en.environment;var cam:CameraAttributesPhysical=en.camera_attributes
	return {"sky":e.sky,"sky_material":e.sky.sky_material if is_instance_valid(e.sky) else null,"sky_intensity":e.background_intensity,"sky_energy":e.background_energy_multiplier,"ambient":e.ambient_light_energy,"ambient_sky":e.ambient_light_sky_contribution,"tone":e.tonemap_mode,"tone_exposure":e.tonemap_exposure,"fog":e.fog_density,"glow_intensity":e.glow_intensity,"aperture":cam.exposure_aperture,"shutter":cam.exposure_shutter_speed,"iso":cam.exposure_sensitivity,"sun_lux":sun.light_intensity_lux,"sun_temperature":sun.light_temperature,"sun_angle":sun.light_angular_distance,"sun_direction":sun.basis}

func _measure_source()->void:
	var im:=Image.new();var err:=im.load(ProjectSettings.globalize_path(Lighting.SOURCE_SKY))
	check(err==OK,"actual packaged Table Mountain HDR decodes")
	if err!=OK:return
	var w:=im.get_width();var h:=im.get_height()
	var energy:=0.0;var capped:=0.0;var total_weight:=0.0;var peak:=0.0;var coord:=Vector2i.ZERO;var clipped:=0
	for y in range(h/2):
		var weight:=sin(PI*(float(y)+.5)/h)
		for x in range(w):
			var c:=im.get_pixel(x,y);var m:=maxf(c.r,maxf(c.g,c.b));var lum:=c.r*.2126+c.g*.7152+c.b*.0722
			var attenuation:=minf(1.0,2.8/maxf(m,.001))
			energy+=lum*weight;capped+=lum*attenuation*weight;total_weight+=weight
			if attenuation<1.0:clipped+=1
			if m>peak:peak=m;coord=Vector2i(x,y)
	var uv:=(Vector2(coord)+Vector2(.5,.5))/Vector2(w,h)
	var az:=uv.x*360.0;var el:=90.0-uv.y*180.0
	var removed:=1.0-capped/energy
	check(w==1024 and h==512 and peak>60000.0,"actual RGBE source retains high-range photographed sun")
	check(absf(az-Lighting.SOURCE_AZIMUTH_DEG)<.001 and absf(el-Lighting.SOURCE_ELEVATION_DEG)<.001,"candidate direction is actual brightest source texel")
	check(removed>.65 and removed<.75 and clipped<1024,"cubemap-only solar limit removes source integral overfill")
	print("ACTUAL TABLE MOUNTAIN HDR ",JSON.stringify({"image_size":[w,h],"peak":peak,"azimuth_deg":az,"elevation_deg":el,"upper_texels":w*h/2,"clipped_texels":clipped,"weighted_mean_raw":energy/total_weight,"weighted_mean_capped":capped/total_weight,"removed_fraction":removed}))
