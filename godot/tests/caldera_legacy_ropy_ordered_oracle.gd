extends SceneTree
## Independent prior-source field oracle. Only original Caldera classes.
## No thermal helper, material mutation, renderer, scene or tire.
func _initialize()->void:call_deferred("run")
func run()->void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ropy-oracle-output="):path=arg.trim_prefix("--ropy-oracle-output=")
	assert(not path.is_empty())
	var profile:=CalderaErodedRegion.new();profile.configure(3)
	var points:Dictionary={}
	for z in range(-2240,2241,20):
		for x in range(-2240,2241,20):points[Vector2i(x,z)]=true
	for pool:Vector4 in CalderaRadialRegion.RADIAL_POOLS:
		for z in range(floori(pool.y-pool.w-4),ceili(pool.y+pool.w+4),3):
			for x in range(floori(pool.x-pool.z-4),ceili(pool.x+pool.z+4),3):points[Vector2i(x,z)]=true
	var raw:=HashingContext.new();raw.start(HashingContext.HASH_SHA256)
	var sdf_rows:Array[Dictionary]=[];var field_rows:Array[Dictionary]=[];var outside:=0;var inside:=0;var emissive:=0
	var coords:Array[Vector2i]=[]
	for p:Vector2i in points:coords.append(p)
	for pi:Vector2i in coords:
		var p:=Vector2(pi);var sdf:=profile.lava_signed_distance(p.x,p.y)
		sdf_rows.append({"x":pi.x,"z":pi.y,"sdf":sdf})
		if sdf>=0.0:outside+=1;continue
		inside+=1
		var pairs:=[[0.,.035],[3.5,.15],[16.,.9]]
		for i in pairs.size():
			var pair:Array=pairs[i]
			var field:=CalderaLavaArt.ropy_field(p,sdf,pair[0],pair[1])
			raw.update(var_to_bytes(field))
			var components:=PackedFloat32Array([field.x,field.y,field.z,field.w])
			field_rows.append({"x":pi.x,"z":pi.y,"pair":i,"clock":pair[0],"footprint":pair[1],"f32_le_hex":components.to_byte_array().hex_encode(),"values":[field.x,field.y,field.z,field.w]})
			emissive+=int(field.x>0.)
	assert(points.size()==53854 and inside==2236 and outside==51618 and emissive==2979 and field_rows.size()==6708)
	# Sort explicitly by integer coordinates then pair index; preserve exact packed
	# single precision bytes separately from legacy insertion-order Variant hash.
	sdf_rows.sort_custom(func(a,b):return a.z<b.z if a.z!=b.z else a.x<b.x)
	field_rows.sort_custom(func(a,b):return a.z<b.z if a.z!=b.z else (a.x<b.x if a.x!=b.x else a.pair<b.pair))
	var ordered:={
		"points":points.size(),"inside":inside,"outside":outside,"emissive":emissive,
		"rows":field_rows,"sdf_rows":sdf_rows,
		"legacy_variant_insertion_sha256":raw.finish().hex_encode()
	}
	var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(ordered)+"\n");f.close()
	print("CALDERA LEGACY ROPY INDEPENDENT ",JSON.stringify({"points":points.size(),"inside":inside,"outside":outside,"emissive":emissive,"rows":field_rows.size(),"legacy_variant_insertion_sha256":ordered.legacy_variant_insertion_sha256,"no_candidate_module":true}))
	quit(0)
