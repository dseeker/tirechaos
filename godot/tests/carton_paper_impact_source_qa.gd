extends SceneTree
const PAPER=preload("res://scripts/carton_paper_impact_fx.gd")
# Source-only compact geometry/material/flag test. No display, no career
# physics or rendered raster acceptance. Actual source route QA is separate.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	# Load actual scene script with normal autoload context, not standalone
	# --check-only descent (which has pre-existing WebStatus autoload lookup).
	var controller:=load("res://scripts/descent.gd") as Script
	ck(is_instance_valid(controller) and controller.can_instantiate(),"actual descent controller resource compiles with autoloads")
	var child:=PAPER.plan(.2075,2.98324698,false,14)
	ck(int(child.count)==13 and float(child.base_m)>.05 and float(child.cap_m)<.093,"child paper budget and bounded real size")
	var giant:=PAPER.plan(2.0,5000.,true,40)
	ck(int(giant.count)==14 and float(giant.cap_m)<=.17001,"web budget and giant artifact cap")
	var meshes:Array[PackedVector3Array]=[]
	for i in 3:
		var mesh:=PAPER.paper_mesh(i,float(child.base_m)*[.68,1.,1.25][i],71+i)
		var repeat:=PAPER.paper_mesh(i,float(child.base_m)*[.68,1.,1.25][i],71+i)
		var arrays:Array=mesh.surface_get_arrays(0);var repeated:Array=repeat.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
		var mat:=mesh.surface_get_material(0) as ShaderMaterial
		ck(mesh.get_surface_count()==1 and vertices.size()==96 and normals.size()==96 and tangents.size()==384,"actual closed bent paper mesh 32 triangles "+str(i))
		var finite:=true
		for v in vertices:finite=finite and v.is_finite()
		for n in normals:finite=finite and n.is_finite() and n.length()>.98
		for t in tangents:finite=finite and is_finite(t)
		ck(finite and vertices==repeated[Mesh.ARRAY_VERTEX] and normals==repeated[Mesh.ARRAY_NORMAL],"finite deterministic source geometry "+str(i))
		var bounds:=mesh.get_aabb().size
		ck(bounds.y>.0026 and bounds.y<bounds.x*.45 and bounds.z>bounds.x*.43 and bounds.x<.0913,"actual thin curved silhouette not box "+str(i))
		ck(is_instance_valid(mat) and mat.shader==CartonSurfaceArt.SHADER and mat.get_shader_parameter("paper_color")==CartonSurfaceArt.COLOR_MAP and mat.get_shader_parameter("paper_normal")==CartonSurfaceArt.NORMAL_MAP and mat.get_shader_parameter("paper_roughness")==CartonSurfaceArt.ROUGH_MAP,"actual photographic PBR source identity "+str(i))
		meshes.append(vertices)
	ck(meshes[0]!=meshes[1] and meshes[1]!=meshes[2] and meshes[0]!=meshes[2],"three actual distinct torn source outlines")
	print("CARTON PAPER SOURCE ",checks," checks, ",failures," failures; no actual native raster or career parity claim")
	quit(int(failures!=0))
