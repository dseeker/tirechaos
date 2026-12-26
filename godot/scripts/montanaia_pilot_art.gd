class_name MontanaiaPilotArt
extends RefCounted
## Georegistered optical material + original licensed project PBR scan sets.
const ROOT:=MontanaiaPilotField.ROOT
const SHADER=preload("res://shaders/montanaia_pilot.gdshader")
const SCANS:={"scree":"rock_ground_02","cliff":"marble_cliff_03","meadow":"leafy_grass"}
static func make_material(profile:MontanaiaPilotTerrain)->ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=SHADER
	m.set_shader_parameter("source_origin",profile.field.origin)
	var launch:Array=profile.field.manifest.launch_absolute_e_n
	m.set_shader_parameter("detail_origin",Vector2(306160.0-float(launch[0])-12.0,float(launch[1])-5141234.0))
	m.set_shader_parameter("geo_palette",load(ROOT+"montanaia-material-palette.jpg"))
	m.set_shader_parameter("geo_mask",load(ROOT+"montanaia-material-mask.png"))
	m.set_shader_parameter("geo_detail",load(ROOT+"montanaia-near-detail.png"))
	for role in SCANS:
		for channel in ["albedo","normal","roughness"]:
			m.set_shader_parameter(role+"_"+("rough" if channel=="roughness" else channel),load("res://assets/terrain/%s_%s.jpg"%[SCANS[role],channel]))
	return m
