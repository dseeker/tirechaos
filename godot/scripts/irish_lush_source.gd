class_name IrishLushSource
extends RefCounted
## Exact official ambientCG sources; startup is native, opt-in and all-or-nothing.
const ROOT:="res://assets/irish_lush_ambientcg/"
const GROUND_COLOR:=ROOT+"grass001_color.jpg"
const GROUND_NORMAL:=ROOT+"grass001_normal_gl.jpg"
const GROUND_ORM:=ROOT+"grass001_orm.png"
const LEAF_COLOR:=ROOT+"foliage008_color.png"
const LEAF_OPACITY:=ROOT+"foliage008_opacity.png"
const LEAF_NORMAL:=ROOT+"foliage008_normal_gl.png"
const LEAF_ROUGH:=ROOT+"foliage008_roughness.png"
const LEAF_SCATTER:=ROOT+"foliage008_scattering.png"
const METRIC_M:=1.4
static func paths()->Array[String]:
	return [GROUND_COLOR,GROUND_NORMAL,GROUND_ORM,LEAF_COLOR,LEAF_OPACITY,LEAF_NORMAL,LEAF_ROUGH,LEAF_SCATTER]
static func eligible(web:bool,renderer:String,stage:int,requested:bool)->bool:
	return requested and not web and renderer=="forward_plus" and stage==0
static func texture(path:String)->Texture2D:
	var tex:=load(path) as Texture2D
	return tex if tex!=null and tex.get_width()==1024 and tex.get_height()==1024 else null
static func ready(web:bool,stage:int)->bool:
	if "--low-quality" in OS.get_cmdline_user_args() or "--no-upland-ecology" in OS.get_cmdline_user_args():return false
	if not eligible(web,str(RenderingServer.get_current_rendering_method()),stage,ExperimentalFeatures.runtime_requested(&"irish_plush_lush_sward")):return false
	for path in paths():
		if texture(path)==null:return false
	return true
static func ground_bound(mat:ShaderMaterial)->bool:
	if mat==null:return false
	var tex:=mat.get_shader_parameter("color_0") as Texture2D
	var normal:=mat.get_shader_parameter("normal_0") as Texture2D
	var orm:=mat.get_shader_parameter("orm_0") as Texture2D
	return tex!=null and normal!=null and orm!=null and tex.resource_path==GROUND_COLOR and normal.resource_path==GROUND_NORMAL and orm.resource_path==GROUND_ORM and bool(mat.get_shader_parameter("use_lush_source_grade"))
