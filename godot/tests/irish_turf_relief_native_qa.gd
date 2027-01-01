extends SceneTree
# Actual native game terrain source, genuine camera frames and independent
# dry/wet/source distance poses. Static inspection, never gameplay substitution.
const T=preload("res://scripts/irish_turf_relief.gd")
var game:Variant
var world:MountainWorld
var cam:Camera3D
var out:String
var rows:Array=[]
func _initialize()->void:call_deferred("run")
func arg(k:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k+"="):return a.trim_prefix(k+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func sha(v:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(v);return h.finish().hex_encode()
func actual_field(p:Vector2)->Vector3:
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var w=art.field_material_plan.call("sample_field_type",p)
	return w if w is Vector3 else Vector3.ZERO
func safe_kind(p:Vector2,kind:String,r:float)->bool:
	for a in [-1,0,1]:
		for b in [-1,0,1]:
			var q:=p+Vector2(a,b)*r
			if world.in_lake(q.x,q.y) or world.surface_kind(q.x,q.y)!=kind:return false
	return true
func choose(kind:String,target:Vector2,source_i:int)->Vector2:
	var extent:=120. if source_i!=2 else 480.
	var step:=2. if source_i!=2 else 8.
	var candidates:Array[Vector2]=[]
	for x in range(int(maxf(-150.,target.x-extent)),int(minf(1270.,target.x+extent))+1,int(step)):
		for z in range(int(maxf(-470.,target.y-extent)),int(minf(470.,target.y+extent))+1,int(step)):
			candidates.append(Vector2(x,z))
	# Same minimum distance and tie order, but avoid repeated expensive
	# physical checks for farther sites and irrelevant source classes.
	candidates.sort_custom(func(a:Vector2,b:Vector2)->bool:
		var da:=a.distance_squared_to(target);var db:=b.distance_squared_to(target)
		return da<db if da!=db else (a.x<b.x if a.x!=b.x else a.y<b.y))
	for p in candidates:
		if kind=="GRASS":
			var f:=actual_field(p)
			if f[source_i]<.65 or absf(f.x+f.y+f.z-1.)>.01:continue
		if safe_kind(p,kind,3. if kind=="GRASS" else 1.5):return p
	return Vector2.INF
func take(name:String,inspection:bool,target:Vector3,anchor:Vector3)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 6:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.get_size()!=Vector2i(1280,720) or root.get_camera_3d()!=cam:return false
	var path:=out.path_join(name+".png")
	if im.save_png(path)!=OK:return false
	rows.append({"name":name,"inspection_only":inspection,"sha256":FileAccess.get_sha256(path),"camera_position":vec(cam.global_position),"camera_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"target":vec(target),"anchor":vec(anchor),"fov":cam.fov,"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state})
	RenderingServer.render_loop_enabled=false
	return true
func place(name:String,p:Vector2,height_m:float,heading_deg:float,pitch_deg:float,fov:float)->bool:
	var ground:float=world.surface_fx_height(p.x,p.y);var anchor:=Vector3(p.x,ground,p.y);var eye:=anchor+Vector3.UP*height_m
	var h:=deg_to_rad(heading_deg);var pitch:=deg_to_rad(pitch_deg);var target:=eye+Vector3(cos(h)*cos(pitch),sin(pitch),sin(h)*cos(pitch))*1000.
	world.sync_region(anchor)
	if is_instance_valid(world.regional_upland_landscape):
		world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
		if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
	for j in 3:await physics_frame
	cam.global_position=eye;cam.look_at(target,Vector3.FORWARD if absf(pitch_deg)>89. else Vector3.UP);cam.fov=fov
	return await take(name,true,target,anchor)
func physical_receipt()->Array:
	var result:Array=[]
	for child in world.surface.get_children():
		if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:result.append([str(child.global_position),sha(child.shape.get_faces().to_byte_array())])
	result.sort_custom(func(a,b):return str(a)<str(b))
	return result
func run()->void:
	var arm:=arg("--relief-arm");var source:=arg("--source-sha");out=arg("--capture-dir")
	var probe:=OS.get_cmdline_user_args().has("--relief-pose-probe-only")
	if arm not in ["stock","positive","negative"] or source.length()!=40:quit(2);return
	if probe and DisplayServer.get_name()!="headless":quit(2);return
	if not probe and (out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus"):quit(2);return
	if not probe and DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false;game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;cam=root.get_camera_3d()
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var mat:=world.ground_material as ShaderMaterial
	var on:=arm=="positive"
	var expected_shader:=("res://shaders/irish_field_wetbed_relief.gdshader" if on else "res://shaders/irish_field_wetbed.gdshader")
	if not is_instance_valid(cam) or game.state!="READY" or not game.tire.freeze or game.career.selected_id!="child_bike" or game.stage_score!=0 or not art.field_material_active or not art.wetbed_active or art.turf_relief_active!=on or mat.shader.resource_path!=expected_shader:quit(3);return
	if on and (not bool(mat.get_shader_parameter("irish_turf_relief_enabled")) or mat.get_shader_parameter("irish_short_height").resource_path!=T.SHORT or mat.get_shader_parameter("irish_dense_height").resource_path!=T.DENSE):quit(3);return
	var grazed:=choose("GRASS",Vector2(10.,-9.),0);var dense:=choose("GRASS",Vector2(450.,-78.),2);var dirt:=choose("DIRT",Vector2(12.,2.),-1)
	if not grazed.is_finite() or not dense.is_finite() or not dirt.is_finite():print("FAIL actual source patch search ",grazed," ",dense," ",dirt);quit(4);return
	if probe:
		print("IRISH_TURF_RELIEF_POSE_PREFLIGHT ",JSON.stringify({"grazed":[grazed.x,grazed.y],"grazed_field":vec(actual_field(grazed)),"dense":[dense.x,dense.y],"dense_field":vec(actual_field(dense)),"dirt":[dirt.x,dirt.y],"pond_wet":world.in_lake(130.,-50.),"pond_level":world.water_surface_at(130.,-50.)}))
		game.trace.close();quit(0);return
	var initial:Vector3=game.tire.global_position;var physical:=physical_receipt();var atlas_sha:=sha(art.opening_atlas.get_data())
	if not await take("01-actual-ready",false,cam.global_position-cam.global_basis.z,initial):quit(5);return
	game.set_process(false);game.set_physics_process(false);game.camera.set_process(false);game.camera.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
	if is_instance_valid(nav):nav.visible=false
	var geo:=world.regional_upland_landscape
	var meadow:=geo.living_meadow
	var ground:=geo.ground_ecology
	if not is_instance_valid(meadow) or not is_instance_valid(ground):quit(6);return
	if not await place("02-grazed-close-with-vegetation",grazed,.68,0.,-13.,65.):quit(6);return
	var mv:=meadow.visible;var gv:=ground.visible
	meadow.visible=false;ground.visible=false
	var specs:Array=[
		["03-grazed-close",grazed,.68,0.,-13.,65.],
		["04-grazed-lateral-18cm",grazed+Vector2(0.,.18),.68,0.,-13.,65.],
		["05-grazed-lateral-36cm",grazed+Vector2(0.,.36),.68,0.,-13.,65.],
		["06-grazed-return",grazed,.68,0.,-13.,65.],
		["07-dense-close",dense,.68,0.,-15.,65.],
		["08-grazed-overhead",grazed,.9,0.,-90.,25.],
		["09-dry-dirt-protected",dirt,.58,0.,-90.,25.],
		["10-far-no-relief",Vector2(450.,0.),45.,10.,-10.,70.]
	]
	for spec in specs:
		if not await place(String(spec[0]),spec[1],float(spec[2]),float(spec[3]),float(spec[4]),float(spec[5])):quit(7);return
	var pond:=Vector2(130.,-50.);var water_y:float=world.water_surface_at(pond.x,pond.y)
	if not world.in_lake(pond.x,pond.y) or not is_finite(water_y):quit(8);return
	var water_anchor:=Vector3(pond.x,water_y,pond.y);world.sync_region(water_anchor)
	for i in 3:await physics_frame
	cam.global_position=water_anchor+Vector3.UP*.70;cam.look_at(water_anchor,Vector3.FORWARD);cam.fov=25.
	if not await take("11-wet-bed-protected",true,water_anchor,water_anchor):quit(8);return
	meadow.visible=mv;ground.visible=gv
	if game.tire.global_position!=initial or game.stage_score!=0 or not game.career_hits.hits.is_empty() or sha(art.opening_atlas.get_data())!=atlas_sha:quit(9);return
	var r={"source_sha":source,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"actual_relief":on,"actual_shader":mat.shader.resource_path,"metric_scale":str(mat.get_shader_parameter("metric_scale")),"grazed":[grazed.x,grazed.y],"grazed_actual_field":vec(actual_field(grazed)),"dense":[dense.x,dense.y],"dense_actual_field":vec(actual_field(dense)),"dirt":[dirt.x,dirt.y],"wet":vec(water_anchor),"atlas_sha":atlas_sha,"physical":physical,"views":rows,"initial":vec(initial),"final":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"save_absent":not FileAccess.file_exists("user://descent_career_v2.cfg")}
	var f:=FileAccess.open(out.path_join("views.json"),FileAccess.WRITE);f.store_string(JSON.stringify(r));f.close();print("IRISH_TURF_RELIEF_NATIVE_VIEWS ",JSON.stringify(r));game.trace.close();quit(0)
