extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	if not ok:failures.append(label)
func _initialize()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0)
	var args:=OS.get_cmdline_user_args()
	var expected:bool="--irish-actual-dingle-c-review" in args and not "--no-irish-actual-dingle-c-review" in args
	check(p.loaded==expected,"selection negative wins")
	if expected and p.loaded:
		var pond:bool="--irish-actual-dingle-c-authored-ponds" in args and not "--no-irish-actual-dingle-c-authored-ponds" in args
		check(p.authored_pond_active==pond,"separate authored pond negative wins")
		var max_post:=0.0;var max_seam:=0.0;var max_face:=0.0;var source_streams:=0;var all_pond_wet:=0
		for i in 721:
			for j in 481:
				var x:float=-160+i*2;var z:float=-480+j*2
				var h:=p.height(x,z);max_post=maxf(max_post,absf(h-p.heights[i*481+j]))
				if p.mapped_stream_at(Vector2(x,z)):source_streams+=1
				if p.water_site_at(x,z)>=0:all_pond_wet+=1
				if (i==0 or i==720) and j%4==0 or (j==0 or j==480) and i%4==0:
					var f:Vector2=(Vector2(x,z)-p.APRON_MIN)/8.0
					max_seam=maxf(max_seam,absf(h-p.apron[int(f.x)*375+int(f.y)]))
		for i in range(0,720,7):
			for j in range(0,480,7):
				var x:float=-160+i*2;var z:float=-480+j*2;var a:=p.heights[i*481+j];var b:=p.heights[(i+1)*481+j];var c:=p.heights[i*481+j+1];var d:=p.heights[(i+1)*481+j+1]
				max_face=maxf(max_face,maxf(absf(p.collision_height(x+.5,z+.75)-(a+(b-a)*.25+(c-a)*.375)),absf(p.collision_height(x+1.5,z+1.75)-(d+(c-d)*.25+(b-d)*.125))))
		check(max_post==0.0,"all 346801 actual source posts exact")
		check(max_seam==0.0,"coherent apron source boundary exact")
		check(max_face<.00001,"actual triangle diagonal interpolation")
		check(source_streams==2602,"mapped streams class exact")
		check(all_pond_wet==(23 if pond else 0),"authored wet source posts")
		p.enable_dense_geometry();check(p.fine_spacing_m==2 and not p.dense_geometry,"no invented terrain")
		var mesh_faces:=0
		if pond:
			for k in 2:
				var m:=p.pond_mesh(k);var faces:=m.get_faces();mesh_faces+=faces.size()/3
				for i in range(0,faces.size(),3):
					var q:Vector3=(faces[i]+faces[i+1]+faces[i+2])/3.0
					check(p.water_site_at(q.x,q.z)==k,"visible pond face canonical wet")
		print("DINGLE_C_SOURCE ",JSON.stringify({"posts":346801,"max_post":max_post,"max_seam":max_seam,"max_face":max_face,"mapped_streams":source_streams,"pond":pond,"pond_wet_posts":all_pond_wet,"pond_faces":mesh_faces,"height_sha":p.source_height_sha,"class_sha":p.source_class_sha,"apron_sha":p.source_apron_sha}))
	print("DINGLE_C_GATE ",JSON.stringify({"active":p.loaded,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
