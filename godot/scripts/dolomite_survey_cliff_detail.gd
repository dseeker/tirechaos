class_name DolomiteSurveyCliffDetail
extends RefCounted
## Original measured slope/height error decides visual tessellation only.
## Independent of tire trajectories, material/collision scoring or cameras.
const PATH:="res://assets/elevation/dolomite_survey_cliffs/"
static func allowed()->bool:
	return "--dolomite-survey-cliffs" in OS.get_cmdline_user_args() and ResourceLoader.exists(PATH+"schlern_source_normals.png") and FileAccess.file_exists(PATH+"schlern_visual_tiles.json")
static func tile_spacings()->Dictionary:
	var result:Dictionary={}
	if not allowed():return result
	var source=JSON.parse_string(FileAccess.get_file_as_string(PATH+"schlern_visual_tiles.json"))
	if not source is Dictionary or not source.get("tiles",[]) is Array:return result
	for row in source.tiles:
		var k:Array=row.key;var spacing:=int(row.spacing_m)
		if k.size()!=2 or not spacing in [2,4,8,16]:return {}
		var key:=Vector2i(k[0],k[1])
		if key.x<0 or key.x>=32 or key.y<0 or key.y>=32 or result.has(key):return {}
		result[key]=spacing
	return result if result.size()==1024 else {}
static func apply_sky_and_light(env:Environment,sun:DirectionalLight3D,desktop:bool)->void:
	# Actual clear-air sky scattering and matching single directional sun.
	# No photo direction mismatch. Sun angle is an authored clear-day choice,
	# not claimed exact reference photo date/time or location.
	var az:=deg_to_rad(118.0);var elevation:=deg_to_rad(40.0)
	var to_sun:=Vector3(sin(az)*cos(elevation),sin(elevation),-cos(az)*cos(elevation))
	sun.basis=Basis.looking_at(-to_sun,Vector3.UP)
	sun.light_temperature=5700.0;sun.light_intensity_lux=69000.0;sun.light_angular_distance=.53
	if desktop:
		var physical:=PhysicalSkyMaterial.new();physical.turbidity=1.6;physical.rayleigh_coefficient=2.1;physical.mie_coefficient=.005
		env.sky.sky_material=physical
	else:
		# Actual Compatibility native fixture showed PhysicalSky black in
		# this renderer. Valid runtime-native procedural sky fallback with
		# clear-day gradient and same directional sun, not a pasted photo.
		var clear:=ProceduralSkyMaterial.new()
		clear.sky_top_color=Color("#3d69b3");clear.sky_horizon_color=Color("#80a8da")
		clear.sky_curve=.28;clear.ground_horizon_color=Color("#80a8da");clear.ground_bottom_color=Color("#435f75");clear.ground_curve=.30
		clear.sun_angle_max=8.0;clear.sun_curve=.08
		env.sky.sky_material=clear
	env.fog_density=.000075;env.fog_light_energy=.42 if desktop else .26;env.fog_light_color=Color("#a6bbd1")
	env.fog_sky_affect=.015;env.fog_aerial_perspective=.13 if desktop else 0.0
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#b9cddd")
	env.ambient_light_energy=.35 if desktop else .18;env.ambient_light_sky_contribution=.08
	if not desktop:sun.light_color=Color("#f4f3f1");sun.light_energy=.76
	env.volumetric_fog_enabled=false
	# Actual measured cliff meshes cast their own terrain shadows. Cascade
	# near split60m remains suitable for tire; remaining split distances are
	# authored regional scale, not GPU performance certification.
	sun.directional_shadow_max_distance=6000.0
	sun.directional_shadow_split_1=.01;sun.directional_shadow_split_2=.06;sun.directional_shadow_split_3=.22
	sun.directional_shadow_fade_start=.92;sun.shadow_bias=.035;sun.shadow_normal_bias=.34
	if DolomiteSurveyPhotoLight.allowed():DolomiteSurveyPhotoLight.apply(env,sun,desktop)
