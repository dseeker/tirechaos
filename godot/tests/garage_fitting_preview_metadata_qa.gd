extends SceneTree
# Visual-only metadata is opt-in exclusively for the Studio. Real runtime
# default fitting builder retains no authored transform copy or altered mesh.
const Fittings=preload("res://scripts/tire_fittings.gd")
const Art=preload("res://scripts/career_tire_art.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	for id in Art.LOOK_IDS:
		for level in [1,2]:
			var fitting:=Fittings.id_for_level(id,level)
			var gameplay:=Fittings.build_visual(fitting,id)
			var preview:=Fittings.build_visual(fitting,id,true)
			var a:MultiMeshInstance3D=gameplay.get_child(0)
			var b:MultiMeshInstance3D=preview.get_child(0)
			var poses:Array=b.get_meta("preview_instance_transforms",[])
			check(not a.has_meta("preview_instance_transforms") and poses.size()==b.multimesh.instance_count and poses[0].origin.length()>0.0,"actual gameplay default stores no preview pose metadata "+id+" "+str(level))
			var m1:StandardMaterial3D=a.material_override;var m2:StandardMaterial3D=b.material_override
			check(a.multimesh.instance_count==b.multimesh.instance_count and a.multimesh.mesh.surface_get_arrays(0)==b.multimesh.mesh.surface_get_arrays(0) and m1.albedo_color==m2.albedo_color and m1.metallic==m2.metallic and m1.roughness==m2.roughness,"actual gameplay and preview same primitive vertex/index data, counts, material "+id+" "+str(level))
			gameplay.free();preview.free()
	print("GARAGE FITTING PREVIEW METADATA QA %d assertions, %d failures"%[checks,bad]);quit(1 if bad>0 else 0)
