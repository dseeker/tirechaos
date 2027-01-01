extends SceneTree
func _initialize()->void:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=BoxMesh.new();mm.instance_count=1
	var t:=Transform3D(Basis.from_scale(Vector3(1.,2.,3.)),Vector3(4.,5.,6.));mm.set_instance_transform(0,t)
	print(JSON.stringify({"expected":str(t),"actual":str(mm.get_instance_transform(0)),"actual_buffer_n":mm.buffer.size(),"equal":mm.get_instance_transform(0).is_equal_approx(t),"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method()}));quit()

