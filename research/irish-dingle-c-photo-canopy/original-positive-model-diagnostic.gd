extends SceneTree
func _initialize()->void:
	var h:=IrishDingleCPhotoSward.new();root.add_child(h)
	var ok:=h._init_catalog()
	var result:Array[Dictionary]=[]
	for role in h.catalog.size():
		var q:Dictionary=h.catalog[role];var tier:int=q.tier;var variant:int=q.variant
		var old:=h._patch_mesh(tier,variant,80 if tier==0 else 32,.5 if tier==0 else 1.)
		var a:Array=q.mesh.surface_get_arrays(0);var b:Array=old.mesh.surface_get_arrays(0)
		var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var nn:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var tt:PackedFloat32Array=a[Mesh.ARRAY_TANGENT];var cc:PackedColorArray=a[Mesh.ARRAY_COLOR];var ii:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var ov:PackedVector3Array=b[Mesh.ARRAY_VERTEX];var ou:PackedVector2Array=b[Mesh.ARRAY_TEX_UV];var on:PackedVector3Array=b[Mesh.ARRAY_NORMAL];var ot:PackedFloat32Array=b[Mesh.ARRAY_TANGENT];var oi:PackedInt32Array=b[Mesh.ARRAY_INDEX]
		var counts:Dictionary={"position":0,"uv":0,"normal":0,"tangent":0,"marker":0,"index":0};var max_norm:=0.;var max_tan:=0.
		var selected:Array=q.hybrid_original_blade_indices
		for j in selected.size():
			var source_index:int=selected[j]
			for i in 10:
				var k:=source_index*10+i;var m:=j*10+i
				counts.position+=int(vv[m]!=ov[k]);counts.uv+=int(uv[m]!=ou[k]);counts.normal+=int(nn[m]!=on[k]);counts.marker+=int(cc[m].r!=0.)
				max_norm=maxf(max_norm,nn[m].distance_to(on[k]))
				for z in 4:
					counts.tangent+=int(tt[m*4+z]!=ot[k*4+z]);max_tan=maxf(max_tan,absf(tt[m*4+z]-ot[k*4+z]))
			for i in 24:counts.index+=int(ii[j*24+i]-j*10!=oi[source_index*24+i]-source_index*10)
		result.append({"role":role,"counts":counts,"max_normal_distance":max_norm,"max_tangent_delta":max_tan,"old_footprint":str(old.footprint),"hybrid_footprint":str(q.footprint)})
	print(JSON.stringify({"source_init":ok,"hybrid":h.hybrid_active,"actual":result}));quit()

