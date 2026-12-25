extends SceneTree
## Actual height-post normal image, geometry unchanged. No fake render.
func _initialize()->void:
	var p:=RegionalTerrainScale.new();p.configure(1)
	var baseline:Array[float]=[]
	for x in range(-120,2700,80):
		for z in range(-1080,1100,80):baseline.append(p.collision_height(x,z))
	var art:=RegionalLandcoverArt.new();art.configure(p)
	if art.light_normal_image==null:print("FAIL use --highland-light-normal-field");quit(1);return
	var image:=art.light_normal_image;var same:=true;var sn:=0.0;var pn:=0.0;var count:=0;var valid:=true
	for y in range(1,image.get_height()-1):
		for x in range(1,image.get_width()-1):
			var q:=art.lower+art.span*Vector2(float(x)/(image.get_width()-1),float(y)/(image.get_height()-1))
			if not Rect2(p.minimum,p.dimensions()).has_point(q):continue
			var a:=image.get_pixel(x,y);var b:=image.get_pixel(x+1,y)
			var n:=Vector3(a.r,a.g,a.b)*2.0-Vector3.ONE;var n2:=Vector3(b.r,b.g,b.b)*2.0-Vector3.ONE
			valid=valid and n.is_finite() and n.y>.5 and absf(n.length()-1.0)<.015
			var r:=q+Vector2(art.span.x/float(image.get_width()-1),0)
			pn+=p.normal_at(q.x,q.y).distance_to(p.normal_at(r.x,r.y));sn+=n.distance_to(n2);count+=1
	var i:=0
	for x in range(-120,2700,80):
		for z in range(-1080,1100,80):same=same and baseline[i]==p.collision_height(x,z);i+=1
	var m:=art.material(false);var w:=art.material(true)
	var ni:ImageTexture=m.get_shader_parameter("landcover_light_normals");var wi:ImageTexture=w.get_shader_parameter("landcover_light_normals")
	var bound:bool=ni.get_image().get_data()==image.get_data() and wi.get_image().get_data()==image.get_data() and m.get_shader_parameter("use_highland_light_field") and w.get_shader_parameter("use_highland_light_field")
	print(("PASS " if same else "FAIL ")+"exact physical collision heights unchanged")
	print(("PASS " if valid and count>500 else "FAIL ")+"finite normalized physical slope field across actual playable posts")
	print(("PASS " if bound else "FAIL ")+"exact actual native and web shader texture readback")
	print(("PASS " if sn<pn*.8 else "FAIL ")+"coherent normal field reduces adjacent lighting alias")
	var ok:bool=same and valid and bound and count>500 and sn<pn*.8
	print("HIGHLAND LIGHT FIELD QA ",JSON.stringify({"valid":ok,"image":str(image.get_size()),"playable_samples":count,"point_delta":pn/count,"field_delta":sn/count,"collision_unchanged":same,"native_web_exact_image_binding":bound}))
	quit(0 if ok else 1)
