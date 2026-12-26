extends SceneTree
func _initialize()->void:call_deferred("run")
func press(g:AvalancheGame,key:int)->void:
	var e:=InputEventKey.new()
	e.keycode=key;e.pressed=true
	g._unhandled_input(e)
func run()->void:
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	press(g,KEY_3)
	for i in 300:await physics_frame
	var p:=Vector3(64,g.ground_height(64,0),0)
	var site:=g._pointer_site(g.camera.unproject_position(p))
	var ok:=g.planning_center.is_equal_approx(Vector2(64,0)) and site.distance_to(Vector2(64,0))<1.6 and g.phase=="PLANNING"
	press(g,KEY_A)
	ok=ok and g.planning_center.y==-6.0
	press(g,KEY_1)
	ok=ok and g.planning_center==Vector2(10,0) and is_equal_approx(g.orbit_zoom,.38)
	print(("PASS" if ok else "FAIL")," section shortcut, real third-zone ray ",site," and manual pan")
	quit(0 if ok else 1)
