extends SceneTree
## Verify normal legacy, regional linear and radial official stage entry.
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	if not is_instance_valid(body):print("ARCH ENTRY FAIL missing arch");quit(1);return
	var ok:bool=body.volcanic and game.biome==3 and body.is_in_group("terrain_obstacle") and body.get_meta("lava_clearance_m",0)>=18.0 and body.get_meta("seat_normal_y",0)>=.80
	print("ARCH ENTRY ","PASS" if ok else "FAIL"," regional=",game.world.regional_profile!=null," radial=",game.world.regional_profile is CalderaRadialRegion," ID=",body.name," position=",body.position," clearance=",body.get_meta("lava_clearance_m")," backend=",body.backend)
	game.queue_free();await process_frame;quit(0 if ok else 1)
