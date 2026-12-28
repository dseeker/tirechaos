class_name StandaloneModeLighting
extends RefCounted
## Desktop-only real environment budget for independent Trials and Creator.
## Photometric sun/HDR alignment is an explicit native before/after candidate;
## no gameplay geometry, shadow casters, collision, scoring or Web changes.
const ENV_GROUP:="desktop_standalone_mode_environment"
const MODE_META:="standalone_lighting_mode"
const AUTHORED_META:="standalone_lighting_authored_effects"
const CANDIDATE_META:="standalone_lighting_candidate"
const SOURCE_ALIGNED_META:="standalone_lighting_hdr_aligned"
const FLAG:="--standalone-daylight-lighting"
const SOURCE_SKY:="res://assets/skies/table_mountain_1_puresky.hdr"
const SOURCE_AZIMUTH_DEG:=229.39453125
const SOURCE_ELEVATION_DEG:=12.83203125
const HDR_MODES:=["derby","ring","golf","artist","speed","creator"]
const ALL_MODES:=["bowling","curling","derby","ring","golf","artist","speed","creator"]
const FILTERED_SKY:=preload("res://shaders/outdoor_sky.gdshader")
const COURSE_SKY:=preload("res://shaders/trials_sky.gdshader")

static func allowed(renderer:String,web:bool,physical:bool)->bool:
	return renderer=="forward_plus" and not web and physical

static func active()->bool:
	var renderer:="forward_plus" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	return allowed(renderer,OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))

static func source_direction()->Vector3:
	var az:=deg_to_rad(SOURCE_AZIMUTH_DEG);var el:=deg_to_rad(SOURCE_ELEVATION_DEG)
	return Vector3(sin(az)*cos(el),sin(el),-cos(az)*cos(el)).normalized()

static func _source_photo(material:Material)->Texture2D:
	if material is PanoramaSkyMaterial:return material.panorama
	if material is ShaderMaterial and material.shader in [FILTERED_SKY,COURSE_SKY]:return material.get_shader_parameter("panorama") as Texture2D
	return null

static func align_photometric_sun(en:WorldEnvironment,sun:DirectionalLight3D,mode:String)->bool:
	if mode not in HDR_MODES or en.environment==null:return false
	var env:=en.environment
	if env.sky==null:return false
	var original:Material=env.sky.sky_material
	var photo:=_source_photo(original)
	# Literal source identity guards future scene-specific image changes:
	# never align to the wrong photographed sun.
	if photo==null or photo.resource_path!=SOURCE_SKY:return false
	if original is PanoramaSkyMaterial:
		# Raw RGBE includes a very bright visible solar disk. The already
		# authored outdoor shader removes only the excess cubemap energy
		# so the directional light is not added to the same diffuse sun twice.
		var calibrated:=ShaderMaterial.new()
		calibrated.shader=FILTERED_SKY
		calibrated.set_shader_parameter("panorama",photo)
		env.sky.sky_material=calibrated
	# The Speed/Derby/Golf outdoor horizon shader already applies the same
	# cubemap-only solar limit; preserve that material identity and parameters.
	# Camera EV, authored absolute illuminance, tinted daylight, sky intensity
	# and energy are intentionally unchanged: RGBE values are relative, not
	# measured local solar lux. Direction is derived from the actual source.
	sun.basis=Basis.looking_at(-source_direction(),Vector3.UP)
	return true

static func install(owner:Node,en:WorldEnvironment,sun:DirectionalLight3D,mode:String)->bool:
	if not active() or mode not in ALL_MODES:return false
	var env:=en.environment
	if env==null or not en.camera_attributes is CameraAttributesPhysical:return false
	if not en.has_meta(AUTHORED_META):
		en.set_meta(MODE_META,mode)
		en.set_meta(AUTHORED_META,DesktopVisualQuality.outdoor_effects(env))
		var candidate:=ExperimentalFeatures.runtime_requested(&"standalone_daylight")
		en.set_meta(CANDIDATE_META,candidate)
		var aligned:=align_photometric_sun(en,sun,mode) if candidate else false
		en.set_meta(SOURCE_ALIGNED_META,aligned)
		# Only the explicit candidate retunes shadow reach: the ordinary
		# preset/atlas/cascades with each mode's original range as a hard cap.
		# Keep native baseline shadow state identical when no flag is requested.
		if candidate and (aligned or mode not in HDR_MODES):
			sun.set_meta(DesktopVisualQuality.STANDALONE_SHADOW_META,sun.directional_shadow_max_distance)
			sun.add_to_group(DesktopVisualQuality.SUN_GROUP)
	en.add_to_group(ENV_GROUP)
	var settings:=owner.get_node_or_null("/root/PlayerSettings") if owner.is_inside_tree() else null
	var index:int=int(settings.values.get("quality",2)) if is_instance_valid(settings) else 2
	var contact:bool=bool(settings.values.get("contact_shadows",false)) if is_instance_valid(settings) else false
	apply_budget(en,index)
	if sun.has_meta(DesktopVisualQuality.STANDALONE_SHADOW_META):DesktopVisualQuality.apply_sun(sun,index,contact)
	return true

static func apply_budget(en:WorldEnvironment,index:int)->void:
	if not en.has_meta(AUTHORED_META) or en.environment==null:return
	var tier:=clampi(index,0,3)
	var authored:Dictionary=en.get_meta(AUTHORED_META)
	var env:=en.environment
	env.ssao_enabled=bool(authored.ssao) and tier>=1
	env.ssil_enabled=bool(authored.ssil) and tier>=2
	env.volumetric_fog_enabled=bool(authored.volumetric_fog) and tier>=2
	# Bowling and Curling's neon lane accents are part of the arena identity;
	# preserve their authored glow even on Performance. An unauthored effect
	# is never turned on. No color/lighting strength or gameplay state changes.
	env.glow_enabled=bool(authored.glow)

static func report(en:WorldEnvironment)->Dictionary:
	var env:=en.environment
	var sky_material:Material=env.sky.sky_material if is_instance_valid(env.sky) else null
	var row:={"mode":str(en.get_meta(MODE_META,"")),"candidate":bool(en.get_meta(CANDIDATE_META,false)),"hdr_aligned":bool(en.get_meta(SOURCE_ALIGNED_META,false)),
		"authored":en.get_meta(AUTHORED_META,{}),"active":DesktopVisualQuality.outdoor_effects(env),"sky_intensity":env.background_intensity,"sky_energy":env.background_energy_multiplier,
		"sky_shader":sky_material.shader.resource_path if sky_material is ShaderMaterial else ""}
	var owner:=en.get_parent()
	if is_instance_valid(owner):
		for child in owner.get_children():
			if child is DirectionalLight3D:
				var v:Vector3=child.basis.z.normalized()
				row["sun_azimuth_deg"]=fposmod(rad_to_deg(atan2(v.x,-v.z)),360.0)
				row["sun_elevation_deg"]=rad_to_deg(asin(clampf(v.y,-1.0,1.0)))
				row["sun_lux"]=child.light_intensity_lux
				row["shadow_distance_m"]=child.directional_shadow_max_distance
				break
	return row
