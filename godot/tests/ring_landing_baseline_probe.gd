extends SceneTree
## Isolated original Ring Toss finite attempt progression. Real launch UI only.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:AdvancedTireTrials=load("res://scenes/ring_toss.tscn").instantiate();root.add_child(g);await ticks(4)
	var bad:=0
	for stage in 8:
		if g.stage!=stage or g.state!=AdvancedTireTrials.State.AIM or g.power!=2. or g.pitch!=20.:bad+=1
		g.timing_hud.set_button.pressed.emit()
		for i in 2000:
			await physics_frame
			if g.state==AdvancedTireTrials.State.RESULT:break
		if g.state!=AdvancedTireTrials.State.RESULT or g.last_result.landed or g.last_result.points!=0:bad+=1
		print("RING_BASELINE_ACTUAL ",JSON.stringify({"stage":stage+1,"result":g.last_result,"button":g.launch_button.text}))
		g.advance();await ticks(4)
	if g.state!=AdvancedTireTrials.State.COMPLETE or g.score!=0:bad+=1
	print("RING BASELINE minimum miss eight-stage old progression failures ",bad);quit(bad)
