class_name IrishRegionalHorizon
extends RefCounted
## The licensed pure-sky source has a deliberately mirrored/smeared lower
## hemisphere for lighting capture. A real downhill camera must not reveal it
## as a vertical cloud wall. Preserve the photographed upper hemisphere.
const FLAG:="--regional-horizon-art"
static func active(profile:RegionalTerrainScale)->bool:
	return profile!=null and profile.stage==0 and (profile is IrishMappedTerrain or WorldPreviewProfile.enabled(FLAG) or IrishDingleWideVista.active(profile))
static func far_plane(profile:RegionalTerrainScale)->float:
	# Maximum vector from any legal playable location to any corner of its
	# real visual-only apron, plus safe camera elevation/offset margin.
	if IrishDingleWideVista.active(profile):return (Vector2.ONE*8192.0+Vector2(1280.0,480.0)).length()+180.0
	if ScenicTerrainApron.dingle_layered_active(profile):return (profile.dimensions()+Vector2.ONE*IrishDingleLayeredUplands.EXTRA_M).length()+180.0
	return (profile.dimensions()+Vector2.ONE*ScenicTerrainApron.EXTRA_M).length()+180.0
static func material(panorama:Texture2D)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/irish_regional_sky.gdshader")
	m.set_shader_parameter("panorama",panorama)
	return m
