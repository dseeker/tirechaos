extends SceneTree
## Read-only actual READY layout evidence, not an interaction or repair.
## Exact public career scene and real viewport, no hidden launch or stage setter.
var width:=960
var height:=540
func _initialize()->void:call_deferred("run")
func frames(n:=6)->void:
	for i in n:await process_frame
func row(c:Control,view:Rect2)->Dictionary:
	var r:=c.get_global_rect()
	var m:=c.get_combined_minimum_size()
	return {"name":String(c.name),"class":c.get_class(),"parent":String(c.get_parent().name),"text":c.text if c is Label or c is Button else "","visible":c.is_visible_in_tree(),"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"minimum":[m.x,m.y],"in_view":view.grow(1.).encloses(r),"horizontal_flags":c.size_flags_horizontal,"vertical_flags":c.size_flags_vertical}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--execute-career-stock-ready-bounds" not in args:quit(2);return
	for a in args:
		if a.begins_with("--career-stock-ready-width="):width=int(a.trim_prefix("--career-stock-ready-width="))
		elif a.begins_with("--career-stock-ready-height="):height=int(a.trim_prefix("--career-stock-ready-height="))
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(width,height);root.size=Vector2i(width,height)
	await frames(9)
	if change_scene_to_file("res://scenes/descent_next_gen.tscn")!=OK:quit(3);return
	await scene_changed
	var game:Node3D=current_scene
	for i in 1800:
		await process_frame
		if is_instance_valid(game.tire) and game.state=="READY":break
	await frames(12)
	if not is_instance_valid(game.tire) or game.state!="READY":quit(4);return
	var view:=root.get_visible_rect()
	var dock:Control=game.launch_controls
	var line:Control=game.launch_button.get_parent()
	var footer_rows:Array[Dictionary]=[]
	footer_rows.append(row(dock,view))
	for child in dock.find_children("*","Control",true,false):
		if child is Control and child.is_visible_in_tree():footer_rows.append(row(child,view))
	var before:Dictionary={"stage":game.biome,"profile":game.world.regional_profile.get_script().resource_path if game.world.regional_profile!=null else "legacy","radial":game._radial_launch(),"state":game.state,"shots":game.shots,"run":game.run_id,"aim":game.aim_slider.value,"power":game.power_slider.value,"frozen":game.tire.freeze,"score":game.stage_score}
	var result:Dictionary={"viewport":[view.size.x,view.size.y],"actual":before,"dock":row(dock,view),"line":row(line,view),"launch":row(game.launch_button,view),"aim":row(game.aim_slider,view),"power":row(game.power_slider,view),"help":row(game.controls,view),"timing":row(game.timing_button,view),"timing_row":row(game.timing_button.get_parent(),view),"top_nav":row(root.get_node("ModeNavigation").main_menu_button,view),"visible_descendants":footer_rows,"is_instrument_active":bool(game.call("career_launch_review_active")) if game.has_method("career_launch_review_active") else false,"native_raster_proven":false}
	print("CAREER STOCK READY ACTUAL BOUNDS ",JSON.stringify(result))
	# Keep the real inherited red visible: if the original launch is outside
	# the actual viewport, do not click or replace it with a keyboard route.
	quit(0 if bool(result.launch.in_view) else 1)
