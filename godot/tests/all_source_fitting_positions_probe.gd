extends SceneTree
# Actual original fitting pose construction and batched visual resources.
# This probe does not replace the full game fitting and progression suite.
const Art=preload("res://scripts/career_tire_art.gd")
const Fittings=preload("res://scripts/tire_fittings.gd")
func _initialize()->void:
	var rows:Array=[]
	var failed:=0
	var count:=0
	var instances:=0
	for spec in Art.references():
		var id:String=spec.id
		var outline:Array=Art.profile(spec).positive_outer
		var poses:Array=[]
		for level in [1,2]:
			var fitting:=Fittings.id_for_level(id,level)
			var model:=Fittings.build_visual(fitting,id)
			root.add_child(model)
			var ok:=model.get_child_count()==1 and model.find_children("*","CollisionObject3D",true,false).is_empty()
			if ok:
				var batch:MultiMeshInstance3D=model.get_child(0)
				ok=batch.multimesh.mesh!=null and batch.material_override is StandardMaterial3D and batch.multimesh.instance_count>0 and batch.multimesh.instance_count<=600
				if ok:instances+=batch.multimesh.instance_count
			if not ok:failed+=1
			count+=1
			model.free()
			for angle in [0.,1.2,3.8,5.9]:
				var z:=float(spec.width)*.20
				var r:=Fittings._section_radius(spec,z,outline)
				var pose:=Fittings._pose(angle,z,r,Vector3.ONE)
				var valid:=pose.origin.is_finite() and pose.basis.determinant()>0.0 and is_equal_approx(pose.origin.z,z) and is_equal_approx(Vector2(pose.origin.x,pose.origin.y).length(),r) and r<=float(spec.radius) and r>=float(spec.bead_radius)
				if not valid:failed+=1
				poses.append({"level":level,"fitting":fitting,"angle":angle,"radius":r,"pose":str(pose)})
		rows.append({"id":id,"poses":poses,"radius":spec.radius,"width":spec.width,"bead":spec.bead_radius})
	print("ALL SOURCE FITTING POSITIONS ",JSON.stringify(rows))
	print("ALL SOURCE FITTING BATCH ",count," batched visual resources ",instances," instances, ",failed," failures")
	quit(1 if failed>0 else 0)

