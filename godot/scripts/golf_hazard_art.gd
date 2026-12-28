class_name GolfHazardArt
extends RefCounted
## Golf visual-only course dressing. Preserves exact original physics.
const FLAG:="--golf-course-hazards-review"
const NEGATIVE:="--no-golf-course-hazards-review"
const SAND=preload("res://shaders/golf_bunker.gdshader")
const EDGE_TURF=preload("res://shaders/golf_hazard_fairway.gdshader")
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('golf-course-hazards-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-golf-course-hazards-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)

static func bunker(parent:Node3D,center:Vector3,height:Callable,stage:int,radius:=1.25)->void:
	# Actual trigger radius unchanged. Visual bowl lip is 4cm above actual
	# surface at most; do not lower or curve the physical course.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 12:
		var r0:=radius*float(row)/12.0;var r1:=radius*float(row+1)/12.0
		for col in 64:
			var a:=TAU*float(col)/64.0;var b:=TAU*float(col+1)/64.0
			var pa:=Vector2(cos(a),sin(a));var pb:=Vector2(cos(b),sin(b))
			for p in [pa*r0,pa*r1,pb*r1,pa*r0,pb*r1,pb*r0]:
				var r:float=p.length()/radius;var x:float=center.x+p.x;var z:float=center.z+p.y
				var lip:=.009+.030*exp(-pow((r-.88)/.14,2.0))
				st.set_uv(p/radius);st.set_normal(Vector3(float(height.call(x-.06,z))-float(height.call(x+.06,z)),.12,float(height.call(x,z-.06))-float(height.call(x,z+.06))).normalized())
				st.add_vertex(Vector3(x,float(height.call(x,z))+lip,z))
	st.generate_tangents();var mi:=MeshInstance3D.new();mi.name="GolfBunkerVisual";mi.mesh=st.commit();mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new();mat.shader=SAND;mat.set_shader_parameter("soil_normal",load("res://assets/terrain/damp_field_normal.jpg"));mat.set_shader_parameter("soil_roughness",load("res://assets/terrain/damp_field_roughness.jpg"));mat.set_shader_parameter("variant",float(stage)*.73+center.x*.11);mi.material_override=mat
	mi.set_meta("trigger_center",center);mi.set_meta("trigger_radius",radius);parent.add_child(mi)

static func dress_box(body:Node3D,ramp:bool)->void:
	# Keep the original box mesh and exact matching box shape. Material
	# PBR detail makes an intentional practice obstacle, not blue/yellow toys.
	var mi:MeshInstance3D=body.get_child(0)
	var mat:=StandardMaterial3D.new()
	var prefix:="res://assets/industrial/reference_raw_pine" if ramp else "res://assets/terrain/alpine_architecture/stone"
	mat.albedo_texture=load(prefix+"_albedo.jpg");mat.albedo_color=Color("#a38c64") if ramp else Color("#9eaab0")
	mat.normal_enabled=true;mat.normal_texture=load(prefix+"_normal.jpg");mat.normal_scale=.78 if ramp else 1.0;mat.roughness_texture=load(prefix+"_roughness.jpg");mat.roughness=1.0;mat.metallic=0.0
	mat.uv1_scale=Vector3(1.0,1.0,1.0);mi.material_override=mat;mi.set_meta("golf_course_hazard_visual",true);mi.set_meta("ramp_visual",ramp)

static func edge_blend(mat:ShaderMaterial,stage:int,rect:Rect2)->void:
	# Preserve the independent country-club shader byte-for-byte; only
	# active follow-on switches to the edge-aware variant.
	var params:Dictionary={}
	for key in ["scan_color","scan_normal","scan_rough","tint","far_color","tile_m","stripe_width_m","stripe_angle","mow_strength","normal_strength"]:params[key]=mat.get_shader_parameter(key)
	mat.shader=EDGE_TURF
	for key in params:mat.set_shader_parameter(key,params[key])
	var t:=GolfCountryClub.theme(stage);var scan:String=GolfCountryClub.ROUGH_SCAN[t];var prefix:="res://assets/terrain/"+scan
	mat.set_shader_parameter("edge_blend_enabled",true);mat.set_shader_parameter("course_rect",Vector4(rect.position.x,rect.position.y,rect.end.x,rect.end.y))
	mat.set_shader_parameter("edge_scan_color",load(prefix+"_albedo.jpg"));mat.set_shader_parameter("edge_scan_normal",load(prefix+"_normal.jpg"));mat.set_shader_parameter("edge_scan_rough",load(prefix+"_roughness.jpg"))
	var tint:=[Color("#73875e"),Color("#9a8d63"),Color("#6e836d")];var far:=[Color("#374936"),Color("#4b4935"),Color("#32443a")]
	mat.set_shader_parameter("edge_tint",tint[t]);mat.set_shader_parameter("edge_far",far[t])
