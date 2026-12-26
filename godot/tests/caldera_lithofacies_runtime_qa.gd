extends SceneTree
## Actual headless stage configuration. This checks live native plug-in and
## atmospheric shader parameters, not rendered Forward+ pixels.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await ticks(6)
	var w:MountainWorld=g.world
	var bridge:=w.caldera_clipmap
	var pilot:=w.caldera_atmosphere.get_node_or_null("CalderaSkyPilot") as OutdoorAtmospherePilot
	var ok:bool=w.regional_profile is CalderaErodedRegion and w.ground_material.get_shader_parameter("caldera_lithofacies")==true and is_instance_valid(bridge) and bridge.enabled and bridge.terrain.collision.mode==0
	if ok:
		ok=bridge.terrain.material.shader_override.code.contains("if(true){\n\t\t\tvec4 lw=lith_weights")
	print("RUNTIME_DEBUG ground=",w.ground_material.get_shader_parameter("caldera_lithofacies")," bridge=",bridge.enabled if is_instance_valid(bridge) else false," material_bound=",ok)
	print(("PASS " if ok else "FAIL ")+"actual optional native Terrain3D receives exact same lithofacies enable, visual-only collision exclusion")
	var sky_ok:bool=is_instance_valid(pilot) and pilot.sky_material.get_shader_parameter("neutral_lower_photo")==true and pilot.sky_material.get_shader_parameter("analytic_sky")==false
	print(("PASS " if sky_ok else "FAIL ")+"actual optional Forward+ photographic sky pilot receives neutral lower hemisphere, analytic mode unchanged")
	quit(int(not(ok and sky_ok)))
