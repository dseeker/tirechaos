extends SceneTree
# Artist/CI entrypoint: bake from real production terrain/props and existing
# licensed source meshes. Saved resource can be read by the optional runtime
# --scatter-baked=res://... argument, no external plugin dependency.
func _initialize()->void:call_deferred("run")
func run()->void:
	var profile:="web"
	var path:="res://assets/irish_surface/meadow_bake_web.res"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):profile=arg.trim_prefix("--profile=")
		if arg.begins_with("--out="):path=arg.trim_prefix("--out=")
	if profile not in ["web","low","high"]:push_error("invalid scatter profile");quit(2);return
	var start:=Time.get_ticks_msec()
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	var world:MountainWorld=game.world
	var author:=IrishMeadowArt.new();world.add_child(author)
	var bounds:=Rect2(Vector2(-26,-47),Vector2(world.finish_x+34.,94.))
	author.world=world;author._bake_catalog(profile)
	var adapter=preload("res://tools/proton_meadow_author.gd")
	var plan:MeadowScatterBake
	if world.regional_profile is IrishRegionalTerrain:
		plan=await adapter.bake_regional(world,author,profile)
	else:plan=await adapter.bake(world,author,profile,bounds)
	if plan.count<=0:push_error("empty scatter bake");quit(1);return
	var err:=ResourceSaver.save(plan,path,ResourceSaver.FLAG_COMPRESS)
	print("MEADOW BAKE profile=",profile," source=",plan.layout_backend," count=",plan.count," cells=",plan.regional_cell_count if plan.regional_mode() else plan.cells.size()," digest=",plan.placement_digest()," ms=",Time.get_ticks_msec()-start," result=",err)
	quit(0 if err==OK else 1)
