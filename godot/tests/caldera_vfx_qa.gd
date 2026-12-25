extends SceneTree
# Actual Jolt contact in the unmodified lava gameplay band, with cosmetic
# component driven by actual sustained heat. No fake damage event.
var assertions:=0
var failures:=0
var game:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await ticks(3)
	game.load_stage(3,true)
	await ticks(3)
	var fx:CalderaVFX=game.world.caldera_vfx
	check(is_instance_valid(fx),"Caldera owns visual-only effect component")
	check(fx.particle_cap==96 or fx.particle_cap==32,"bounded native or Compatibility particle pool")
	check(not is_instance_valid(fx.haze) if fx.low_budget else is_instance_valid(fx.haze),"native-only haze with Web fallback")
	check(fx.get_child_count()==(2 if fx.low_budget else 3),"no gameplay or collision nodes in effect component")
	game.launch()
	await ticks(2)
	var x:=42.0
	var z:=8.0+2.0*sin(x*.14)
	game.tire.position=Vector3(x,game.world.height(x,z)+.42,z)
	game.tire.linear_velocity=Vector3.ZERO
	game.tire.angular_velocity=Vector3.ZERO
	await ticks(25)
	check(game.heat>0.0 and game.heat<.9,"normal continuous contact increases existing heat")
	check(fx.char_damage>0.0 and fx.char_damage<1.0,"heat-driven charring progresses")
	check(fx.contact_splashes>0 and fx.smoke_emitted>0,"contact emits molten splash and rising hot smoke")
	check(fx.bubble_bursts>0,"ambient lava vents erupt without gameplay contacts")
	check(fx.particles.size()<=fx.particle_cap,"visual population remains bounded")
	# Keep the fixture in contact until the overheat threshold is crossed.
	# It must not end the run or freeze a still-moving tire.
	for i in 220:
		if game.heat>.9:break
		await physics_frame
	check(game.heat>.9 and game.heat_warning and game.state=="RUNNING" and not game.tire.freeze,"overheat is visible without prematurely stopping the run")
	await ticks(5)
	check(is_equal_approx(fx.char_damage,1.0) and is_equal_approx(fx.heat_level,1.0),"fully charred at actual overheat")
	check(is_equal_approx(float(game.rubber.get_shader_parameter("thermal_char")),1.0),"material records actual thermal state")
	check(game.replay_samples.back().has("thermal"),"replay records heat and charring")
	game._apply_frame(game.replay_samples.front())
	check(float(game.rubber.get_shader_parameter("thermal_char"))<1.0,"replay restores early tire material")
	game._apply_frame(game.replay_samples.back())
	check(is_equal_approx(float(game.rubber.get_shader_parameter("thermal_char")),1.0),"replay restores final material")
	# End only this fixture explicitly before exercising reset.
	if game.state=="RUNNING":game._finish("QA RESET")
	game.prepare()
	await ticks(2)
	check(fx.char_damage==0.0 and fx.heat_level==0.0 and fx.contact_splashes==0,"next attempt resets thermal damage")
	game.load_stage(0,true)
	await ticks(2)
	check(not is_instance_valid(game.world.caldera_vfx),"other biomes do not allocate volcanic effects")
	print("CALDERA VFX QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures else 0)
