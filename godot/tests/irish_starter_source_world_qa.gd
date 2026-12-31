extends SceneTree
const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	if game.state!="READY":quit(1);return
	var rows:Array=[];var kinds:Dictionary={};var fail:=0
	for target in game.world.regional_cartons:
		var prop:=target.moving_body as IrishYieldingProp
		if prop==null or not SourceProps.RECIPES.has(prop.recipe_id):continue
		var rec:Dictionary=SourceProps.RECIPES[prop.recipe_id]
		var p:Vector3=target.global_position
		if p.x<9. or (p.x<60. and absf(p.z)<16.) or absf(prop.mass-float(rec.mass))>.00001 or prop.source_visual_hash!=rec.sha:fail+=1
		kinds[prop.recipe_id]=int(kinds.get(prop.recipe_id,0))+1
		rows.append({"id":target.target_id,"recipe":prop.recipe_id,"position":[p.x,p.y,p.z],"mass":prop.mass,"size":[prop.physical_size.x,prop.physical_size.y,prop.physical_size.z]})
	var enabled:=SourceProps.enabled()
	if enabled and (kinds.size()!=2 or not kinds.has("enamel_cup") or not kinds.has("watering_can")):fail+=1
	if not enabled and not rows.is_empty():fail+=1
	print("IRISH_SOURCE_PROP_WORLD "+JSON.stringify({"enabled":enabled,"kinds":kinds,"rows":rows,"total_targets":game.world.target_count,"failure_count":fail}))
	game.trace.close();quit(fail)
