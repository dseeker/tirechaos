extends RefCounted
## Individual photographed ambientCG Foliage008 leaf strips. New curved
## geometry follows measured source alpha silhouette widths; not a 3D scan.
const SOURCE="res://assets/swiss_last_light_live_blades/"
const PIN="res://assets/swiss_last_light/road/live_blades_source_pinned.json"
const VARIANTS:=4
const NEAR_BLADES:=10
const FAR_BLADES:=5
var manifest:Dictionary={}
var strips:Array=[]
var near:Array[Mesh]=[]
var far:Array[Mesh]=[]
var source_material:ShaderMaterial
func configure()->bool:
	var doc:Variant=JSON.parse_string(FileAccess.get_file_as_string(PIN))
	if not doc is Dictionary or str(doc.get("source_zip_sha256",""))!="19ec8ed8e1c383e91a3ff3750fd709b53d77721c0234346ec8c32b1a3186d859":return false
	var staged:Variant=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"sward-manifest.json"))
	if not staged is Dictionary or staged.get("source_rgba_pixels_sha256","")!=doc.get("source_rgba_pixels_sha256","") or staged.get("strips",[])!=doc.get("strips",[]):return false
	manifest=doc;strips=doc.get("strips",[])
	if strips.size()!=7:return false
	source_material=ShaderMaterial.new();source_material.shader=preload("res://shaders/swiss_last_light_road_live_blades.gdshader")
	for pair in [["blade_color","sward_rgba.png"],["blade_normal","sward_normal.png"],["blade_roughness","sward_rough.png"],["blade_scattering","sward_scattering.png"]]:
		var tex:=load(SOURCE+str(pair[1])) as Texture2D
		if tex==null or tex.get_width()!=1024 or tex.get_height()!=1024:return false
		source_material.set_shader_parameter(str(pair[0]),tex)
	for i in VARIANTS:
		near.append(_make_variant(81017+i,NEAR_BLADES));far.append(_make_variant(81017+i,FAR_BLADES))
	return near.size()==VARIANTS and far.size()==VARIANTS
func _make_variant(seed:int,blade_count:int)->Mesh:
	var rng:=RandomNumberGenerator.new();rng.seed=seed
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in blade_count:
		var src:Dictionary=strips[rng.randi_range(0,strips.size()-1)]
		var slices:Array=src.sections_uv
		# Source physical 4.5-5.7cm live blade samples. Authored tuft length
		# scaling and curved silhouette explicitly modeled, original width
		# ratio preserved rather than thin twig meshes or artificial texture.
		var scale:=rng.randf_range(1.35,2.1)
		var length_m:=float(src.actual_length_m)*scale
		var angle:=rng.randf_range(0.,TAU);var outward:=Vector3(cos(angle),0.,sin(angle));var across:=Vector3(-outward.z,0.,outward.x)
		var root:=outward*rng.randf_range(.006,.041);var fold:=rng.randf_range(.21,.72);var side_scale:=rng.randf_range(.88,1.20)
		var points:=PackedVector3Array();var coords:=PackedVector2Array()
		for i in slices.size():
			var t:=float(i)/float(slices.size()-1);var uv:Array=slices[i]
			var center:=root+Vector3.UP*(length_m*(t-.26*t*t))+outward*(length_m*fold*t*t)
			var w:=float(uv[2]-uv[1])*.06*scale*side_scale
			points.append(center-across*w*.5);points.append(center+across*w*.5)
			coords.append(Vector2(float(uv[0]),float(uv[1])));coords.append(Vector2(float(uv[0]),float(uv[2])))
		for i in range(slices.size()-1):
			var k:=i*2
			for idx in [k,k+2,k+1,k+1,k+2,k+3]:
				st.set_uv(coords[idx]);st.add_vertex(points[idx])
	st.generate_normals();st.generate_tangents();var mesh:=st.commit();mesh.surface_set_material(0,source_material);return mesh
