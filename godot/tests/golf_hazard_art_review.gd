extends "res://tests/golf_country_club_review.gd"
## The prior recordless exact physical witness stays intact. Inspect new
## actual render mesh, texture, original collider and trigger bounds.
func inspect_stage()->void:
	super.inspect_stage()
	var enabled:=GolfHazardArt.enabled();var count:=0;var obstacles:=0;var ramps:=0;var error:=0.0;var max_r:=0.0;var max_lift:=0.0;var min_lift:=1.0;var probe_fail:=0
	for child in game.world_node.get_children():
		if child is MeshInstance3D and child.has_meta("trigger_center"):
			count+=1
			var h:Vector3=child.get_meta("trigger_center");var rad:float=child.get_meta("trigger_radius")
			if not game.hazards.has(h) or rad!=1.25 or not child.material_override is ShaderMaterial:probe_fail+=1
			var arr:Array=child.mesh.surface_get_arrays(0);var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
			for p in pts:
				var r:=Vector2(p.x-h.x,p.z-h.z).length();max_r=maxf(max_r,r)
				var lift:float=p.y-game._golf_mesh_height(p.x,p.z);max_lift=maxf(max_lift,lift);min_lift=minf(min_lift,lift)
			if not game._in_hazard(h) or not game._in_hazard(h+Vector3(.0,0,1.24)) or game._in_hazard(h+Vector3(0,0,1.26)):probe_fail+=1
		if child is StaticBody3D and child.get_child_count()==2 and child.get_child(0) is MeshInstance3D:
			var mi:MeshInstance3D=child.get_child(0);var shape:CollisionShape3D=child.get_child(1)
			if not mi.has_meta("golf_course_hazard_visual"):continue
			var ramp:bool=mi.get_meta("ramp_visual");ramps+=int(ramp);obstacles+=1
			var mat:StandardMaterial3D=mi.material_override
			if not mat.normal_enabled or mat.albedo_texture==null or mat.normal_texture==null or mat.roughness_texture==null:probe_fail+=1
			if not shape.shape is BoxShape3D or not mi.mesh is BoxMesh:probe_fail+=1
			else:error=maxf(error,mi.mesh.size.distance_to(shape.shape.size))
	var want:=game.hazards.size();var want_ramps:=want if game.stage>=6 else 0
	check(count==(want if enabled else 0) and obstacles==((want+want_ramps) if enabled else 0) and ramps==(want_ramps if enabled else 0),"actual Golf art flag exact bunker/box/ramp counts")
	check(probe_fail==0 and error==0.0 and (not enabled or (absf(max_r-1.25)<.00001 and min_lift>=.008 and max_lift<.040)),"actual sand footprint and near-surface extent, trigger and exact physical box shape")
	var ground:MeshInstance3D=game.world_node.get_child(0)
	var blended:bool=(ground.material_override.shader==GolfHazardArt.EDGE_TURF and ground.material_override.get_shader_parameter("edge_blend_enabled")==true) if ground.material_override is ShaderMaterial else false
	check(blended==(enabled and GolfCountryClub.enabled()),"irregular rough/fairway transition only on independent active flags")
	print("GOLF_HAZARD_ART_VISUAL ",JSON.stringify({"hole":game.stage+1,"enabled":enabled,"bunkers":count,"solid_art":obstacles,"ramps":ramps,"shape_error":error,"max_radius_m":max_r,"min_lift_m":min_lift,"max_lift_m":max_lift,"probe_fail":probe_fail}))
