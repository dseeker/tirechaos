class_name DolomiteObliqueAnalogue
extends MeshInstance3D
## One bounded visual adaptation of a CC-BY 4.0 Campanile di Val Montanaia scan.
## NOT a geographic scan of Schlern. Existing measured collision is authoritative.
const SOURCE="res://assets/elevation/dolomite_oblique_analogue/source_wall.json"
const PHOTO="res://assets/elevation/dolomite_oblique_analogue/source_photo_atlas.jpg"
const SITE:=Vector2(30.5,-950.0)
var max_normal_clearance:=0.0
var source_triangles:=0
var measured_normal:=Vector3.ZERO
static func allowed()->bool:
	var a:=OS.get_cmdline_user_args()
	return not OS.has_feature("web") and a.has("--dolomite-survey-oblique-analogue") and not a.has("--no-dolomite-survey-oblique-analogue")
func configure(w:MountainWorld)->bool:
	if not w.regional_profile is DolomiteSurveyTerrain:return false
	measured_normal=w.normal_at(SITE.x,SITE.y)
	if measured_normal.y<.10 or measured_normal.y>.45:return false
	var t:=Vector3(measured_normal.z,0,-measured_normal.x).normalized()
	var up:=measured_normal.cross(t).normalized()
	var data=JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if not data is Dictionary or data.get("version")!=1:return false
	var vertices:Array=data.vertices;var indices:Array=data.indices
	var texture:=load(PHOTO) as Texture2D
	if texture==null or vertices.size()%5!=0 or indices.size()%3!=0:return false
	position=Vector3(SITE.x,w.surface_fx_height(SITE.x,SITE.y),SITE.y)
	var points:=PackedVector3Array();var uv:=PackedVector2Array();var colors:=PackedColorArray()
	for i in range(0,vertices.size(),5):
		var u:=float(vertices[i]);var v:=float(vertices[i+1]);var depth:=float(vertices[i+2]);var edge:=smoothstep(0.0,1.0,5.0-maxf(absf(u),absf(v)))
		var q:=position+t*u+up*v
		var n:=w.normal_at(q.x,q.z)
		if n.y<.08 or n.y>.55:return false
		# Retain mappable source relief but compress to <=20cm in surface-normal direction.
		# Vertical rise is divided by measured slope normal, not a fictional collider.
		var clearance:=lerpf(.018,clampf(.085+depth*.095,.025,.195),edge)
		q.y=w.surface_fx_height(q.x,q.z)+clearance/n.y
		max_normal_clearance=maxf(max_normal_clearance,clearance)
		points.append(q-position);uv.append(Vector2(float(vertices[i+3]),float(vertices[i+4])))
		colors.append(Color(1,1,1,edge))
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():st.set_uv(uv[i]);st.set_color(colors[i]);st.add_vertex(points[i])
	# OBJ outward winding is CCW; Godot front faces are clockwise.
	for i in range(0,indices.size(),3):
		for k in [0,2,1]:st.add_index(int(indices[i+k]))
	st.generate_normals();mesh=st.commit();source_triangles=indices.size()/3
	var mat:=StandardMaterial3D.new();mat.albedo_texture=texture;mat.vertex_color_use_as_albedo=true;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=.94;mat.metallic_specular=.18
	material_override=mat;cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true
