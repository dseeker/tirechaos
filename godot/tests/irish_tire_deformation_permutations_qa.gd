extends SceneTree
## Actual previously recorded game manifold input, pure rendering regression.
## Never presented as new gameplay, no collision/score source writes.
const DATA:="res://tests/fixtures/irish_tire_deformation_actual_input_213.json"
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	tests+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
## Source engine is the pinned single-precision real_t build. JSON default
## formatting preserves exact binary32 values after native-width decoding;
## promote those recovered native scalar values to GDScript float only after.
## Original input JSON and actual output equality checks remain untouched.
func source_real32(x:Variant)->float:return PackedFloat32Array([float(x)])[0]
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func v4(a:Array)->Vector4:return Vector4(a[0],a[1],a[2],a[3])
func contacts(row:Dictionary)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for j in row.used:out.append({"impulse":source_real32(j.impulse),"normal":v(j.normal),"point":v(j.point)})
	return out
func step(d:TireContactDeformer,row:Dictionary,c:Array[Dictionary])->void:
	var t:Array=row.transform
	var pose:=Transform3D(Basis(v(t[0]),v(t[1]),v(t[2])),v(t[3]))
	d.advance(pose,c,source_real32(row.mass),source_real32(row.gravity),source_real32(row.dt))
func same_record(d:TireContactDeformer,row:Dictionary)->bool:
	var p:=d.snapshot()
	return p.point_a==v(row.actual_deformation_point_a) and p.point_b==v(row.actual_deformation_point_b) and p.a==v4(row.actual_deformation_patch_a) and p.b==v4(row.actual_deformation_patch_b)
func init_tire(active:bool)->TireContactDeformer:
	var runtime:=CareerRuntime.new();runtime.selected_id="child_bike"
	var d:=TireContactDeformer.new();d.configure(runtime.stock_spec(),0);d.deterministic_manifold_order=active
	return d
func _run()->void:
	var raw:=JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary
	ck("actual source receipt and exact captured twins",int(raw.actual_source_artifact)==18358194123 and raw.twins.a.size()==82 and raw.twins.b.size()==82 and int(raw.twins.a[-1].active_step)==213)
	var old:Array[Dictionary]=[]
	var sorted:Array[Dictionary]=[]
	for twin in ["a","b"]:
		var d:=init_tire(false)
		var historical:=true
		for row in raw.twins[twin]:
			step(d,row,contacts(row))
			if not same_record(d,row):
				if historical:print("ACTUAL_LEGACY_DIFF "+JSON.stringify({"twin":twin,"ordinal":row.ordinal,"active_step":row.active_step,"actual":{"point_a":LabTrace.vec(d.snapshot().point_a),"point_b":LabTrace.vec(d.snapshot().point_b),"a":[d.snapshot().a.x,d.snapshot().a.y,d.snapshot().a.z,d.snapshot().a.w],"b":[d.snapshot().b.x,d.snapshot().b.y,d.snapshot().b.z,d.snapshot().b.w]},"prior":{"point_a":row.actual_deformation_point_a,"point_b":row.actual_deformation_point_b,"a":row.actual_deformation_patch_a,"b":row.actual_deformation_patch_b},"source_used":row.used,"source_mass":row.mass,"source_gravity":row.gravity,"source_dt":row.dt,"actual_radius":d.radius,"actual_width":d.width,"actual_compliance":d.compliance,"actual_bead_radius":d.bead_radius}, "", true, true))
				historical=false
		ck("actual prior legacy exact patch output across every source callback "+twin,historical)
		old.append(d.snapshot())
		var corrected:=init_tire(true)
		var sorted_pose:Array[Dictionary]=[]
		for row in raw.twins[twin]:
			var contact_data:=contacts(row);var before:=contact_data.duplicate(true)
			step(corrected,row,contact_data)
			ck("original actual input array untouched "+twin+" "+str(row.ordinal),before==contact_data)
			sorted_pose.append(corrected.snapshot())
		sorted.append({"poses":sorted_pose,"end":corrected.snapshot()})
	ck("prior actual 15 micron legacy difference reproduced",old[0].point_a!=old[1].point_a and absf(old[0].point_a.distance_to(old[1].point_a)-.00001526)<.000001)
	ck("actual full captured twin sorted outputs exact",sorted[0]==sorted[1])
	var perms:Array=[[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]
	var expected:Dictionary=sorted[0].end
	for perm in perms:
		var d:=init_tire(true)
		var rows:Array=raw.twins.a
		for i in range(rows.size()-1):step(d,rows[i],contacts(rows[i]))
		var source:=contacts(rows[-1]);var reordered:Array[Dictionary]=[]
		for index in perm:reordered.append(source[index])
		step(d,rows[-1],reordered)
		ck("all real final-point permutations exact "+str(perm),d.snapshot()==expected)
	print("IRISH_TIRE_DEFORMATION_PERMUTATIONS %d/%d"%[tests-failures,tests]);quit(0 if failures==0 else 1)
