extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var p:=IrishDingleSourcePilot.new();p.configure();assert(p.loaded)
 var root3:=Node3D.new();root.add_child(root3)
 var wall:=StaticBody3D.new();root3.add_child(wall)
 var source=load("res://scripts/irish_dingle_coursed_wall.gd").new()
 var ok:bool=source.prepare(p,p.source_info.interpreted_stone_path_local_xz)
 print("COURSE_PREPARE ",ok," ",JSON.stringify(source.report))
 if not ok:quit(1);return
 var attached:bool=source.attach(wall)
 print("COURSE_ATTACH ",attached," ",JSON.stringify(source.report))
 if not attached:quit(2);return
 for i in 5:await physics_frame
 var rays:Dictionary=source.actual_ray_witness(p,root3.get_world_3d())
 print("ACTUAL_COURSE_JOLT_WITNESS ",JSON.stringify(rays))
 if int(rays.actual_matches)!=12 or float(rays.actual_max_error_m)>=.001 or float(rays.actual_source_coverage_fraction)<.98:quit(3);return
 var side:Dictionary=source.actual_side_apertures(p,root3.get_world_3d())
 print("ACTUAL_COURSE_SIDE_APERTURES ",JSON.stringify(side))
 if int(side.actual_side_rays)<14900:quit(4);return
 print("PASS actual complete source course mesh and exact Jolt physical surface and center coverage")
 quit()
