extends RefCounted
## Pure visual-only candidate binding. No access to height or run state.
const FLAG:="--kilauea-lava-surface"
const NATIVE_SHADER:="res://shaders/mountain.gdshader"
static func configure(material:ShaderMaterial,survey:bool,requested:bool)->bool:
	if material.shader.resource_path!=NATIVE_SHADER:return false
	var enabled:=survey and requested and not WebProfile.compatibility()
	material.set_shader_parameter("kilauea_lava_surface",enabled)
	return enabled
