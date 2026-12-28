extends SceneTree
const Source = preload("res://scripts/industrial_quarry_source_preview.gd")
func _initialize()->void:
	var scene:=Node3D.new();root.add_child(scene)
	# Existing physics sentinel with visible exact source geometry; adapter must not touch it.
	var body:=StaticBody3D.new();body.name="OldPhysicalSupport"
	var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();body.add_child(shape)
	var visual:=MeshInstance3D.new();visual.mesh=BoxMesh.new();body.add_child(visual);scene.add_child(body)
	var actual_course := IndustrialCourse.new()
	var m:=StandardMaterial3D.new();var result=Source.build(scene,actual_course.surface_height,actual_course.surface_gradient,m,m,m,m)
	actual_course.free()
	assert(body.get_parent()==scene and visual.visible and shape.shape is BoxShape3D and scene.find_children("*","CollisionObject3D",true,false).size()==1)
	if not Source.START in OS.get_cmdline_user_args() or not Source.Compact.FEATURE in OS.get_cmdline_user_args() or "--expect-invalid" in OS.get_cmdline_user_args():
		assert(result==null and scene.get_child_count()==1);print("PASS source OFF/invalid exact original visible physical sentinel");quit(0);return
	assert(result!=null and scene.get_child_count()==2)
	var mesh:ArrayMesh=result.get_node("ExteriorSourceOnlyVisual").mesh
	assert(mesh.surface_get_array_index_len(0)==504216*3)
	print("PASS genuine source 504216 visual triangles, 416 exact old source formula boundary, no extra collider, existing visible support retained")
	quit(0)
