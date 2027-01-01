class_name IrishStarterCartonArt
extends RefCounted
## Pure visual shell for existing low cartons and their six true fragments.
## All points remain inside original 3mm panel extents. No shape/body,
## mass/inertia, pose, impulse, scoring or placement writes.
const SHADER=preload("res://shaders/irish_starter_carton_art.gdshader")
const COLOR_MAP=preload("res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg")
const NORMAL_MAP=preload("res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg")
const ROUGH_MAP=preload("res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg")
const INK_PATH:="res://assets/carton_source/irish_folded_produce_ink.svg"
# Imported raster is optional and must not be resolved during a clean editor
# autoload compilation, before Godot has imported a newly tracked SVG.
static var _ink_map:Texture2D
static func ink_map()->Texture2D:
	if _ink_map==null:_ink_map=load(INK_PATH) as Texture2D
	return _ink_map
const HANDLING_MAP=preload("res://assets/carton_source/original_produce_ink.svg")
const PANEL_THICKNESS:=.003
const SOURCE_METRES_PER_TILE:=.38
const FLUTE_PITCH_M:=.0058
static func material(seed:int,tape:bool=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=SHADER
	mat.set_shader_parameter("paper_color",COLOR_MAP);mat.set_shader_parameter("paper_normal",NORMAL_MAP);mat.set_shader_parameter("paper_roughness",ROUGH_MAP)
	mat.set_shader_parameter("produce_ink",ink_map());mat.set_shader_parameter("handling_ink",HANDLING_MAP)
	mat.set_shader_parameter("source_offset",Vector2(float(posmod(seed,137))/137.,float(posmod(floori(float(seed)/137.),113))/113.))
	mat.set_shader_parameter("variant",posmod(seed,4));mat.set_shader_parameter("pattern_seed",posmod(seed,997))
	mat.set_shader_parameter("tile_metres",SOURCE_METRES_PER_TILE);mat.set_shader_parameter("flute_pitch_m",FLUTE_PITCH_M);mat.set_shader_parameter("tape",tape)
	return mat
static func thin_axis(size:Vector3)->int:
	var axis:=0
	if size.y<size[axis]:axis=1
	if size.z<size[axis]:axis=2
	return axis
static func _perimeter(half:Vector2,seed:int,released:bool,tape:bool)->Array[Vector2]:
	# Convex-looking chamfered cut edges; released fragments have small
	# in-envelope torn fibre nicks. Exact mid-side extrema are retained.
	var bevel:=minf(.0012 if not tape else .0003,minf(half.x,half.y)*.08)
	var nick:=minf(.0017,minf(half.x,half.y)*.12) if released and not tape else 0.
	var shift:=float(posmod(seed,7)-3)*.035
	return [
		Vector2(-half.x+bevel,-half.y),Vector2(-half.x*.52,-half.y),
		Vector2(half.x*shift,-half.y+nick),Vector2(half.x*.58,-half.y),Vector2(half.x-bevel,-half.y),
		Vector2(half.x,-half.y+bevel),Vector2(half.x,0.),Vector2(half.x-nick,half.y*.55),Vector2(half.x,half.y-bevel),
		Vector2(half.x-bevel,half.y),Vector2(half.x*.43,half.y),Vector2(-half.x*shift,half.y-nick),Vector2(-half.x*.57,half.y),Vector2(-half.x+bevel,half.y),
		Vector2(-half.x,half.y-bevel),Vector2(-half.x,0.),Vector2(-half.x+nick,-half.y*.48),Vector2(-half.x,-half.y+bevel)
	]
static func _vec(u:Vector3,v:Vector3,n:Vector3,p:Vector2,depth:float)->Vector3:
	return u*p.x+v*p.y+n*depth
static func _uv(p:Vector2,half:Vector2)->Vector2:
	return Vector2((p.x+half.x)/(half.x*2.),(half.y-p.y)/(half.y*2.))
static func _vertex(st:SurfaceTool,p:Vector3,normal:Vector3,uv:Vector2,metric:Vector2,color:Color)->void:
	st.set_normal(normal);st.set_uv(uv);st.set_uv2(metric);st.set_color(color);st.add_vertex(p)
static func _face_vertex(st:SurfaceTool,p:Vector2,half:Vector2,u:Vector3,v:Vector3,n:Vector3,depth:float,sign_value:float,color:Color)->void:
	_vertex(st,_vec(u,v,n,p,depth),n*sign_value,_uv(p,half),p+half,color)
static func mesh(size:Vector3,source_offset:Vector3,seed:int,released:bool=false,tape:bool=false)->ArrayMesh:
	var axis:=thin_axis(size);var ua:=(axis+1)%3;var va:=(axis+2)%3
	var u:=Vector3.ZERO;u[ua]=1.
	var v:=Vector3.ZERO;v[va]=1.
	var n:=Vector3.ZERO;n[axis]=1.
	var half:=Vector2(size[ua],size[va])*.5;var depth:=size[axis]*.5
	var perimeter:=_perimeter(half,seed+axis*37+(13 if source_offset[axis]>0. else 0),released,tape)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_value:float in [-1.,1.]:
		var outside:=source_offset[axis]*sign_value>0.
		# Use original outward panel offset for both attached and released
		# board; inside retains plain kraft rather than duplicate logos.
		var color:=Color(1. if outside else .04,0.,1. if axis==1 else (.25 if axis==0 else .75),1. if released else 0.)
		if tape:color=Color(0.,0.,1.,0.)
		for i in perimeter.size():
			var a:=perimeter[i];var b:=perimeter[(i+1)%perimeter.size()]
			_face_vertex(st,Vector2.ZERO,half,u,v,n,depth*sign_value,sign_value,color)
			# Godot outward front faces clockwise. Vertex normals explicit.
			_face_vertex(st,b if sign_value>0. else a,half,u,v,n,depth*sign_value,sign_value,color)
			_face_vertex(st,a if sign_value>0. else b,half,u,v,n,depth*sign_value,sign_value,color)
	var run:=0.
	for i in perimeter.size():
		var a:=perimeter[i];var b:=perimeter[(i+1)%perimeter.size()];var delta:=b-a
		var length:=delta.length()
		var outward:Vector3=(u*delta.y-v*delta.x).normalized()
		var color:=Color(0.,1.,0.,1. if released else 0.)
		var p0:=_vec(u,v,n,a,depth);var p1:=_vec(u,v,n,b,depth);var p2:=_vec(u,v,n,b,-depth);var p3:=_vec(u,v,n,a,-depth)
		var uv:Array[Vector2]=[Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]
		var metric:Array[Vector2]=[Vector2(run,0.),Vector2(run+length,0.),Vector2(run+length,size[axis]),Vector2(run,size[axis])]
		var points:Array[Vector3]=[p0,p1,p2,p3]
		for index in [0,1,2,0,2,3]:
			_vertex(st,points[index],outward,uv[index],metric[index],color)
		run+=length
	st.generate_tangents()
	return st.commit()
