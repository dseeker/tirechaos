extends SceneTree
# End-to-end campaign without changing score, target health, position, or physics.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n: int) -> void:
	for i in n: await physics_frame
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	var cumulative:=0
	for b in MountainWorld.BIOMES.size():
		check(game.biome==b,"campaign reached intended stage %d"%b)
		var stage_goal: int=MountainWorld.BIOMES[b].target
		var attempt:=0
		while game.biome==b and game.state=="READY" and attempt<5:
			# Standard straight first; heavier tire and modest aim offsets on retries.
			game._select_tire(0 if attempt==0 or not game.unlocked.has(1) else 1)
			game.power_slider.value=8.0 if attempt==0 else 12.0
			game.aim_slider.value=0.0 if attempt<=1 else (-6.0 if attempt%2==0 else 6.0)
			if b==3 and game.unlocked.has(1):
				# Vary legal release headings through the volcanic terrain
				# rather than repeatedly following already-cleared paths.
				game._select_tire(1)
				game.power_slider.value=[14.,14.,14.,13.,12.][attempt]
				game.aim_slider.value=[-12.,0.,12.,-24.,24.][attempt]
			# If real hits/valley points already met the goal on an off-map
			# throw, a player can choose a gentler legal release and let it
			# settle. Never advance on a still-moving body.
			if game.stage_score>=stage_goal:
				game.power_slider.value=game.power_slider.min_value
				game.aim_slider.value=180.0
			game.launch()
			for i in 28800:
				await physics_frame
				if game.state=="RESULTS": break
			attempt+=1
			check(game.state=="RESULTS","stage %d attempt %d terminated"%[b,attempt])
			print("CAMPAIGN stage %d attempt %d: score %d / %d; remaining %d"%[b,attempt,game.stage_score,stage_goal,game.shots])
			if game.state!="RESULTS":break
			if game.stage_score>=stage_goal and not game.run_failed:
				cumulative+=game.stage_score
				check(game.campaign_score==cumulative,"cumulative score conserved")
				check(game.run_stars>=1 and game.run_stars==game.stage_stars[b],"stage %d gets permanent rating"%b)
				game.advance()
				await ticks(3)
				break
			if game.shots<=0:
				check(false,"stage %d exhausted tires"%b)
				break
			var saved: int=game.stage_score
			var destroyed: int=game.impact_count
			game.advance()
			await ticks(3)
			check(game.stage_score==saved and game.impact_count==destroyed,"retry preserves score and damage")
		check(game.biome==(b+1)%MountainWorld.BIOMES.size(),"stage %d cleared"%b)
		var expected:=0
		for i in TireSpec.SPECS.size():
			if TireSpec.UNLOCK_STAGE[i]<=b+1: expected+=1
		check(game.unlocked.size()==expected,"stage %d unlocks only earned tire types"%b)
	print("CAMPAIGN QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
