extends SceneTree
func sha(a:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(a);return h.finish().hex_encode()
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	if not p.dingle_layered_apron_active or not p.broad_landforms_active:print("FAIL flags");quit(2);return
	var stock:=RegionalLandcoverArt.new()
	p.dingle_layered_apron_active=false;stock.configure(p)
	var larger:=RegionalLandcoverArt.new()
	p.dingle_layered_apron_active=true;larger.configure(p)
	var before:=PackedByteArray();var after:=PackedByteArray();var diffs:Array=[];var max_delta:=0
	for ix in 46:
		for iz in 31:
			var q:=Vector2(float(ix*32-160),float(iz*32-480))
			var a:=stock.image.get_pixelv(Vector2i(((q-stock.lower)/32.).round()))
			var b:=larger.image.get_pixelv(Vector2i(((q-larger.lower)/32.).round()))
			var aa:=PackedByteArray([roundi(a.r*255.),roundi(a.g*255.),roundi(a.b*255.),roundi(a.a*255.)])
			var bb:=PackedByteArray([roundi(b.r*255.),roundi(b.g*255.),roundi(b.b*255.),roundi(b.a*255.)])
			before.append_array(aa);after.append_array(bb)
			if aa!=bb:
				for k in 4:max_delta=maxi(max_delta,absi(aa[k]-bb[k]))
				diffs.append({"xz":[q.x,q.y],"stock":Array(aa),"layered":Array(bb)})
	print("ATLAS_RECEIPT ",JSON.stringify({"old_sha":sha(before),"layered_sha":sha(after),"count":1426,"different":diffs.size(),"max_channel_delta":max_delta,"diff_samples":diffs.slice(0,20),"bounds":[stock.lower,stock.span,larger.lower,larger.span]}))
	quit(0 if before==after else 1)
