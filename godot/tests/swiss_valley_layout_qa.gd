extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.build()
	var l:=SwissLandmarks.new();root.add_child(l);l.configure(w,false)
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	for b in l.buildings:
		ctx.update(("%s:%s:%f"%[b.name,b.position,b.rotation.y]).to_utf8_buffer())
		for child in b.get_children():
			if child is CollisionShape3D:
				var s:Shape3D=child.shape
				ctx.update((str(s.get_class())+str(child.position)).to_utf8_buffer())
				if s is BoxShape3D:ctx.update(str(s.size).to_utf8_buffer())
				if s is ConvexPolygonShape3D:ctx.update(str(s.points).to_utf8_buffer())
	var roots:=0;var bad:=0
	for k in l.tree_sites:
		for site in l.tree_sites[k]:
			ctx.update(("%s:%s:%.6f:%.6f"%[site.id,site.p,site.height,site.radius]).to_utf8_buffer())
			roots+=1
			var h:=w.absolute_elevation(site.p.x,site.p.z)
			if h<1080.0 or h>2120.01 or w.normal_at(site.p.x,site.p.z).y<.759:bad+=1
			for v in SwissTerrain.VALLEYS:
				if Vector2(site.p.x,site.p.z).distance_to(w.local_from_lv95(v.lv95))<134.99:bad+=1
	print("SWISS VALLEY LAYOUT mode ",l.enhanced_visual," hash=",ctx.finish().hex_encode()," structures=",l.buildings.size()," roots=",roots," invalid=",bad)
	quit(0 if bad==0 else 1)
