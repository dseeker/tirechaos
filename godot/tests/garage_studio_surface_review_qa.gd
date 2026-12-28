extends SceneTree
const Studio=preload("res://scripts/career_garage_studio.gd")
const Review=preload("res://scripts/garage_studio_surface_review.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const BASE="res://shaders/career_tire_preview.gdshader"
const REVIEW="res://shaders/career_tire_studio_surface_review.gdshader"
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=3)->void:
	for i in n:await process_frame
func uniform_names(mat:ShaderMaterial)->PackedStringArray:
	var names:=PackedStringArray()
	for line in mat.shader.code.split("\n"):
		if line.begins_with("uniform "):
			var words:=line.split(" ",false)
			names.append(String(words[2]).split(":")[0].split("=")[0].trim_suffix(";"))
	return names
func identity(value:Variant)->Variant:
	if value is Texture2D:
		if not value.resource_path.is_empty():return value.resource_path
		var im:Image=value.get_image()
		return var_to_bytes(im.get_data()).hex_encode().sha256_text() if im else "empty runtime texture"
	return str(value)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var legacy:bool="--tire-source-art-baseline" in args or "--tire-source-art-v1" in args
	var active:=Review.effective(args,RenderingServer.get_current_rendering_method(),OS.has_feature("web"),not legacy)
	check(not Review.requested(PackedStringArray()) and not Review.requested(PackedStringArray([Review.POSITIVE,Review.NEGATIVE])),"default off and explicit negative")
	check(not Review.effective(PackedStringArray([Review.POSITIVE]),"gl_compatibility",false,true) and not Review.effective(PackedStringArray([Review.POSITIVE]),"forward_plus",true,true) and not Review.effective(PackedStringArray([Review.POSITIVE]),"forward_plus",false,false),"unsupported renderer/Web/legacy source off")
	var studio:=Studio.new();root.add_child(studio);studio.size=Vector2(960,540);studio.auto_orbit=false;await frames(6)
	for spec in Art.references():
		var id:String=spec.id
		for variant in [0,1,2]:
			studio.display_tire(id,variant,variant);await frames()
			var live:=Runtime.livery_material(spec,variant)
			var shown:=studio.model.material_override as ShaderMaterial
			check(live.shader.resource_path==BASE and shown.shader.resource_path==(REVIEW if active else BASE),"studio-only shader selection, gameplay material unchanged "+id+" "+str(variant))
			var names:=uniform_names(live)
			check(names==uniform_names(shown) and names.size()>=30,"same shader uniforms and default interface")
			var mismatches:Array=[]
			for n in names:
				if identity(live.get_shader_parameter(n))!=identity(shown.get_shader_parameter(n)):mismatches.append(n)
			check(mismatches.is_empty(),"actual texture/value/independent livery overrides equal "+str(mismatches))
			check(studio.camera.position==Studio.HUMAN_EYE and studio.camera.fov==Studio.HUMAN_FOV and studio.model.scale==Vector3.ONE,"default fixed eye exact")
			if studio.has_method("set_detail_view") and "--garage-detail-view-review" in args:
				check(studio.call("set_detail_view",true) and studio.camera.position!=Studio.HUMAN_EYE and studio.camera.fov==Studio.HUMAN_FOV and studio.model.scale==Vector3.ONE,"explicit Detail retains lens and real mesh scale")
				check(studio.call("set_detail_view",false) and studio.camera.position==Studio.HUMAN_EYE,"True Scale restored exactly")
	print("STUDIO SURFACE QA %d assertions, %d failures; active=%s"%[checks,fails,active]);quit(1 if fails else 0)
