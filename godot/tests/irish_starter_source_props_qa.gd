extends SceneTree
const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
func _initialize()->void:call_deferred("audit")
func audit()->void:
	var enabled:=SourceProps.enabled()
	var fail:=0
	for id in SourceProps.RECIPES:
		var prop:=IrishYieldingProp.new()
		if prop.setup_recipe(id)!=enabled:
			push_error("recipe enabled mismatch: "+id);fail+=1
		elif enabled:
			var col:=prop.get_child(prop.get_child_count()-1) as CollisionShape3D
			var spec:Dictionary=SourceProps.RECIPES[id]
			if col==null or col.shape==null or absf(prop.mass-float(spec.mass))>.00001 or (prop.physical_size-spec.size).length()>.003 or prop.source_visual_hash!=spec.sha:
				push_error("source shape/mass mismatch: "+id);fail+=1
			print(id," physical=",prop.physical_size," mass=",prop.mass," valid=",col!=null," source SHA=",prop.source_visual_hash)
		prop.free()
	# Actual OFF/explicit-negative path returns original without loading anything.
	if SourceProps.replacement("carton",Vector2(29.8,-36.2),77,true)!=("watering_can" if enabled else "carton"):
		push_error("peripheral source selection mismatch");fail+=1
	if SourceProps.replacement("carton",Vector2(-3.4,.15),2,false)!="carton":
		push_error("opening corridor changed");fail+=1
	print("Source props enabled=",enabled," failures=",fail)
	quit(fail)
