extends SceneTree
# Actual authoritative descent game and real garage Control with actual
# pointer clicks. Inspect the eight selected source classes without bypassing locked selection.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var garage:Control
var output:=""
var indices:Array[int]=[0,1,2,6,7,8,10,12]
func _initialize()->void:call_deferred("run")
func settle(n:=4)->void:
	for i in n:await process_frame
func reveal(c:Control)->void:
	var n:=c.get_parent()
	while is_instance_valid(n):
		if n is ScrollContainer:n.ensure_control_visible(c);await settle(5)
		n=n.get_parent()
func click(c:Control)->void:
	await reveal(c)
	var rect:=c.get_global_rect().intersection(Rect2(Vector2.ZERO,Vector2(root.content_scale_size)))
	if rect.size.x<=1 or rect.size.y<=1:quit(4);return
	var p:=rect.get_center()
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
func snap(name:String)->void:
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join(name+".png"))!=OK:quit(5)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
		if arg=="--pair-half=small":indices.assign([0,1,2,6])
		if arg=="--pair-half=heavy":indices.assign([7,8,10,12])
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);await settle(8)
	game.career.read_only=true
	garage=game.career_panel
	if not garage.visible:garage.toggle()
	await settle(12)
	var proof:Array=[]
	for i in indices:
		await click(garage.rows[i]);await settle(6)
		var id:String=Runtime.Progress.TIRE_IDS[i]
		var studio:Control=garage.hero_studio
		if garage.inspected!=i or not is_instance_valid(studio) or studio.item_id!=id:quit(6);return
		var m:ShaderMaterial=studio.model.material_override
		var tex:Texture2D=m.get_shader_parameter("pair_observed_rubber")
		var atlas:Texture2D=m.get_shader_parameter("tread_atlas")
		var retained:Texture2D=m.get_shader_parameter("class_photo_residual")
		proof.append({"id":id,"equipped":game.career.selected_id,"locked":garage.hero_action.disabled,"actual_mesh":str(studio.model.mesh.get_aabb().size),"source_enabled":m.get_shader_parameter("pair_observed_enabled"),"source":tex.resource_path if tex!=null else "","tread_row":m.get_shader_parameter("pair_tread_row"),"tread_atlas":atlas.resource_path if atlas!=null else "","retained_photo":retained.resource_path if retained!=null else ""})
		await snap("%02d-%s"%[i+1,id])
	var f:=FileAccess.open(output.path_join("actual-garage.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(proof));f.close()
	quit()
