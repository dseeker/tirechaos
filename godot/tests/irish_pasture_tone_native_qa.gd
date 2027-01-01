extends SceneTree
# Diagnostic only: same actual scene, camera and lighting, switch visibility
# of source vegetation in read-only inspection. Restore original visibility.
var game:Node3D
var world:MountainWorld
var output:=""
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func draw(name:String)->bool:
	for j in 3:await process_frame;await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	return img!=null and not img.is_empty() and img.save_png(output+"/"+name+".png")==OK
func run()->void:
	var arm:=arg("--tone-arm")
	if arm not in ["stock","warm","neutral","turf","combined","negative"]:quit(2);return
	output=arg("--capture-dir")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var save_before:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.tire.freeze,"actual ordinary Ireland READY")
	var before:Vector3=game.tire.global_position
	var geo:=world.regional_upland_landscape
	var meadow:=geo.living_meadow
	var grass:=meadow.grass_renderer if is_instance_valid(meadow) else null
	var ground:=geo.ground_ecology
	ck(is_instance_valid(meadow) and is_instance_valid(grass) and is_instance_valid(ground),"actual three source vegetation layers")
	if not is_instance_valid(meadow) or not is_instance_valid(grass) or not is_instance_valid(ground):quit(2);return
	var grass_visible:bool=grass.visible;var meadow_visible:bool=meadow.visible;var ground_visible:bool=ground.visible
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var before_atlas:=digest(art.opening_atlas.get_data())
	var mat:=world.ground_material as ShaderMaterial
	var turf:bool=bool(mat.get_shader_parameter("irish_natural_turf_color_review"))
	var expected_film:bool=arm in ["warm","neutral","turf","combined"]
	var expected_neutral:bool=arm in ["neutral","turf","combined"]
	ck(world.irish_natural_film_active==expected_film and world.irish_neutral_film_active==expected_neutral and turf==(arm in ["turf","combined"]),"actual native optical source flags")
	var collider_receipt:Array=[]
	for child in world.surface.get_children():
		if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:
			collider_receipt.append([str(child.global_position),digest(child.shape.get_faces().to_byte_array())])
	collider_receipt.sort_custom(func(a,b):return str(a)<str(b))
	ck(not collider_receipt.is_empty(),"actual physical terrain collider source")
	var sun:DirectionalLight3D;var en:WorldEnvironment
	for node in world.get_children():
		if node is DirectionalLight3D:sun=node
		if node is WorldEnvironment:en=node
	ck(sun!=null and en!=null,"actual world lighting")
	RenderingServer.render_loop_enabled=true
	for j in 12:await process_frame;await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled=false;game.set_process(false);game.set_physics_process(false)
	var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var p:=Vector2(10.,-9.);var q:=Vector2(14.,-12.)
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+1.8,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+.4,q.y));cam.fov=65.
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	geo.sync(cam.global_position,Vector3.ZERO,true);ground.sync(cam.global_position,true);meadow._sync(p,true)
	for j in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	ck(await draw("01-all-vegetation"),"actual same camera all vegetation")
	grass.visible=false
	ck(await draw("02-exclude-only-opengrass"),"actual same-camera diagnostic OpenGrass hidden only")
	meadow.visible=false;ground.visible=false
	ck(await draw("03-ground-material-only"),"actual same-camera source ground without grass vegetation")
	grass.visible=grass_visible;meadow.visible=meadow_visible;ground.visible=ground_visible
	ck(await draw("04-restored-all"),"actual same-camera original vegetation restored")
	ck(grass.visible==grass_visible and meadow.visible==meadow_visible and ground.visible==ground_visible and before_atlas==digest(art.opening_atlas.get_data()),"actual visibility restored, source material atlas unchanged")
	var save_after:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty() and save_before==save_after,"actual tire/ledger/save unchanged")
	var backend=grass.grass
	ck(absf(float(backend.backlight)-(.44 if arm=="combined" else .65))<.0001,"actual independent source leaf transmission")
	ck(absf(sun.light_temperature-(5900. if expected_neutral or not expected_film else 5200.))<.01,"actual source temperature")
	var report={"arm":arm,"diagnostic_only":true,"actual_film":world.irish_natural_film_active,"actual_neutral":world.irish_neutral_film_active,"actual_turf":turf,"physical_colliders":collider_receipt,"tire_position":str(before),"save":save_after,"camera":[str(cam.global_position),str(cam.global_basis),cam.fov],"atlas_sha":before_atlas,"source_grass":{"root":str(backend.root_color),"tip":str(backend.tip_color),"dry":str(backend.dry_color),"backlight":backend.backlight,"photo":backend.photoleaf_review},"lighting":{"lux":sun.light_intensity_lux,"temperature":sun.light_temperature,"agx":en.environment.tonemap_agx_contrast,"white":en.environment.tonemap_agx_white,"exposure":en.environment.tonemap_exposure},"renderer":RenderingServer.get_current_rendering_method(),"failures":failures}
	var f:=FileAccess.open(output+"/receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(report));f.close();print("PASTURE TONE NATIVE "+JSON.stringify(report));game.trace.close();quit(1 if failures>0 else 0)
