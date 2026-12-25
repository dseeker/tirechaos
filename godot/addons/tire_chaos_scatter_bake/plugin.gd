@tool
extends EditorPlugin
var jobs:Dictionary={}
func _enter_tree()->void:
	add_tool_menu_item("Bake Irish meadow: Web",_start.bind("web"))
	add_tool_menu_item("Bake Irish meadow: Desktop low",_start.bind("low"))
	add_tool_menu_item("Bake Irish meadow: Desktop high",_start.bind("high"))
	add_tool_menu_item("Bake regional Irish meadow: Web",_start.bind("web",true))
	add_tool_menu_item("Bake regional Irish meadow: Desktop low",_start.bind("low",true))
	add_tool_menu_item("Bake regional Irish meadow: Desktop high",_start.bind("high",true))
	add_tool_menu_item("Bake volcanic biome profiles",_start_caldera)
	set_process(true)
func _exit_tree()->void:
	remove_tool_menu_item("Bake Irish meadow: Web")
	remove_tool_menu_item("Bake Irish meadow: Desktop low")
	remove_tool_menu_item("Bake Irish meadow: Desktop high")
	remove_tool_menu_item("Bake regional Irish meadow: Web")
	remove_tool_menu_item("Bake regional Irish meadow: Desktop low")
	remove_tool_menu_item("Bake regional Irish meadow: Desktop high")
	remove_tool_menu_item("Bake volcanic biome profiles")
func _start(profile:String,regional:=false)->void:
	for pid in jobs:
		if jobs[pid]==profile:
			print("Meadow bake already running: ",profile)
			return
	var path:="res://assets/irish_surface/meadow_bake_"+("regional_" if regional else "")+profile+".res"
	# SceneTree tool runs with the actual game initialization; editor itself
	# never spawns game actors or modifies their collisions/save state.
	var args:=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","tools/bake_meadow_scatter.gd","--","--profile="+profile,"--out="+path,"--capture-mode","--low-quality","--scatter-live"])
	if regional:args.append("--irish-scale")
	var pid:=OS.create_process(OS.get_executable_path(),args)
	if pid<0:push_error("Unable to start meadow baker")
	else:jobs[pid]=profile;print("Meadow bake started, profile=",profile)
func _start_caldera()->void:
	if "Caldera" in jobs.values():return
	var args:=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","tools/bake_caldera_biome.gd"])
	var pid:=OS.create_process(OS.get_executable_path(),args)
	if pid<0:push_error("Unable to start volcanic biome baker")
	else:jobs[pid]="Caldera";print("Volcanic biome bake started")
func _process(_dt:float)->void:
	for pid in jobs.keys():
		if OS.is_process_running(pid):continue
		var code:=OS.get_process_exit_code(pid)
		print("Meadow bake finished: ",jobs[pid]," exit=",code)
		jobs.erase(pid)
		get_editor_interface().get_resource_filesystem().scan()
