extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var raw:=IrishSatelliteMacro.decode()
	check(raw!=null and raw.get_size()==IrishSatelliteMacro.SIZE and IrishSatelliteMacro.digest(raw.get_data())==IrishSatelliteMacro.RAW_SHA,"actual complete source 144x96 digest")
	if failures>0:quit(1);return
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	check(is_instance_valid(game.world) and game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty(),"ordinary actual fresh Irish game READY")
	if failures>0:quit(1);return
	var world:MountainWorld=game.world
	var art:RegionalLandcoverArt=world.regional_landcover_art
	var positive:=ExperimentalFeatures.runtime_requested(IrishSatelliteMacro.ID)
	check(art.field_material_active and art.field_material_source=="mapped_wicklow_actual","actual same existing mapped field material")
	check(art.satellite_macro_active==positive,"actual optional satellite art follows exact flag")
	var origin:=art.satellite_macro_origin
	var atlas:Image=art.opening_atlas
	var valid_count:=0;var exact_errors:=0;var wet_errors:=0;var dirt_errors:=0;var unauthorized:=0
	var digest:="absent"
	if positive and not art.satellite_macro_active:
		game.process_mode=Node.PROCESS_MODE_DISABLED;game.trace.close();quit(failures+1);return
	if positive:
		var used:=atlas.get_region(Rect2i(origin,IrishSatelliteMacro.MASK_SIZE))
		digest=IrishSatelliteMacro.digest(used.get_data())
		check(digest==str(art.satellite_macro_stats.get("actual_mask_sha","")),"actual packed atlas exact source mask digest")
		for z in IrishSatelliteMacro.MASK_SIZE.y:
			for x in IrishSatelliteMacro.MASK_SIZE.x:
				var c:=used.get_pixel(x,z)
				if c.a<=0.:continue
				valid_count+=1
				var source_color:=raw.get_pixel(x>>1,z>>1)
				if source_color.a<=0.:unauthorized+=1
				if source_color!=c:exact_errors+=1
				var p:=IrishSatelliteMacro.MINIMUM+(Vector2(x,z)+Vector2(.5,.5))*5.
				for dx in [-2.5,0.,2.5]:
					for dz in [-2.5,0.,2.5]:
						var q:=p+Vector2(dx,dz)
						if world.surface_kind(q.x,q.y)!="GRASS":dirt_errors+=1
						if world.in_lake(q.x,q.y) or world.lake_distance(q.x,q.y)<=1.30:wet_errors+=1
		check(valid_count==int(art.satellite_macro_stats.get("safe_count",0)) and valid_count>=1000,"actual safe source field cells under real game ground")
		check(exact_errors==0 and unauthorized==0 and wet_errors==0 and dirt_errors==0,"no non-source color, dry DIRT, or wet footprint leakage at all source posts")
	var old_extent:=atlas.get_size()
	if positive:old_extent=Vector2i(183,origin.y-1)
	var old_atlas_digest:=IrishSatelliteMacro.digest(atlas.get_region(Rect2i(Vector2i.ZERO,old_extent)).get_data())
	print("IRISH_SATELLITE_ACTUAL "+JSON.stringify({"positive":positive,"checks":checks,"failures":failures,"stats":art.satellite_macro_stats,"actual_mask_digest":digest,"actual_safe_count":valid_count,"exact_errors":exact_errors,"wet_errors":wet_errors,"dirt_errors":dirt_errors,"unauthorized":unauthorized,"original_atlas_extent":[old_extent.x,old_extent.y],"original_atlas_digest":old_atlas_digest,"actual_atlas_extent":[atlas.get_width(),atlas.get_height()],"shader":world.ground_material.shader.resource_path,"renderer":RenderingServer.get_current_rendering_method()}))
	game.set_process(false);game.set_physics_process(false);game.process_mode=Node.PROCESS_MODE_DISABLED
	game.trace.close()
	quit(failures)
