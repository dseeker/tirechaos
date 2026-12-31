extends SceneTree
## Pure logging fixture only: these are synthetic telemetry records testing
## source ordering and durable sidecar boundaries, not gameplay or solver hits.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func record(body:String,speed:float=2.,p:Array=[1.,2.,3.])->Dictionary:
	return {"body":body,"speed":speed,"position":p}
func rows(path:String)->Array[Dictionary]:
	var list:Array[Dictionary]=[]
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:check(false,"actual readable logger file");return list
	while not file.eof_reached():
		var line:=file.get_line()
		if line.strip_edges().is_empty():continue
		var d:Variant=JSON.parse_string(line)
		if d is Dictionary:list.append(d)
		else:check(false,"actual valid JSONL record")
	file.close()
	return list
func payload_order(trace_rows:Array[Dictionary])->Array[String]:
	var names:Array[String]=[]
	for row in trace_rows:
		if row.event=="contact":names.append(String(row.data.body))
	return names
func normalized(trace_rows:Array[Dictionary])->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var origin:int=trace_rows[0].physics_tick
	for row in trace_rows:
		if row.event in ["session_start","session_end"]:continue
		out.append({"event":row.event,"trial":row.trial,"relative_tick":int(row.physics_tick)-origin,"data":row.data})
	return out
func scenario(first_order:Array[int])->Dictionary:
	var trace:=LabTrace.new();trace.start()
	check(trace.file!=null and trace.fragment_callbacks!=null,"actual canonical and sidecar FileAccess open")
	for id in first_order:trace.write("contact",1,record("Fragment_%d"%id))
	var immediate:=rows(trace.fragment_callback_path)
	check(immediate.size()==4 and payload_order(immediate).size()==3,"actual sidecar immediately durable before canonical flush")
	# No physically scored source involved: deliberate telemetry boundary.
	trace.write("career_hit",1,{"target":"qa-only-telemetry-boundary"})
	trace.write("contact",1,record("Fragment_5"))
	trace.write("contact",1,record("Fragment_4",3.))
	trace.write("contact",1,record("Fragment_7",2.,[1.,2.,4.]))
	trace.write("contact",1,record("Fragment_6"))
	trace.write("contact",2,record("Fragment_9"))
	trace.write("contact",1,record("Fragment_8"))
	var extra:=record("Fragment_11");extra["extra"]="do not canonicalize different payload"
	trace.write("contact",1,extra)
	trace.write("contact",1,record("FarmShelter_00"))
	trace.write("contact",1,record("Fragment_13"))
	await physics_frame
	trace.write("contact",1,record("Fragment_12"))
	trace.write("contact",1,record("Fragment_12"))
	trace.close()
	var canonical:=rows(trace.path)
	var sidecar:=rows(trace.fragment_callback_path)
	var expected:Array[String]=["Fragment_1","Fragment_2","Fragment_3","Fragment_5","Fragment_4","Fragment_7","Fragment_6","Fragment_9","Fragment_8","Fragment_11","FarmShelter_00","Fragment_13","Fragment_12","Fragment_12"]
	check(payload_order(canonical)==expected,"numeric sort only contiguous identical-payload same-tick fragment contacts")
	check(canonical[4].event=="career_hit" and canonical[4].data.target=="qa-only-telemetry-boundary","scored-event telemetry boundary never moved")
	check(canonical[0].event=="session_start" and canonical.back().event=="session_end","canonical exact boundaries")
	var okay:=true
	for i in canonical.size():
		var row:=canonical[i]
		okay=okay and int(row.seq)==i+1 and not row.has("raw_callback_ordinal") and not row.has("raw_monotonic_usec")
		if i>0:okay=okay and int(row.monotonic_usec)>=int(canonical[i-1].monotonic_usec)
	check(okay,"canonical contiguous sequence and real monotonic write time; raw varying metadata remains sidecar only")
	var expected_raw:Array[String]=[]
	for id in first_order:expected_raw.append("Fragment_%d"%id)
	expected_raw.append_array(["Fragment_5","Fragment_4","Fragment_7","Fragment_6","Fragment_9","Fragment_8","Fragment_13","Fragment_12","Fragment_12"])
	check(payload_order(sidecar)==expected_raw and sidecar.back().event=="session_end" and int(sidecar.back().raw_callback_count)==expected_raw.size(),"all original raw eligible callback identities/order retained exactly")
	var side_ok:=true
	var raw_count:=0
	var last_usec:=0
	var first_tick:=int(sidecar[1].physics_tick)
	for row in sidecar:
		if row.event!="contact":continue
		raw_count+=1
		side_ok=side_ok and int(row.raw_callback_ordinal)==raw_count and int(row.raw_monotonic_usec)>=last_usec
		last_usec=int(row.raw_monotonic_usec)
		if raw_count<=3:side_ok=side_ok and int(row.batch_id)==1 and int(row.raw_batch_ordinal)==raw_count
	check(side_ok,"durable raw original ordinal timestamp and contiguous batch mapping")
	check(int(sidecar[sidecar.size()-2].physics_tick)>first_tick,"physics tick boundary preserved despite same payload")
	return {"canonical":normalized(canonical),"sidecar":payload_order(sidecar),"canonical_path":trace.path,"sidecar_path":trace.fragment_callback_path}
func run()->void:
	check(OS.get_environment("IRISH_TRACE_QA_ISOLATED")=="1","pure logging isolated QA")
	check(LabTrace.fragment_contact_id("contact",record("Fragment_2"))==2 and LabTrace.fragment_contact_id("career_hit",record("Fragment_2"))==-1 and LabTrace.fragment_contact_id("contact",record("Fragment_02"))==-1 and LabTrace.fragment_contact_id("contact",record("FarmShelter_00"))==-1,"strict eligibility only exact named fragment contact payload")
	if failures>0:quit(2);return
	var a:Dictionary=await scenario([3,1,2])
	var b:Dictionary=await scenario([2,3,1])
	check(a.canonical==b.canonical and a.sidecar!=b.sidecar and a.canonical_path!=b.canonical_path and a.sidecar_path!=b.sidecar_path,"opposite raw callback orders canonicalize identically but separate real sidecars preserve both")
	print("IRISH_TRACE_CANONICAL_LOGGING_QA ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
