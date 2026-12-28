class_name CartonSurfaceArt
extends RefCounted
## Optional visual-only source-cardboard art. The six closed panels still
## have exactly the original extents, offsets and 3 mm thickness. No bodies,
## collision shapes, shell mass, inertia or release impulses are created.
const SHADER=preload("res://shaders/carton_source_surface.gdshader")
const COLOR_MAP=preload("res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg")
const NORMAL_MAP=preload("res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg")
const ROUGH_MAP=preload("res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg")
const PRINT_MAP=preload("res://assets/carton_source/original_produce_ink.svg")
static func enabled()->bool:return ExperimentalFeatures.runtime_requested(&"real_carton_material")
static func material(seed:int,tape:=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=SHADER
	mat.set_shader_parameter("paper_color",COLOR_MAP);mat.set_shader_parameter("paper_normal",NORMAL_MAP);mat.set_shader_parameter("paper_roughness",ROUGH_MAP);mat.set_shader_parameter("print_ink",PRINT_MAP)
	mat.set_shader_parameter("source_offset",Vector2(float(posmod(seed,137))/137.,float(posmod(floori(float(seed)/137.),113))/113.))
	mat.set_shader_parameter("tape",tape)
	mat.set_shader_parameter("ink_variant",float(posmod(seed,4)))
	return mat

static func mesh(size:Vector3,offset:Vector3,tape:=false)->ArrayMesh:
	# The exact original box envelope, with per-face UV at a calibrated
	# physical scale. Source file does not specify actual meter dimensions;
	# .38 m per tile is art calibration to plausible exposed fluting pitch.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half:=size*.5
	var thin:=0
	if size.y<size[thin]:thin=1
	if size.z<size[thin]:thin=2
	for axis in 3:
		for sign_value:float in [-1.,1.]:
			var normal:=Vector3.ZERO;normal[axis]=sign_value
			var u_axis:=(axis+1)%3;var v_axis:=(axis+2)%3
			var u:=Vector3.ZERO;u[u_axis]=1.
			var v:=Vector3.ZERO;v[v_axis]=sign_value
			var center:=normal*half[axis]
			var edge:=axis!=thin
			# The actual outside of each board panel receives muted print.
			# On released fragments the prior panel material remains, with no
			# change to transform/shape and plausible ink on the broad face.
			var print_face:=0. if tape or edge else (1. if offset.length_squared()<.000001 or normal.dot(offset)>0. else .20)
			var points:Array[Vector3]=[center-u*half[u_axis]-v*half[v_axis],center+u*half[u_axis]-v*half[v_axis],center+u*half[u_axis]+v*half[v_axis],center-u*half[u_axis]+v*half[v_axis]]
			var uv:Array[Vector2]=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
			# Godot front faces use clockwise winding. Outward normal
			# and tangents retained; physically equivalent exact 36 vertices.
			for i in [0,2,1,0,3,2]:
				st.set_normal(normal)
				st.set_uv(uv[i])
				st.set_uv2(uv[i]*Vector2(size[u_axis],size[v_axis])/.38)
				st.set_color(Color(print_face,1. if edge else 0.,1.,1.))
				st.add_vertex(points[i])
	st.generate_tangents()
	return st.commit()
