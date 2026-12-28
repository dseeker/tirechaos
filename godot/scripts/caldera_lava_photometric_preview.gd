extends RefCounted
## Independent native material-only thermal radiance calibration. No source
## geometry, physics, heat/tire/score, smoke or environmental light changes.
const FLAG:="--review-caldera-thermal-photometry"
const NEGATIVE:="--no-review-caldera-thermal-photometry"
const NATIVE_SHADER:="res://shaders/mountain.gdshader"
const LUMA:=Vector3(.2126,.7152,.0722)
# Planck spectral radiance integrated against official CIE V(lambda),
# 360–830nm, 1nm, 683 lm/W, graybody emissivity 0.85 (assumption).
# Derived numeric calibration, not measured Caldera magma temperature.
const KNOTS:PackedFloat64Array=[372.836157318,761.236287066,1478.521379729,2745.687987127,4896.751154592,8419.213706723]
static func policy(args:PackedStringArray,authored:bool,base_radiance:bool,native:bool,physical:bool)->bool:
	return authored and base_radiance and native and physical and FLAG in args and NEGATIVE not in args and "--no-caldera-lava-ropy" not in args and "--no-caldera-lava-ropy-radiance" not in args and "--no-caldera-lava-art-refined" not in args and "--caldera-lava-geometry" not in args and "--caldera-lava-reservoir" not in args
static func active(profile:RegionalTerrainScale)->bool:
	var native:=not OS.has_feature("web") and not WebProfile.compatibility() and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="forward_plus")
	return policy(OS.get_cmdline_user_args(),profile is CalderaErodedRegion,CalderaLavaArt.radiance(profile),native,bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))
static func bind(mat:ShaderMaterial,profile:RegionalTerrainScale)->bool:
	if mat==null or mat.shader==null or mat.shader.resource_path!=NATIVE_SHADER:return false
	var enabled:=active(profile) and bool(mat.get_shader_parameter("caldera_lava_refined")) and bool(mat.get_shader_parameter("caldera_lava_ropy")) and bool(mat.get_shader_parameter("caldera_lava_radiance"))
	mat.set_shader_parameter("caldera_lava_photometry",enabled);return enabled
static func luminance(temp_c:float)->float:
	var u:=clampf((temp_c-1000.)/50.,0.,5.);var i:=mini(floori(u),4);var f:=u-float(i)
	return exp(lerpf(log(KNOTS[i]),log(KNOTS[i+1]),f))
# CPU mirror uses the exact former liquid-skin advection/noise/hue. Only
# intensity becomes bounded photometric luminance; same coverage and phase.
static func emission(p:Vector2,sdf:float,clock:float,footprint:float,field:Vector4)->Vector3:
	if sdf>=0.0 or field.x<=0.0:return Vector3.ZERO
	var q:=CalderaLavaArt.advected(p,clock*1.65);var uv:=CalderaLavaArt.flow_chart(p,q)
	var coarse:=CalderaLavaArt._noise(uv/Vector2(1.7,.58)+Vector2(16.1,72.4))
	var warp:=(CalderaLavaArt._noise(uv/Vector2(2.8,.93)+Vector2(41.8,13.3))-.5)*.49
	var fine:=CalderaLavaArt._noise(Vector2(uv.x/.64,(uv.y+warp)/.19)+Vector2(29.3,9.7))
	fine=lerpf(fine,.5,smoothstep(.07,.38,footprint))
	var skin:=smoothstep(.21,.72,.56*coarse+.44*fine)
	var temp:=clampf(field.y+(.5-coarse)*.19+(fine-.5)*.11,0.,1.)
	var intensity:=clampf((.31+.28*temp)*lerpf(.53,1.08,skin),0.,.62)
	var hue:=Vector3(1.,.075,.008).lerp(Vector3(1.,.38,.043),smoothstep(.42,.93,temp))
	var y:=luminance(1000.+250.*temp)*(intensity/.62)*clampf(field.x,0.,1.)
	return hue*(y/maxf(dot_luma(hue),.00001))
static func dot_luma(v:Vector3)->float:return v.dot(LUMA)
