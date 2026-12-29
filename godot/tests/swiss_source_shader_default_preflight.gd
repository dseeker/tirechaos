extends SceneTree
## Actual native no-game preflight using exact source sky shader. Scratch
## panorama is a tiny solid texture solely to trigger the shader's own
## compilation, no lighting/art/gameplay or original resource modification.
const SKY_SHA:="0a8d482fdbe31b2f47c529e4b0489221a3cf2d2075846223231932736ceb0586"
var out:=""
var selected:=-1
func _initialize()->void:call_deferred("run")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--selected-cpu-index="):selected=a.trim_prefix("--selected-cpu-index=").to_int()
	if out.is_empty() or selected<0 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":quit(2);return
	var shader:Shader=load("res://shaders/outdoor_sky.gdshader")
	if shader==null or FileAccess.get_sha256(shader.resource_path)!=SKY_SHA:quit(3);return
	var scratch:=ShaderMaterial.new();scratch.shader=shader
	var picture:=Image.create(2,2,false,Image.FORMAT_RGBAF);picture.fill(Color(.5,.5,.5,1.0));scratch.set_shader_parameter(&"panorama",ImageTexture.create_from_image(picture))
	var sky:=Sky.new();sky.sky_material=scratch
	var env:=Environment.new();env.background_mode=Environment.BG_SKY;env.sky=sky
	var node:=WorldEnvironment.new();node.environment=env;root.add_child(node)
	var camera:=Camera3D.new();root.add_child(camera);camera.make_current()
	for i in 8:await RenderingServer.frame_post_draw
	var actual_override:Variant=scratch.get_shader_parameter(&"diffuse_ceiling")
	var actual_default:Variant=RenderingServer.shader_get_parameter_default(shader.get_rid(),&"diffuse_ceiling")
	var actual_effective:Variant=actual_override if actual_override!=null else actual_default
	scratch.set_shader_parameter(&"diffuse_ceiling",1.25)
	var explicit_override:Variant=scratch.get_shader_parameter(&"diffuse_ceiling")
	var default_after_override:Variant=RenderingServer.shader_get_parameter_default(shader.get_rid(),&"diffuse_ceiling")
	var good:bool=typeof(actual_default)==TYPE_FLOAT and absf(actual_default-2.8)<1e-6 and typeof(actual_effective)==TYPE_FLOAT and absf(actual_effective-2.8)<1e-6 and typeof(explicit_override)==TYPE_FLOAT and explicit_override==1.25 and default_after_override==actual_default
	var q={"actual_no_game_tiny_native":true,"engine":Engine.get_version_info().string,"source_sha":SKY_SHA,"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":selected,"actual_override":actual_override,"actual_shader_default":actual_default,"actual_shader_default_type":typeof(actual_default),"actual_effective":actual_effective,"explicit_scratch_override":explicit_override,"default_after_scratch_override":default_after_override,"actual_typed_source_default_pass":good}
	DirAccess.make_dir_recursive_absolute(out)
	var f:=FileAccess.open(out.path_join("preflight.json"),FileAccess.WRITE);if f==null:quit(5);return
	f.store_string(JSON.stringify(q,"",true,true)+"\n");f.close()
	print(JSON.stringify(q));quit(0 if good else 1)
