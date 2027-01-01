extends SceneTree
# Actual production ground shader source, no raster or physical change.
const T=preload("res://scripts/irish_turf_relief.gd")
var failures:Array[String]=[]
func ck(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures.append(label)
func sha(a:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(a);return h.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func run()->void:
	var requested:=ExperimentalFeatures.runtime_requested(T.ID)
	ck(T.enabled()==requested,"actual independent source flag default/positive/negative")
	ck(FileAccess.get_sha256(T.SHORT)=="5561732fa24d512132bbf84eb6c517fba82eb83d55bdfeac51cda60a7a2c2aac" and FileAccess.get_sha256(T.DENSE)=="1c6b8ad765f374958cc3fb35e4965830d3f967ec5764957d913c07494d8ea12d","exact original provider source maps")
	for pair in [[T.SHORT,T.SHORT_SIZE],[T.DENSE,T.DENSE_SIZE]]:
		var tex:=load(pair[0]) as Texture2D
		ck(tex!=null and Vector2i(tex.get_width(),tex.get_height())==pair[1] and tex.get_image().has_mipmaps(),"actual lossless exact source resolution and mip chain "+String(pair[0]))
	var game:Variant=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var world:MountainWorld=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.tire.freeze and game.stage_score==0 and game.career_hits.hits.is_empty(),"ordinary actual Ireland READY")
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var mat:=world.ground_material as ShaderMaterial
	ck(art.field_material_active and art.wetbed_active and art.turf_relief_active==requested,"actual field and substrate eligibility owner")
	var shader_path:String="res://shaders/irish_field_wetbed_relief.gdshader" if requested else "res://shaders/irish_field_wetbed.gdshader"
	ck(mat!=null and mat.shader.resource_path==shader_path,"actual exact native shader variant or original fallback")
	if requested:
		ck(bool(mat.get_shader_parameter("irish_turf_relief_enabled")) and mat.get_shader_parameter("irish_short_height").resource_path==T.SHORT and mat.get_shader_parameter("irish_dense_height").resource_path==T.DENSE,"actual exact source height textures bound")
		ck(absf(float(mat.get_shader_parameter("irish_short_depth_m"))-T.SHORT_DEPTH_M)<.00001 and absf(float(mat.get_shader_parameter("irish_dense_depth_m"))-T.DENSE_DEPTH_M)<.00001,"actual bounded source layer depth")
	var terrain:Array=[]
	for child in world.surface.get_children():
		if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:terrain.append([str(child.global_position),sha(child.shape.get_faces().to_byte_array())])
	terrain.sort_custom(func(a,b):return str(a)<str(b))
	var map:Dictionary={"active":requested,"geometry":terrain,"atlas":sha(art.opening_atlas.get_data()),"score":game.stage_score,"hits":game.career_hits.hits.size(),"tire":str(game.tire.global_position),"shader":mat.shader.resource_path,"metric_scale":str(mat.get_shader_parameter("metric_scale")),"failure_count":failures.size()}
	print("IRISH_TURF_RELIEF_ACTUAL_SOURCE ",JSON.stringify(map));game.trace.close();quit(1 if not failures.is_empty() else 0)
