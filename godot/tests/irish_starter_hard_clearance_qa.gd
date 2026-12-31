extends SceneTree
# Actual authored stage geometry and physical collision readback only.
# No tire launch, score write, player paths or target/shape mutation.
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:
	call_deferred("_main")
func _main()->void:
	if OS.get_environment("IRISH_HARD_CLEARANCE_QA_ISOLATED")!="1" or not "irish-hard-clearance-qa" in OS.get_environment("XDG_DATA_HOME"):
		printerr("disposable isolated source geometry audit only");quit(2);return
	var game:Variant=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var world:MountainWorld=game.world
	check(is_instance_valid(world) and game.state=="READY" and game.next_gen_career and game.biome==0 and world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain,"actual authored stage0 career READY")
	if not is_instance_valid(world):quit(2);return
	var args:=OS.get_cmdline_user_args()
	var expected:bool=IrishStarterHardClearance.FLAG in args and IrishStarterHardClearance.NEGATIVE not in args
	check(IrishStarterHardClearance.active(world)==expected,"explicit positive/negative precedence in actual stage")
	var report:=IrishStarterHardClearance.inventory(world)
	var farm:IrishFarmProps=world.farm_props
	check(is_instance_valid(farm),"actual original farm source exists")
	if not is_instance_valid(farm):_finish(report);return
	var shelter:=farm.get_node_or_null("FarmShelter_00") as StaticBody3D
	var site:=IrishStarterHardClearance.SHELTER_FLANK if expected else IrishFarmProps.SHELTER_SITES[0]
	check(is_instance_valid(shelter) and Vector2(shelter.global_position.x,shelter.global_position.z)==site,"actual whole shelter ID and resolved authored site")
	var station_ok:=true
	for i in 3:
		for role in ["Posts","Rails"]:
			var n:=farm.get_node_or_null("Fence_00_%02d_%s"%[i,role]) as StaticBody3D
			if n==null or n.collision_layer!=1:
				station_ok=false;continue
			var shapes:=IrishStarterHardClearance._shapes(n)
			station_ok=station_ok and not shapes.is_empty()
			if expected:
				for row in shapes:station_ok=station_ok and float(row.nearest_m)>=30.0
	check(station_ok,"all six real original fence body IDs with actual shapes")
	if expected and is_instance_valid(shelter):
		var shapes:=IrishStarterHardClearance._shapes(shelter)
		check(not shapes.is_empty() and shapes.all(func(r):return float(r.nearest_m)>=30.0),"full measured shelter collision envelope outside opening disc")
	else:
		check("FarmShelter_00" in report.hard_shape_ids_inside,"stock/negative retains known actual opening shelter")
	var animals:Dictionary={}
	var heavy_clear:=true
	for animal in world.wildlife:
		if not animal.has_meta("career_wildlife_foreground"):continue
		var distance:=Vector2(animal.global_position.x,animal.global_position.z).distance_to(IrishStarterHardClearance.ORIGIN)
		animals[str(animal.kind)]={"id":animal.target_id,"distance":distance,"position":LabTrace.vec(animal.global_position),"real_mass":animal.physical_animal_mass()}
		if IrishStarterHardClearance.heavy_wildlife(animal.kind):
			heavy_clear=heavy_clear and not IrishStarterHardClearance.intersects(Vector2(animal.graze_origin.x,animal.graze_origin.z),IrishStarterHardClearance.HEAVY_WILDLIFE_CLEARANCE)
	check(animals.size()==6 and animals.has("4") and animals.has("8") and float(animals["4"].distance)<25.0 and float(animals["8"].distance)<55.0,"six actual foreground wildlife; small hare and fox visibly nearby")
	check(animals.has("3") and float(animals["3"].real_mass)==DescentTarget.CAREER_HOLSTEIN_MASS and (not expected or float(animals["3"].distance)<50.0),"actual full-mass cow remains nearby visible flank")
	if expected:
		check(heavy_clear and report.hard_shape_ids_inside.is_empty(),"no known hard actual projected body/large wildlife envelope inside 30m")
	else:
		check(animals.has("3") and float(animals["3"].distance)<30.0 and not report.hard_shape_ids_inside.is_empty(),"ordinary/negative original nearby hard geometry remains")
	check(game.stage_score==0 and game.career_hits.hits.is_empty() and game.tire.freeze,"read-only source geometry audit; no launch/score/hit mutations")
	report["foreground_wildlife"]=animals
	_finish(report)
func _finish(report:Dictionary)->void:
	report["checks"]=checks;report["failures"]=failures
	var f:=FileAccess.open("user://irish-starter-hard-clearance-witness.json",FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(report));f.close()
	print("IRISH_STARTER_HARD_CLEARANCE_RESULT ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
