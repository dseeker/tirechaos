extends SceneTree
## Actual pure source visual mesh audit. These dimensions/panel positions are
## the exact existing CareerLightCarton constants and six-panel algorithm;
## separate real game integration verifies actual body/shape/score identity.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(x:Vector3)->Array:return [x.x,x.y,x.z]
func panels(dim:Vector3)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for axis in 3:
		var sz:=dim;sz[axis]=.003
		for other in range(axis):sz[other]-=.006
		for sign_value:float in [-1.,1.]:
			var offset:=Vector3.ZERO;offset[axis]=sign_value*(dim[axis]-.003)*.5
			out.append({"size":sz,"offset":offset})
	return out
func audit(mesh:ArrayMesh,size:Vector3,offset:Vector3,released:bool,tape:bool)->Dictionary:
	var arr:Array=mesh.surface_get_arrays(0)
	var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var cols:PackedColorArray=arr[Mesh.ARRAY_COLOR]
	var tangents:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT]
	var expected_half:=size*.5
	var actual_min:=Vector3.INF;var actual_max:=-Vector3.INF
	var finite:=true;var inside:=true;var winding:=true;var degenerate:=0;var outside_faces:=0;var inside_faces:=0;var edge_faces:=0;var normal_issue:=0
	for i in points.size():
		var p:=points[i];actual_min=actual_min.min(p);actual_max=actual_max.max(p)
		finite=finite and p.is_finite() and normals[i].is_finite()
		inside=inside and absf(p.x)<=expected_half.x+.0000001 and absf(p.y)<=expected_half.y+.0000001 and absf(p.z)<=expected_half.z+.0000001
		if absf(normals[i].length()-1.)>.0001:normal_issue+=1
	for f in tangents:finite=finite and is_finite(f)
	for i in range(0,points.size(),3):
		var face:Vector3=(points[i+1]-points[i]).cross(points[i+2]-points[i])
		if face.length_squared()<=1.e-16:degenerate+=1
		if face.dot(normals[i])>=0.:winding=false
		if cols[i].g>.5:edge_faces+=1
		elif cols[i].r>.5:outside_faces+=1
		else:inside_faces+=1
	var bounds:=mesh.get_aabb()
	var expected_inside:=absf(bounds.size.x-size.x)<.000001 and absf(bounds.size.y-size.y)<.000001 and absf(bounds.size.z-size.z)<.000001 and bounds.get_center().length()<.000001
	var fragment_shape:=BoxShape3D.new();fragment_shape.size=Vector3(maxf(.006,size.x-.001),maxf(.006,size.y-.001),maxf(.006,size.z-.001))
	var excess:=bounds.size*.5-fragment_shape.size*.5
	var fit:=maxf(excess.x,maxf(excess.y,excess.z))<=.0005001
	return {"finite":finite,"inside":inside,"actual_min":v(actual_min),"actual_max":v(actual_max),"actual_size":v(bounds.size),"actual_center":v(bounds.get_center()),"triangles":points.size()/3,"all_outward_winding":winding,"degenerate":degenerate,"normal_issues":normal_issue,"actual_visual_outside_triangles":outside_faces,"actual_visual_inside_triangles":inside_faces,"actual_edge_triangles":edge_faces,"exact_original_aabb":expected_inside,"inherited_fragment_collider_fit":fit,"fragment_visual_overhang_m":v(excess),"tangents":tangents.size()}
func run()->void:
	ck("optional new SVG is genuinely unloaded before feature material use",IrishStarterCartonArt._ink_map==null and not ResourceLoader.has_cached(IrishStarterCartonArt.INK_PATH))
	var rows:Array=[]
	for dims in [Vector3(.44,.070,.68),Vector3(.44,.16,.68)]:
		for panel in panels(dims):
			var size:Vector3=panel.size;var offset:Vector3=panel.offset
			var intact:=IrishStarterCartonArt.mesh(size,offset,21,false)
			var frag:=IrishStarterCartonArt.mesh(size,offset,21,true)
			var again:=IrishStarterCartonArt.mesh(size,offset,21,true)
			for value in [false,true]:
				var mesh:ArrayMesh=frag if value else intact
				var q:=audit(mesh,size,offset,value,false)
				q["source_panel_size"]=v(size);q["source_panel_offset"]=v(offset);q["original_box_dimensions"]=v(dims);q["released"]=value
				rows.append(q)
				ck("actual source panel exact bounds and finite outward winding "+str(dims)+str(offset)+str(value),q.finite and q.inside and q.exact_original_aabb and q.all_outward_winding and q.degenerate==0 and q.normal_issues==0 and q.inherited_fragment_collider_fit and q.actual_visual_outside_triangles==18 and q.actual_visual_inside_triangles==18 and q.actual_edge_triangles==36 and q.tangents==q.triangles*3*4)
			var ia:Array=intact.surface_get_arrays(0);var fa:Array=frag.surface_get_arrays(0);var repeat:Array=again.surface_get_arrays(0)
			ck("released actual visual nicks differ inside inherited envelope, deterministic "+str(dims)+str(offset),ia[Mesh.ARRAY_VERTEX]!=fa[Mesh.ARRAY_VERTEX] and fa[Mesh.ARRAY_VERTEX]==repeat[Mesh.ARRAY_VERTEX])
	var tape_size:=Vector3(.064,.001,.67)
	var tape:=IrishStarterCartonArt.mesh(tape_size,Vector3(0.,.0355,0.),21,false,true)
	var tq:=audit(tape,tape_size,Vector3(0.,.0355,0.),false,true)
	ck("actual tape unchanged original metric box envelope and no external logo",tq.finite and tq.inside and tq.exact_original_aabb and tq.all_outward_winding and tq.degenerate==0 and tq.actual_visual_outside_triangles==0)
	var mats:Array=[]
	for i in 4:
		var m:=IrishStarterCartonArt.material(i,false);mats.append(m)
		ck("actual original photo source material and deterministic variant "+str(i),m.shader==IrishStarterCartonArt.SHADER and m.get_shader_parameter("paper_color")==IrishStarterCartonArt.COLOR_MAP and m.get_shader_parameter("paper_normal")==IrishStarterCartonArt.NORMAL_MAP and m.get_shader_parameter("paper_roughness")==IrishStarterCartonArt.ROUGH_MAP and m.get_shader_parameter("variant")==i and m.get_shader_parameter("produce_ink")==IrishStarterCartonArt.ink_map())
	ck("actual exact imported new SVG cached only on material request",IrishStarterCartonArt._ink_map!=null and ResourceLoader.has_cached(IrishStarterCartonArt.INK_PATH) and IrishStarterCartonArt.ink_map()==mats[0].get_shader_parameter("produce_ink") and FileAccess.get_sha256(IrishStarterCartonArt.INK_PATH)=="2e225615aa61026bc5629aaff9cb7b3ff2caa00822eef348b8684fc20a287775")
	ck("actual original cardboard photo source sha",FileAccess.get_sha256("res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg")=="fe21687752fde80f9738d8a9609df1f2cfbeede343507963932a49f9527b336f" and FileAccess.get_sha256("res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg")=="911bd808638272c671c250c22d17ce338c2a293439ca60d645c73295a8b6f87a" and FileAccess.get_sha256("res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg")=="915fca7319a44c4dd436d30a34373b59ae7450fa2d0526428903c65aece1bf6c")
	print("IRISH_STARTER_CARTON_VISUAL_GEOMETRY "+JSON.stringify({"checks":checks,"failures":failures,"actual_panels":rows,"actual_tape":tq,"source_geometry_only":true,"real_gameplay_physics_claim":false}))
	print("IRISH_STARTER_CARTON_VISUAL_GEOMETRY_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
