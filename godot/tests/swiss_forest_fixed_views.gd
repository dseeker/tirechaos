extends SceneTree
# Independent real Swiss stage processes. The only A/B switch is source forest.
var game: Node3D
var out := ""
var mode := ""
var rows: Array[Dictionary] = []
func _initialize()->void: call_deferred("_run")
func _v(p:Vector3)->Array: return [p.x,p.y,p.z]
func _dist(site:Dictionary,p:Vector3)->float:
	var q:Vector3=site.p
	return Vector2(q.x-p.x,q.z-p.z).length()
func _site_record(site:Dictionary)->Dictionary:
	return {"id":site.id,"position":_v(site.p),"height":site.height,"radius":site.radius,"yaw":site.yaw,"width":site.width,"tile":[site.tile.x,site.tile.y]}
func _sites()->Array[Dictionary]:
	var all:Array[Dictionary]=[]
	for table in [game.landmarks.tree_sites,game.landmarks.forest_fill_sites]:
		for sites in table.values():
			for s in sites: all.append(s)
	all.sort_custom(func(a,b):return str(a.id)<str(b.id))
	return all
func _hash_records(records:Array)->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	for r in records:h.update(JSON.stringify(r).to_utf8_buffer())
	return h.finish().hex_encode()
func _collision_records()->Array[Dictionary]:
	var records:Array[Dictionary]=[]
	var ids:Array=game.landmarks.active_trunks.keys()
	ids.sort()
	for id in ids:
		var b:StaticBody3D=game.landmarks.active_trunks[id]
		var c:=b.get_child(0) as CollisionShape3D
		var shape:=c.shape as CylinderShape3D
		records.append({"id":id,"pos":_v(b.position),"offset":_v(c.position),"radius":shape.radius,"height":shape.height,"layer":b.collision_layer})
	return records
func _tier(site:Dictionary)->String:
	if game.landmarks.near_lookup.has(site.id):return "near"
	if game.landmarks.near_ids.has(site.id):return "mid"
	return "far"
func _pick(all:Array[Dictionary],focus:Vector3,tier:String,distance:float)->Dictionary:
	var best:Dictionary={}
	var error:=INF
	for site in all:
		if _tier(site)!=tier:continue
		var d:=_dist(site,focus)
		if tier=="far" and (d<200. or d>700.):continue
		if tier=="near" and not game.landmarks.active_trunks.has(site.id):continue
		var e:=absf(d-distance)
		if e<error:best=site;error=e
	return best
func _capture(label:String,site:Dictionary,focus:Vector3,offset:Vector3,fov:float)->bool:
	var q:Vector3=site.p
	var target:=Vector3(q.x,game.world.height(q.x,q.z)+float(site.height)*.48,q.z)
	var eye:=target+offset
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+3.)
	game.director.global_position=eye
	game.director.look_at(target)
	game.director.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var err:=im.save_png(out.path_join(label+".png"))
	RenderingServer.render_loop_enabled=false
	var coll:=_collision_records()
	var record:Dictionary={"label":label,"site":_site_record(site),"tier":_tier(site),"focus":_v(focus),"camera":_v(eye),"target":_v(target),"fov":fov,"camera_basis":[_v(game.director.global_basis.x),_v(game.director.global_basis.y),_v(game.director.global_basis.z)],"collision_count":coll.size(),"collision_sha256":_hash_records(coll),"active_target_collision":game.landmarks.active_trunks.has(site.id),"pixels":[im.get_width(),im.get_height()]}
	rows.append(record)
	print("SWISS FOREST MATCH ",JSON.stringify(record)," save=",err)
	return err==OK
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--forest-review-mode="):mode=arg.trim_prefix("--forest-review-mode=")
	if out.is_empty() or mode not in ["baseline","candidate"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		printerr("SWISS FOREST REVIEW invalid CLI/renderer");quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var runtime:=CareerRuntime.new()
	runtime.read_only=true
	for i in 4:
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv"
	set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	game.select_release(3);game.heading=90.;game.power=14.
	for i in 3:await physics_frame
	game.set_process(false);game.set_physics_process(false)
	game.director.set_process(false);game.director.set_physics_process(false)
	game.landmarks.set_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	var l:SwissLandmarks=game.landmarks
	if not l.mature_visual or l.source_forest_lookdev!=(mode=="candidate"):
		printerr("SWISS FOREST REVIEW requested palette not active");quit(3);return
	var all:=_sites()
	var records:Array[Dictionary]=[]
	for s in all:records.append(_site_record(s))
	var north:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[1].lv95)
	var focus:=Vector3(north.x+230.,game.world.height(north.x+230.,north.y+110.),north.y+110.)
	game.world.request_chunks(focus);l.sync(focus)
	var near:=_pick(all,focus,"near",32.)
	var mid:=_pick(all,focus,"mid",150.)
	var far:=_pick(all,focus,"far",340.)
	if near.is_empty() or mid.is_empty() or far.is_empty():
		printerr("SWISS FOREST REVIEW no actual site in requested LOD");quit(4);return
	var art:Dictionary=l.art_snapshot()
	var ok:=await _capture("01-near-source",near,focus,Vector3(-23,6,16),55.)
	ok=(await _capture("02-mid-stand",mid,focus,Vector3(-105,35,100),55.)) and ok
	ok=(await _capture("03-far-valley",far,focus,Vector3(-245,95,190),58.)) and ok
	ok=(await _capture("04-far-drone-overhead",far,focus,Vector3(-18,145,11),58.)) and ok
	ok=(await _capture("05-mid-drone-overhead",mid,focus,Vector3(26,120,-13),58.)) and ok
	var manifest:Dictionary={"mode":mode,"source_sha":OS.get_environment("GITHUB_SHA"),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"physical_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"),"engine":Engine.get_version_info().string,"argv":OS.get_cmdline_user_args(),"source_forest_lookdev":l.source_forest_lookdev,"site_count":all.size(),"base_count":l.tree_count,"fill_count":l.forest_fill_count,"site_sha256":_hash_records(records),"art":art,"views":rows}
	var file:=FileAccess.open(out.path_join("manifest.json"),FileAccess.WRITE)
	if file==null:quit(5);return
	file.store_string(JSON.stringify(manifest,"  "))
	print("SWISS FOREST VISUAL actual manifest ",JSON.stringify(manifest))
	quit(0 if ok else 6)
