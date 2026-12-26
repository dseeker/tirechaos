extends SceneTree
## Actual geometry-derived image data used in both runtime shaders, not a mock.
var count:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	count+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+msg)
func sample(art:RegionalLandcoverArt,p:Vector2)->Color:
	var q:=(p-art.lower)/art.span*Vector2(art.image.get_size()-Vector2i.ONE)
	return art.image.get_pixelv(Vector2i(q.round()))
func run()->void:
	var profiles:Array[RegionalTerrainScale]=[IrishRegionalTerrain.new(),RegionalTerrainScale.new()]
	for stage in 2:
		var p:=profiles[stage];p.configure(stage)
		var before:Array[float]=[]
		for k in 9:
			var q:=p.minimum+p.dimensions()*Vector2(float(k%3)/2.0,float(k/3)/2.0)
			before.append(p.collision_height(q.x,q.y))
		var art:=RegionalLandcoverArt.new();var t:=Time.get_ticks_msec();art.configure(p)
		check(art.lower==p.minimum-Vector2.ONE*1600.0 and art.lower+art.span==p.maximum+Vector2.ONE*1600.0,"full actual map and all visual apron corners stage %d"%stage)
		var sums:=Vector4.ZERO;var min_w:=Vector4.ONE;var max_w:=Vector4.ZERO;var bins:=[];var valid:=true
		for k in 4:bins.append(Vector4.ZERO)
		var heights:Array[float]=[]
		for y in 41:
			for x in 41:
				var q:=p.minimum+p.dimensions()*Vector2(float(x)/40.0,float(y)/40.0)
				var col:=sample(art,q);var w:=Vector4(col.r,col.g,col.b,col.a)
				valid=valid and absf(w.x+w.y+w.z+w.w-1.0)<=.009
				sums+=w;min_w=min_w.min(w);max_w=max_w.max(w)
				bins[int(x/11)]+=w
		check(valid,"1681 actual image samples normalized stage %d"%stage)
		check(min_w.x<max_w.x-.12 and min_w.y<max_w.y-.12 and min_w.z<max_w.z-.12 and min_w.w<max_w.w-.07,"all four materials vary significantly across entire actual map stage %d"%stage)
		check(sums.x>30 and sums.y>30 and sums.z>30 and sums.w>12,"all actual materials receive measurable region coverage stage %d"%stage)
		var copy:=RegionalLandcoverArt.new();copy.configure(p)
		check(copy.image.get_data()==art.image.get_data(),"identical repeated map image stage %d"%stage)
		for k in 9:
			var q:=p.minimum+p.dimensions()*Vector2(float(k%3)/2.0,float(k/3)/2.0)
			heights.append(p.collision_height(q.x,q.y))
		check(before==heights,"actual fine collision heights unchanged stage %d"%stage)
		for web in [false,true]:
			var mat:=art.material(web)
			var tex:ImageTexture=mat.get_shader_parameter("landcover_weights")
			check(tex.get_image().get_data()==art.image.get_data(),"exact generated image bound to actual %s shader stage %d"%["web" if web else "native",stage])
			var maps:bool=true
			for param in ["color_0","color_1","color_2","color_3","macro_15","macro_90"]+( [] if web else ["normal_0","normal_1","normal_2","normal_3","orm_0","orm_1","orm_2","orm_3"]):
				var v:Texture2D=mat.get_shader_parameter(param);maps=maps and v!=null and v.get_width()>=1024 and v.get_image().has_mipmaps()
			check(maps,"actual source texture bindings with mipmaps %s stage %d"%["web" if web else "native",stage])
		print("LANDCOVER stage=",stage," image=",art.image.get_size()," mean=",sums/1681.0," minimum=",min_w," maximum=",max_w," x_quarters=",bins," elapsed_ms=",Time.get_ticks_msec()-t)
	print("LANDCOVER QA checks=",count," failures=",failures)
	quit(1 if failures else 0)
