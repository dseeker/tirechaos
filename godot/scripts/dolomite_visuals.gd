class_name DolomiteVisuals
extends RefCounted
## Stage-local daylight and real scan shader. No gameplay or terrain edits.
const SHADER=preload("res://shaders/dolomite_landscape.gdshader")
const SCANS={"scree":"rock_ground_02","cliff":"marble_cliff_03","meadow":"leafy_grass"}
static func allowed()->bool:return "--baseline-dolomite-visuals" not in OS.get_cmdline_user_args()
static func physical()->bool:
	return not WebProfile.compatibility() and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
static func material(region:bool,surveyed:=false)->ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=SHADER
	var whole:=surveyed and DolomiteSurveyWallMaterial.wants_whole()
	var wall:=surveyed and DolomiteSurveyWallMaterial.wants_wall()
	# Only the explicit desktop survey material variant uses added sampler
	# arrays. Original fictional stages and browser keep previous shader.
	if whole or wall:
		var variant:=load(DolomiteSurveyWallMaterial.SHADER) as Shader
		if variant!=null:
			m.shader=variant
			m.set_shader_parameter("survey_whole_ortho",whole)
			m.set_shader_parameter("survey_mapped_plateau_turf",whole and DolomiteMappedPlateau.allowed())
			if whole:
				m.set_shader_parameter("survey_whole_detail",load(DolomiteSurveyWallMaterial.WHOLE+"schlern_playable_ortho_125cm_detail_luma.png"))
				m.set_shader_parameter("survey_whole_rgb",load(DolomiteSurveyWallMaterial.WHOLE+"schlern_playable_ortho_125cm.jpg"))
			var bound:=wall and DolomiteSurveyWallMaterial.bind_wall(m)
			m.set_shader_parameter("survey_directional_strata",bound)
			m.set_shader_parameter("survey_stochastic_wall_projection",bound and "--dolomite-survey-stochastic-wall-projection" in OS.get_cmdline_user_args())
		else:whole=false;wall=false
	m.set_shader_parameter("regional_scale",region)
	m.set_shader_parameter("alpine_art",region and (surveyed or "--dolomite-alpine-art" in OS.get_cmdline_user_args() or WorldPreviewProfile.enabled("--dolomite-strata")))
	m.set_shader_parameter("survey_terrain",surveyed)
	m.set_shader_parameter("survey_datum_m",900.0 if surveyed else 0.0)
	var actual_art:=surveyed and DolomiteSurveyArt.allowed()
	m.set_shader_parameter("survey_art",actual_art)
	var cliffs:=surveyed and DolomiteSurveyCliffDetail.allowed()
	m.set_shader_parameter("survey_cliffs",cliffs)
	m.set_shader_parameter("survey_facet_normals",cliffs and not OS.has_feature("web") and DolomiteCliffFacetPilot.allowed())
	m.set_shader_parameter("survey_fractures",cliffs and "--dolomite-survey-fractures" in OS.get_cmdline_user_args())
	var native_ortho:=surveyed and "--dolomite-survey-native-ortho" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://assets/elevation/dolomite_survey_native_ortho/schlern_ortho_petz_20cm_detail_luma.png") and ResourceLoader.exists("res://assets/elevation/dolomite_survey_native_ortho/schlern_ortho_santner_20cm_detail_luma.png")
	m.set_shader_parameter("survey_native_ortho",native_ortho)
	if native_ortho:
		m.set_shader_parameter("survey_petz_detail",load("res://assets/elevation/dolomite_survey_native_ortho/schlern_ortho_petz_20cm_detail_luma.png"))
		m.set_shader_parameter("survey_santner_detail",load("res://assets/elevation/dolomite_survey_native_ortho/schlern_ortho_santner_20cm_detail_luma.png"))
	if cliffs:m.set_shader_parameter("survey_source_normals",load(DolomiteSurveyCliffDetail.PATH+"schlern_source_normals.png"))
	if actual_art:
		m.set_shader_parameter("survey_macro",load(DolomiteSurveyArt.PATH+"schlern_macro.jpg"))
		m.set_shader_parameter("survey_habitat",load(DolomiteSurveyArt.PATH+"schlern_habitat.png"))
	m.set_shader_parameter("strata_art",region and (surveyed or WorldPreviewProfile.enabled("--dolomite-strata")))
	for role in SCANS:
		for channel in ["albedo","normal","roughness"]:
			m.set_shader_parameter(role+"_"+("rough" if channel=="roughness" else channel),load("res://assets/terrain/%s_%s.jpg"%[SCANS[role],channel]))
	return m
# Same angular projection correction as the independently verified Irish
# horizon: preserve real photo directions above the tangent horizon, use a
# neutral groundward atmospheric gradient rather than smeared cloud pixels.
static func horizon_material(panorama:Texture2D)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/dolomite_regional_sky.gdshader")
	m.set_shader_parameter("panorama",panorama)
	return m
static func far_plane(profile:RegionalTerrainScale)->float:
	if DolomiteGeographicHorizon.active(profile):return DolomiteGeographicHorizon.FAR_PLANE
	return (profile.dimensions()+Vector2.ONE*ScenicTerrainApron.EXTRA_M).length()+180.0

static func daylight(env:Environment,sun:DirectionalLight3D,camera:CameraAttributesPhysical,region:bool,detailed:bool,surveyed:=false)->void:
	# Existing 2K CC0 Kloppenheim HDRI has measured solar peak 216deg /58.7deg.
	# Unity of light and photo; avoid artificial yellow or snow-white exposure.
	var desktop:=physical()
	sun.light_temperature=5800.0;sun.light_intensity_lux=56000.0;sun.light_angular_distance=1.0
	env.ambient_light_energy=.76 if desktop else .30
	env.background_intensity=11000.0 if desktop else 1.0
	env.background_energy_multiplier=1.0 if desktop else .84
	env.tonemap_mode=Environment.TONE_MAPPER_AGX if desktop else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.0
	if desktop:
		camera.exposure_aperture=8.0;camera.exposure_shutter_speed=400.0;camera.exposure_sensitivity=100.0
	else:
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#bac5cb");env.ambient_light_sky_contribution=.10
		sun.light_color=Color("#f4f3ef");sun.light_energy=.72
	env.fog_enabled=true;env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
	env.fog_density=.00034 if region else .00095
	env.fog_light_color=Color("#9faebb") if desktop else Color("#596c7a")
	env.fog_light_energy=.70 if desktop else .53
	env.fog_sky_affect=.035;env.fog_height_density=0.0
	env.fog_aerial_perspective=.36 if desktop else 0.0;env.fog_sun_scatter=.045 if desktop else 0.0
	env.volumetric_fog_enabled=desktop and detailed
	env.volumetric_fog_density=.00012;env.volumetric_fog_length=260.0;env.volumetric_fog_albedo=Color("#aebac4")
	env.glow_enabled=desktop and detailed;env.glow_intensity=.12;env.glow_bloom=.012
	if region and (surveyed or WorldPreviewProfile.enabled("--dolomite-strata")):
		# Actual extended apron now covers the tangent horizon; use mild
		# altitude-consistent aerial perspective rather than a dark wall.
		env.fog_density=.00039
		env.fog_light_color=Color("#a1b1bf") if desktop else Color("#8b9da7")
		env.fog_light_energy=.62 if desktop else .53
	if surveyed and DolomiteSurveyArt.allowed():
		env.fog_density=.00018
		env.fog_light_color=Color("#a4b5c3") if desktop else Color("#778d9e")
		env.fog_light_energy=.55 if desktop else .40
		env.ambient_light_energy=.70 if desktop else .36
		env.fog_aerial_perspective=.23 if desktop else 0.0
	if surveyed and DolomiteSurveyCliffDetail.allowed():DolomiteSurveyCliffDetail.apply_sky_and_light(env,sun,desktop)
	# Optional true distant geography needs clear-day visibility at 20–40km.
	if surveyed and DolomiteGeographicHorizon.allowed() and DolomiteGeographicHorizon.ensure():env.fog_density=minf(env.fog_density,.000055)

# Mathematical CPU mirror for full-map sample coverage, not pixel-exact GPU
# readback (shader float precision and actual LOD interpolated normals differ).
static func _fract(v:float)->float:return v-floorf(v)
static func _hash(p:Vector2)->float:return _fract(sin(p.dot(Vector2(127.1,311.7)))*43758.5453)
static func _noise(p:Vector2)->float:
	var i:=p.floor();var f:=p-i;f=f*f*(Vector2(3.0,3.0)-f*2.0)
	return lerpf(lerpf(_hash(i),_hash(i+Vector2.RIGHT),f.x),lerpf(_hash(i+Vector2.DOWN),_hash(i+Vector2.ONE),f.x),f.y)
static func weights_at(position:Vector3,normal:Vector3,region:bool)->Vector3:
	var p:=Vector2(position.x,position.z);var slope:=1.0-absf(normal.y)
	var field:=_noise(p*.009)*.60+_noise(p*.026+Vector2(8.7,12.4))*.40
	var grain:=_noise(p*.12)*.64+_noise(p*.32+Vector2(1.9,6.1))*.36
	var macro:=_noise(p*.0018+Vector2(10.1,4.7))*.55+_noise(p*.0065)*.45
	var lowland:=1.0-smoothstep(220.0,720.0,position.y) if region else 1.0-smoothstep(15.0,60.0,position.y)
	var cliff:=smoothstep(.075,.29,slope+.15*(field-.5))
	cliff=maxf(cliff,smoothstep(.68,.89,field+macro*.18)*(.42+.40*(1.0-lowland)))
	var meadow:=smoothstep(.38,.73,field*.75+grain*.25)*(1.0-smoothstep(.035,.22,slope))*lerpf(.12,.93,lowland)*(1.0-cliff)
	return Vector3((1.0-cliff)*(1.0-meadow),cliff*(1.0-meadow),meadow)
