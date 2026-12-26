extends SceneTree
# Run twice with identical prior career fixture and real launch controls:
# --no-caldera-biome vs default (all terrain/physics unchanged above 1.35km).
const Progress=preload("res://scripts/career_progress.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	g.career.progress.clean_stars.assign([3,3,3,3,3,3])
	g.career.progress.clean_scores.assign([1600,2200,3200,3800,4200,5000])
	if not g._career_set_stage(3,Progress.Mode.CAREER):quit(1);return
	await physics_frame
	var key:=InputEventKey.new();key.keycode=KEY_SPACE;key.pressed=true;g._unhandled_input(key)
	for i in 7200:
		await physics_frame
		if g.state=="RESULTS":break
	print("BIOME LAUNCH A/B ",JSON.stringify({"enabled":is_instance_valid(g.world.caldera_biome_scatter),"time":g.time,"distance":g.total_path,"position":LabTrace.vec(g.tire.position),"velocity":LabTrace.vec(g.tire.linear_velocity),"hits":g.career_hits.hits.size(),"score":g.stage_score,"heat":g.heat}))
	quit(0 if g.total_path>400.0 else 1)
