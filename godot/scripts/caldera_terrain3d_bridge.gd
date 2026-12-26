class_name CalderaTerrain3DBridge
extends Node3D
## Optional official Terrain3D GPU clipmap integration on desktop.
## Exact authored profile sampled at 8m. Local physical terrain and live lava
## remain authoritative; clipmap is VISUAL ONLY beyond the contact block.
## No extension registration/type dependency in default or Web export.
const FOLDER:="res://assets/elevation/caldera/terrain3d/"
const ERODED_FOLDER:="res://assets/elevation/caldera/terrain3d_eroded/"
const SIZE:=512
const MIN_WORLD:=Vector2(-2048,-2048)
const MAX_WORLD:=Vector2(2048,2048)
# Keep a full exact source post border outside the rendered replacement.
const VIS_MIN:=Vector2(-2040,-2040)
const VIS_MAX:=Vector2(2040,2040)
var terrain:Object
var source:CalderaRadialRegion
var surface_mat:ShaderMaterial
var enabled:=false
var status:="not requested"
var bounds:=Rect2(Vector2.ZERO,Vector2.ZERO)
var last_micro:=Vector2i(-999,-999)
var source_height:Image
var max_measured_parity_error_m:=0.0

func configure(w:CalderaRadialRegion, visual_material:ShaderMaterial, force_fallback:=false)->bool:
	source=w;surface_mat=visual_material
	if force_fallback or not w.rugged_geology or OS.has_feature("web") or not ClassDB.class_exists("Terrain3D"):
		status="deterministic Caldera mesh fallback (browser or optional addon absent)";return false
	var data_folder:=ERODED_FOLDER if w is CalderaErodedRegion else FOLDER
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(data_folder+"manifest.json"))
	if not manifest is Dictionary or not manifest.get("rugged",false):
		status="Caldera clipmap manifest missing; original terrain retained";return false
	if FileAccess.file_exists("res://scripts/caldera_radial_region.gd") and FileAccess.get_sha256("res://scripts/caldera_radial_region.gd")!=str(manifest.get("profile_checksum","")):
		status="Caldera clipmap source stale; regenerate authored data";return false
	if w is CalderaErodedRegion and (not manifest.get("eroded",false) or (FileAccess.file_exists("res://scripts/caldera_eroded_region.gd") and FileAccess.get_sha256("res://scripts/caldera_eroded_region.gd")!=str(manifest.get("erosion_checksum","")))):
		status="Caldera experimental erosion clipmap source stale; original physical mesh retained";return false
	var h:=FileAccess.get_file_as_bytes(data_folder+"height.bin").decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_DEFLATE)
	var c:=FileAccess.get_file_as_bytes(data_folder+"control.bin").decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_DEFLATE)
	if h.size()!=SIZE*SIZE*4 or c.size()!=SIZE*SIZE*4:status="Terrain3D data unavailable; custom mesh remains";return false
	# Exported scripts may be compiled into PCK. Validate actual source values
	# as well as the raw dev source checksum, without importing stale terrain.
	for z in [-1536,-256,0,320,1536]:
		for x in [-1536,-256,0,320,1536]:
			var i:int=((int(z)+2048)/8*SIZE+(int(x)+2048)/8)*4
			if absf(h.decode_float(i)-w.height(x,z))>.025:
				status="Caldera clipmap authored height data stale; original terrain retained";return false
	source_height=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RF,h)
	var control:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RF,c)
	terrain=ClassDB.instantiate("Terrain3D")
	if not is_instance_valid(terrain):status="optional extension could not instantiate";return false
	terrain.name="Terrain3D_CalderaClipmap_VISUAL_ONLY";terrain.free_editor_textures=false;add_child(terrain)
	terrain.vertex_spacing=8.0;terrain.region_size=64;terrain.collision.mode=0
	if "mesh_size" in terrain:terrain.mesh_size=64
	if "mesh_lods" in terrain:terrain.mesh_lods=7
	if "tessellation_level" in terrain:terrain.tessellation_level=0
	var mat=terrain.material;mat.world_background=0;mat.projection_enabled=true;mat.macro_variation_enabled=true;mat.dual_scaling_enabled=true;mat.auto_shader_enabled=false;mat.max_regions=128
	for i in 3:
		var role:String=["cover","cliff","scree"][i]
		var asset=ClassDB.instantiate("Terrain3DTextureAsset");asset.name=role;asset.uv_scale=[.6667,.413,.50][i]
		asset.albedo_texture=_texture(FOLDER+role+"_albedo_height.png");asset.normal_texture=_texture(FOLDER+role+"_normal_roughness.png")
		if asset.albedo_texture==null or asset.normal_texture==null:return _fail("Terrain3D PBR texture missing")
		terrain.assets.set_texture_asset(i,asset)
	var color:=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8);color.fill(Color(1,1,1,.5))
	var images:Array[Image]=[source_height,control,color];terrain.data.import_images(images,Vector3(MIN_WORLD.x,0,MIN_WORLD.y),0.,1.0)
	if terrain.data.get_regions_active().size()!=64:return _fail("Terrain3D region import mismatch")
	# Generate from pinned native shader, not a copied third party shader
	# variant. The explicit variable/entrypoint markers are fail-closed.
	mat.shader_override_enabled=true
	var shader:Shader=mat.shader_override
	if shader==null or not shader.code.contains("varying vec3 v_vertex;") or not shader.code.contains("void fragment() {"):return _fail("unexpected Terrain3D shader API; custom mesh retained")
	# Both native materials converge to the same actual source area-average
	# PBR values at the complementary clip boundary. Plugin texture detail
	# remains in the middle of its visible band, never a hard color square.
	var uniforms:="""uniform vec4 caldera_contact_bounds = vec4(0.0);
	uniform vec4 caldera_visual_extent = vec4(0.0);
	uniform sampler2D caldera_cover_color:source_color,repeat_enable,filter_linear_mipmap;
	uniform sampler2D caldera_cliff_color:source_color,repeat_enable,filter_linear_mipmap;
	uniform sampler2D caldera_scree_color:source_color,repeat_enable,filter_linear_mipmap;
	uniform sampler2D caldera_ash_color:source_color,repeat_enable,filter_linear_mipmap;
	#include "res://shaders/caldera_clipmap_common.gdshaderinc"
	#include "res://shaders/caldera_geology_material.gdshaderinc"
	#include "res://shaders/caldera_lithofacies.gdshaderinc"
	void fragment() {
		if (all(greaterThanEqual(v_vertex.xz, caldera_contact_bounds.xy)) && all(lessThan(v_vertex.xz, caldera_contact_bounds.zw))) { discard; }
		if (radial_caldera_distance(v_vertex.xz)<24.0) { discard; }
		if (any(lessThan(v_vertex.xz,caldera_visual_extent.xy))||any(greaterThanEqual(v_vertex.xz,caldera_visual_extent.zw))) { discard; }
	"""
	var code:=shader.code.replace("void fragment() {",uniforms)
	var pbr_end:="NORMAL_MAP_DEPTH = mat.normal_map_depth;"
	if not code.contains(pbr_end):return _fail("unexpected Terrain3D PBR shader signature; custom mesh retained")
	code=code.replace(pbr_end,pbr_end+"""
		vec2 outer_margin=min(v_vertex.xz-caldera_visual_extent.xy,caldera_visual_extent.zw-v_vertex.xz);
		float inner_margin=length(v_vertex.xz-clamp(v_vertex.xz,caldera_contact_bounds.xy,caldera_contact_bounds.zw));
		float hazard_margin=radial_caldera_distance(v_vertex.xz)-24.0;
		float caldera_fade=smoothstep(0.0,170.0,min(min(min(outer_margin.x,outer_margin.y),inner_margin),hazard_margin*2.0));
		vec2 cal_p=v_vertex.xz;
		vec3 geology=caldera_geology_weights(v_vertex,normalize(w_normal),radial_caldera_distance(cal_p));
		float cal_rock=geology.x;
		float cal_soil=geology.y*.8;
		vec3 cal_avg=mix(mix(textureLod(caldera_cover_color,vec2(.5),16.0).rgb,textureLod(caldera_cliff_color,vec2(.5),16.0).rgb,cal_rock),textureLod(caldera_scree_color,vec2(.5),16.0).rgb,cal_soil);
		vec3 cal_col=mix(cal_avg,ALBEDO,caldera_fade);
		vec3 ash_col=mix(textureLod(caldera_ash_color,vec2(.5),16.0).rgb,texture(caldera_ash_color,cal_p/3.0).rgb,caldera_fade);
		cal_col=mix(cal_col,ash_col,geology.z);
		if(LITHOFACIES_SOURCE_ENABLED){
			vec4 lw=lith_weights(v_vertex,normalize(w_normal),radial_caldera_distance(cal_p));
			// Complementary mesh boundary and distant clipmap share the same four scan averages.
			ALBEDO=lith_albedo(texture(caldera_cover_color,cal_p/1.5).rgb,texture(caldera_cliff_color,cal_p/2.421).rgb,texture(caldera_scree_color,cal_p/2.0).rgb,texture(caldera_ash_color,cal_p/3.0).rgb,lw);
		}else{ALBEDO=caldera_geology_grade(cal_col,geology);}
		ROUGHNESS=mix(mix(.78,.97,geology.z),max(ROUGHNESS,.80),caldera_fade);
		SPECULAR=0.0;NORMAL_MAP_DEPTH*=caldera_fade*.62;
	""")
	# Terrain3D's generated material caches its own exposed uniform list.
	# Bake this fixed stage option directly into its generated shader, not an
	# include-declared runtime parameter that the plugin may ignore.
	code=code.replace("LITHOFACIES_SOURCE_ENABLED","true" if CalderaLithofacies.active(w) else "false")
	shader.code=code;mat.shader_override=shader
	mat.set_shader_param("caldera_visual_extent",Vector4(VIS_MIN.x,VIS_MIN.y,VIS_MAX.x,VIS_MAX.y))
	mat.set_shader_param("caldera_cover_color",preload("res://assets/terrain/rock_ground_albedo.jpg"))
	mat.set_shader_param("caldera_cliff_color",preload("res://assets/terrain/caldera_dark_rock_albedo.jpg"))
	mat.set_shader_param("caldera_scree_color",preload("res://assets/terrain/rocks_ground_01_albedo.jpg"))
	mat.set_shader_param("caldera_ash_color",preload("res://assets/terrain/rock_ground_02_albedo.jpg"))
	# Only after successful initialization do we clip the original visual
	# mesh beyond the contact block and within the plugin region. Collision
	# remains untouched even if the native renderer is later absent.
	enabled=true;status="Terrain3D desktop clipmap visual-only outside actual contact block"
	surface_mat.set_shader_parameter("caldera_clip_enabled",true)
	surface_mat.set_shader_parameter("caldera_visual_extent",Vector4(VIS_MIN.x,VIS_MIN.y,VIS_MAX.x,VIS_MAX.y))
	sync(Vector3(CalderaRadialRegion.START_RIM.x,0,CalderaRadialRegion.START_RIM.y))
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
	if surface_mat!=null:surface_mat.set_shader_parameter("caldera_clip_enabled",false)
	if is_instance_valid(terrain):terrain.queue_free();terrain=null
	return false
func set_camera(camera:Camera3D)->void:
	if enabled and is_instance_valid(camera) and terrain.has_method("set_camera"):terrain.call("set_camera",camera)
func sync(p:Vector3)->void:
	if not enabled:return
	var micro:=Vector2i(floori(p.x/160.),floori(p.z/160.))
	if micro==last_micro:return
	last_micro=micro
	# Mask aligns to160m regional tile seam, not arbitrary circular cut through
	# a 2m cliff. 5x5 block conservatively encloses 3x3 collision detail.
	bounds=Rect2(Vector2(micro-Vector2i(2,2))*160.,Vector2(800,800))
	var b:=Vector4(bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y)
	terrain.material.set_shader_param("caldera_contact_bounds",b)
	surface_mat.set_shader_parameter("caldera_contact_bounds",b)
func uses_plugin_visual(p:Vector2)->bool:
	return enabled and Rect2(VIS_MIN,VIS_MAX-VIS_MIN).has_point(p) and not bounds.has_point(p) and source.lava_signed_distance(p.x,p.y)>=24.0
func plugin_height(p:Vector2)->float:
	return float(terrain.data.get_height(Vector3(p.x,0,p.y))) if enabled else NAN
func snapshot()->Dictionary:
	return {"enabled":enabled,"status":status,"collision_mode":int(terrain.collision.mode) if enabled else -1,"regions":terrain.data.get_regions_active().size() if enabled else 0,"near_contact_block_m":800,"physics_authority":"RegionalTerrainStream actual Jolt heightfield/mesh","texture_displacement":false}
