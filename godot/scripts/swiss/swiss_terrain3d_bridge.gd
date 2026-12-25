class_name SwissTerrain3DBridge
extends Node3D
## Optional official Terrain3D GPU clipmap integration on desktop.
## Exact measured source posts match the plugin, but arbitrary interpolated
## height differs in steep real terrain (up to3.49m measured). Therefore the
## custom adaptive survey mesh remains authoritative and visible around the
## tire, and plugin is VISUAL ONLY outside a microtile-edge-aligned block.
## No extension registration/type dependency in default or Web export.
const FOLDER:="res://assets/elevation/swiss/terrain3d/"
const SIZE:=1280
const MIN_WORLD:=Vector2(-2560,0)
const MAX_WORLD:=Vector2(0,2560)
var terrain:Object
var source:SwissTerrain
var enabled:=false
var status:="not requested"
var bounds:=Rect2(Vector2.ZERO,Vector2.ZERO)
var last_micro:=Vector2i(-999,-999)
var source_height:Image
var max_measured_parity_error_m:=0.0

func configure(w:SwissTerrain,force_fallback:=false)->bool:
	source=w
	if force_fallback or OS.has_feature("web") or not ClassDB.class_exists("Terrain3D"):
		status="deterministic Swiss mesh fallback (browser or optional addon absent)";return false
	var h:=FileAccess.get_file_as_bytes(FOLDER+"height.bin").decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_DEFLATE)
	var c:=FileAccess.get_file_as_bytes(FOLDER+"control.bin").decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_DEFLATE)
	if h.size()!=SIZE*SIZE*4 or c.size()!=SIZE*SIZE*4:status="Terrain3D data unavailable; custom mesh remains";return false
	source_height=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RF,h)
	var control:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RF,c)
	terrain=ClassDB.instantiate("Terrain3D")
	if not is_instance_valid(terrain):status="optional extension could not instantiate";return false
	terrain.name="Terrain3D_SurveyClipmap_VISUAL_ONLY";terrain.free_editor_textures=false;add_child(terrain)
	terrain.vertex_spacing=2.0;terrain.region_size=128;terrain.collision.mode=0
	if "mesh_size" in terrain:terrain.mesh_size=64
	if "mesh_lods" in terrain:terrain.mesh_lods=7
	if "tessellation_level" in terrain:terrain.tessellation_level=0
	var mat=terrain.material;mat.world_background=0;mat.projection_enabled=true;mat.macro_variation_enabled=true;mat.dual_scaling_enabled=true;mat.auto_shader_enabled=false;mat.max_regions=128
	for i in 3:
		var role:String=["snow","rock","grass"][i]
		var asset=ClassDB.instantiate("Terrain3DTextureAsset");asset.name=role;asset.uv_scale=[.25,.20,.42][i]
		asset.albedo_texture=_texture(FOLDER+role+"_albedo_height.png");asset.normal_texture=_texture(FOLDER+role+"_normal_roughness.png")
		if asset.albedo_texture==null or asset.normal_texture==null:return _fail("Terrain3D PBR texture missing")
		terrain.assets.set_texture_asset(i,asset)
	var color:=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8);color.fill(Color(1,1,1,.5))
	var images:Array[Image]=[source_height,control,color];terrain.data.import_images(images,Vector3(MIN_WORLD.x,0,MIN_WORLD.y),0.,1.0)
	if terrain.data.get_regions_active().size()!=100:return _fail("Terrain3D region import mismatch")
	# Generate from pinned native shader, not a copied third party shader
	# variant. The explicit variable/entrypoint markers are fail-closed.
	mat.shader_override_enabled=true
	var shader:Shader=mat.shader_override
	if shader==null or not shader.code.contains("varying vec3 v_vertex;") or not shader.code.contains("void fragment() {"):return _fail("unexpected Terrain3D shader API; custom mesh retained")
	# Both native materials converge to the same actual source area-average
	# PBR values at the complementary clip boundary. Plugin texture detail
	# remains in the middle of its visible band, never a hard color square.
	var uniforms:="""uniform vec4 swiss_contact_bounds = vec4(0.0);
	uniform vec4 swiss_visual_extent = vec4(0.0);
	uniform sampler2D swiss_snow_color:source_color,repeat_enable,filter_linear_mipmap;
	uniform sampler2D swiss_rock_color:source_color,repeat_enable,filter_linear_mipmap;
	uniform sampler2D leafy_meadow:source_color,repeat_enable,filter_linear_mipmap;
	uniform sampler2D swiss_grass_color:source_color,repeat_enable,filter_linear_mipmap;
	#include "res://shaders/swiss_surface_common.gdshaderinc"
	void fragment() {
		if (all(greaterThanEqual(v_vertex.xz, swiss_contact_bounds.xy)) && all(lessThan(v_vertex.xz, swiss_contact_bounds.zw))) { discard; }
	"""
	var code:=shader.code.replace("void fragment() {",uniforms)
	var pbr_end:="NORMAL_MAP_DEPTH = mat.normal_map_depth;"
	if not code.contains(pbr_end):return _fail("unexpected Terrain3D PBR shader signature; custom mesh retained")
	code=code.replace(pbr_end,pbr_end+"""
		vec2 outer_margin=min(v_vertex.xz-swiss_visual_extent.xy,swiss_visual_extent.zw-v_vertex.xz);
		float inner_margin=length(v_vertex.xz-clamp(v_vertex.xz,swiss_contact_bounds.xy,swiss_contact_bounds.zw));
		float swiss_fade=smoothstep(0.0,170.0,min(min(outer_margin.x,outer_margin.y),inner_margin));
		vec3 swiss_c=swiss_cover(v_vertex,normalize(w_normal));
		vec3 swiss_snow=textureLod(swiss_snow_color,vec2(.5),16.0).rgb;
		vec3 swiss_rock=textureLod(swiss_rock_color,vec2(.5),16.0).rgb;
		vec3 swiss_grass=textureLod(swiss_grass_color,vec2(.5),16.0).rgb;
		if(swiss_visual_grade&&swiss_c.z>.01)swiss_grass=swiss_meadow_photographic(leafy_meadow,v_vertex.xz,swiss_grass,.5,1.0);
		vec3 swiss_avg=swiss_palette(swiss_snow,swiss_rock,swiss_grass,swiss_c,v_vertex,normalize(w_normal));
		if(swiss_visual_grade){
			// The physically local visual and optional clipmap converge to
			// exactly the same calibrated material palette at their boundary.
			float swiss_ref=dot(swiss_snow*swiss_c.x+swiss_rock*swiss_c.y+swiss_grass*swiss_c.z,vec3(.2126,.7152,.0722));
			float swiss_tex=clamp(dot(ALBEDO,vec3(.2126,.7152,.0722))/max(.05,swiss_ref),.68,1.32);
			ALBEDO=swiss_avg*mix(1.0,swiss_tex,swiss_fade*.73);
		}else{
			ALBEDO=mix(swiss_avg,ALBEDO*.74,swiss_fade);
		}
		ROUGHNESS=mix(.89,max(ROUGHNESS,.80),swiss_fade);
		SPECULAR=0.0;
		NORMAL_MAP_DEPTH*=swiss_fade*.62;
	""")
	shader.code=code;mat.shader_override=shader
	mat.set_shader_param("swiss_village_realist","--swiss-village-realist" in OS.get_cmdline_user_args())
	mat.set_shader_param("swiss_visual_grade","--baseline-swiss-visual" not in OS.get_cmdline_user_args())
	mat.set_shader_param("swiss_visual_extent",Vector4(MIN_WORLD.x,MIN_WORLD.y,MAX_WORLD.x,MAX_WORLD.y))
	mat.set_shader_param("swiss_snow_color",preload("res://assets/terrain/snow_02_albedo.jpg"))
	mat.set_shader_param("swiss_rock_color",preload("res://assets/terrain/marble_cliff_03_albedo.jpg"))
	mat.set_shader_param("leafy_meadow",preload("res://assets/terrain/leafy_grass_albedo.jpg"))
	mat.set_shader_param("swiss_grass_color",preload("res://assets/terrain/short_grass_albedo.jpg"))
	# Only after successful initialization do we clip the original visual
	# mesh beyond the contact block and within the plugin region. Collision
	# remains untouched even if the native renderer is later absent.
	enabled=true;status="Terrain3D desktop clipmap visual-only outside actual contact block"
	source.visual_material.set_shader_parameter("terrain3d_visual_enabled",true)
	source.visual_material.set_shader_parameter("terrain3d_visual_extent",Vector4(MIN_WORLD.x,MIN_WORLD.y,MAX_WORLD.x,MAX_WORLD.y))
	sync(w.summit_position())
	return true
func _texture(path:String)->Texture2D:
	var image:Image
	if ResourceLoader.exists(path):
		var texture=load(path)
		if texture is Texture2D:image=texture.get_image()
	if image==null or image.is_empty():image=Image.load_from_file(path)
	if image==null or image.is_empty():return null
	if image.is_compressed():image.decompress()
	image.convert(Image.FORMAT_RGBA8);image.generate_mipmaps();return ImageTexture.create_from_image(image)
func _fail(reason:String)->bool:
	status=reason;enabled=false
	if is_instance_valid(source) and source.visual_material!=null:source.visual_material.set_shader_parameter("terrain3d_visual_enabled",false)
	if is_instance_valid(terrain):terrain.queue_free();terrain=null
	return false
func set_camera(camera:Camera3D)->void:
	if enabled and is_instance_valid(camera) and terrain.has_method("set_camera"):terrain.call("set_camera",camera)
func sync(p:Vector3)->void:
	if not enabled:return
	var micro:=Vector2i(floori(p.x/160.),floori(p.z/160.))
	if micro==last_micro:return
	last_micro=micro
	# Mask aligns to160m survey seam, not arbitrary circular cut through
	# a 2m cliff. 5x5 block conservatively encloses 3x3 collision detail.
	bounds=Rect2(Vector2(micro-Vector2i(2,2))*160.,Vector2(800,800))
	var b:=Vector4(bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y)
	terrain.material.set_shader_param("swiss_contact_bounds",b)
	source.visual_material.set_shader_parameter("terrain3d_contact_bounds",b)
func uses_plugin_visual(p:Vector2)->bool:
	return enabled and Rect2(MIN_WORLD,MAX_WORLD-MIN_WORLD).has_point(p) and not bounds.has_point(p)
func plugin_height(p:Vector2)->float:
	return float(terrain.data.get_height(Vector3(p.x,0,p.y))) if enabled else NAN
func snapshot()->Dictionary:
	return {"enabled":enabled,"status":status,"collision_mode":int(terrain.collision.mode) if enabled else -1,"regions":terrain.data.get_regions_active().size() if enabled else 0,"near_contact_block_m":800,"physics_authority":"SwissTerrain actual adaptive Jolt triangles","texture_displacement":false}
