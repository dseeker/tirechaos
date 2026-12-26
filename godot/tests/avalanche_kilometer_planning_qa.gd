extends SceneTree
func _initialize()->void:call_deferred("run")
func press(g:AvalancheGame,keycode:int)->void:
	var e:=InputEventKey.new();e.keycode=keycode;e.pressed=true
	g._unhandled_input(e)
func run()->void:
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	var ok:=g.select_map(2)
	for i in 3:await physics_frame
	press(g,KEY_3)
	for i in 360:await physics_frame
	var focus:=g.planning_center
	var point:=Vector3(focus.x,g.ground_height(focus.x,focus.y),focus.y)
	var site:=g._pointer_site(g.camera.unproject_position(point))
	ok=ok and focus.x>300.0 and site.distance_to(focus)<1.6
	var before:=g.budget_used
	ok=ok and g.place(0,site.x,site.y) and g.budget_used==before+2
	var saved:=g.layout.duplicate(true)
	ok=ok and g.save_layout()
	g.clear_plan()
	ok=ok and g.load_layout() and saved.size()==g.layout.size()
	if g.layout.size()==saved.size():
		var e:Dictionary=g.layout.back()
		ok=ok and is_equal_approx(e.x,site.x) and is_equal_approx(e.z,site.y)
	press(g,KEY_A)
	ok=ok and g.planning_center.y==-6.0
	print(("PASS" if ok else "FAIL")," actual far-zone camera ray ",site," placed, budgeted, stored and restored layout; pan works")
	quit(0 if ok else 1)
