extends SceneTree
# Actual C terrain/habitat source and new native material atlas. No game,
# physics, renderer, or source geometry modification.
var errors:Array[String]=[]
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:errors.append(label)
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0)
	var h:=IrishDingleCSurfaceHabitat.new()
	if not p.actual_dingle_c_active or not h.configure(p):print("FAIL actual C terrain/habitat source ",h.source_failure);quit(2);return
	var m:=IrishDingleCSurfaceMaterial.new()
	var requested:=ExperimentalFeatures.runtime_requested(m.ID)
	var ok:=m.configure(p,h)
	if not requested:
		check(not ok and m.atlas==null and not m.source_ok,"explicit material OFF no source allocation")
		print("IRISH_DINGLE_C_MATERIAL_SOURCE ",JSON.stringify({"checks":checks,"errors":errors,"active":false,"actual_source":true,"native_raster":false}))
		quit(0 if errors.is_empty() else 1);return
	if not ok:print("FAIL actual C source material");quit(3);return
	var im:=m.atlas
	check(im.get_format()==Image.FORMAT_RGBAF and im.get_size()==m.SIZE,"exact RGBAF data atlas")
	var posts_bad:=0;var cells_bad:=0;var fields_bad:=0;var macro_bad:=0
	var max_field_error:=0.
	for x in 721:
		for z in 481:
			var q:=p.minimum+Vector2(x*2,z*2);var data:=im.get_pixel(x,z)
			if int(data.r)!=p.class_at(q) or data.g!=p.height(q.x,q.y):posts_bad+=1
	for x in 720:
		for z in 480:
			var q:=p.minimum+Vector2(x*2+1,z*2+1);var actual:=h.source_support(q);var data:=im.get_pixel(x,z+481)
			if int(data.r)!=int(actual.get("source_class",0)) or int(data.a)!=int(actual.get("source_oid",0)):cells_bad+=1
	for x in 181:
		for z in 121:
			var q:=p.minimum+Vector2(x*8,z*8);var actual:=h.sample_field_type(q);var data:=im.get_pixel(x,z+961)
			var err:=actual.distance_to(Vector3(data.r,data.g,data.b));max_field_error=maxf(max_field_error,err)
			if err>1.e-6:fields_bad+=1
	var source_macro:=h.macro_atlas()
	for x in 144:
		for z in 96:
			var actual:=source_macro.get_pixel(x,z);var data:=im.get_pixel(x,z+1082)
			if absf(actual.r-data.r)>1.e-7 or absf(actual.g-data.g)>1.e-7 or absf(actual.b-data.b)>1.e-7 or actual.a!=data.a:macro_bad+=1
	check(posts_bad==0,"346801 native physical source post identity")
	check(cells_bad==0,"345600 actual source same polygon cell identity")
	check(fields_bad==0,"21901 exact actual source field weights")
	check(macro_bad==0,"13824 exact actual macro source values")
	var actual_wet:=0;var shader_wet:=0;var false_wet:=0;var missing_wet:=0;var wet_max_margin:=0.
	var pond_records:=PackedFloat32Array()
	for key in p.pond_triangles:
		var id:=int(key);var ci:=floori(float(id)/2.0);var x:=floori(float(ci)/480.0);var z:=ci%480;var tri:=id%2
		var cell:=im.get_pixel(x,z+481);var site:=int((cell.g if tri==0 else cell.b))-1
		check(site==int(p.pond_triangles[id]),"actual pond recipe identity")
		var base:=p.minimum+Vector2(x,z)*2.
		for u_i in range(1,20):
			for v_i in range(1,20):
				var u:=float(u_i)/20.;var v:=float(v_i)/20.
				if int(u+v>1.)!=tri:continue
				var sample:=base+Vector2(u,v)*2.
				var a:float=im.get_pixel(x,z).g;var b:float=im.get_pixel(x+1,z).g;var c:float=im.get_pixel(x,z+1).g;var d:float=im.get_pixel(x+1,z+1).g
				var altitude:=a+(b-a)*u+(c-a)*v if tri==0 else d+(c-d)*(1.-u)+(b-d)*(1.-v)
				var level:float=m.pond_levels[site]
				var wet:=p.water_site_at(sample.x,sample.y)==site
				var draw_wet:=altitude<level-.025-.00005
				pond_records.append_array(PackedFloat32Array([sample.x,sample.y,float(site),1.0 if wet else 0.0,level]))
				if wet:actual_wet+=1
				if draw_wet:shader_wet+=1
				if draw_wet and not wet:false_wet+=1
				if wet and not draw_wet:missing_wet+=1;wet_max_margin=maxf(wet_max_margin,level-.025-altitude)
	check(false_wet==0,"conservative actual authored pond shading zero dry leaks")
	check(wet_max_margin<=.00006,"potential boundary exclusion within conservative source margin")
	var stream_wet:=0;var stream_invalid:=0;var stream_keys:=0
	if p.has_method("stream_triangle_keys") and p.has_method("water_triangle_recipe"):
		var keys:Array=p.call("stream_triangle_keys");stream_keys=keys.size()
		for key in keys:
			var id:=int(key);var ci:=floori(float(id)/2.0);var x:=floori(float(ci)/480.0);var z:=ci%480;var tri:=id%2
			var recipe:Dictionary=p.call("water_triangle_recipe",x,z,tri)
			var cell:=im.get_pixel(x,z+481);var site:=int((cell.g if tri==0 else cell.b))-1
			if recipe.is_empty() or site!=int(recipe.get("site",-1)) or site<2:stream_invalid+=1;continue
			for poly:PackedVector2Array in recipe.polygons:
				var center:=Vector2.ZERO
				for point in poly:center+=point
				center/=float(poly.size())
				if p.water_site_at(center.x,center.y)!=site or p.class_at(center)!=16:stream_invalid+=1
				else:stream_wet+=1
	check(stream_keys==m.stream_recipe_count and stream_invalid==0,"actual C stream native recipe identity and source class16")
	var receipt:=m.receipt.duplicate(true)
	receipt.merge({"active":true,"checks":checks,"errors":errors,"post_mismatch":posts_bad,"support_mismatch":cells_bad,"field_mismatch":fields_bad,"max_field_error":max_field_error,"macro_mismatch":macro_bad,"actual_pond_wet":actual_wet,"material_pond_wet":shader_wet,"material_pond_false_wet":false_wet,"material_pond_conservative_exclusion":missing_wet,"max_excluded_wet_margin":wet_max_margin,"actual_stream_triangle_keys":stream_keys,"actual_stream_source_polygon_centroids":stream_wet,"actual_stream_mismatches":stream_invalid,"native_raster":false},true)
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--c-material-proof-dir="):out=arg.trim_prefix("--c-material-proof-dir=")
	if not out.is_empty():
		if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(4);return
		var file:=FileAccess.open(out.path_join("atlas.rgba32f"),FileAccess.WRITE);file.store_buffer(im.get_data());file.close()
		file=FileAccess.open(out.path_join("actual-pond-rows.f32"),FileAccess.WRITE);file.store_buffer(pond_records.to_byte_array());file.close()
		file=FileAccess.open(out.path_join("source.json"),FileAccess.WRITE);file.store_string(JSON.stringify(receipt));file.close()
	print("IRISH_DINGLE_C_MATERIAL_SOURCE ",JSON.stringify(receipt))
	quit(0 if errors.is_empty() else 1)
