extends SceneTree
## Numeric audit: no visual frame or natural route is inferred from this data.
const EYE:=Vector2(1465.820,-295.769)
const AIM:=Vector2(1451.617,-274.644)
var p:=CalderaRadialRegion.new()
var raw:=PackedFloat32Array()
var failures:=0
func _initialize()->void:call_deferred("run")
func metrics(values:Array[float])->Dictionary:
	values.sort()
	return {"count":values.size(),"p50":values[values.size()/2],"p95":values[int(values.size()*.95)],"p99":values[int(values.size()*.99)],"max":values.back()}
func audit(label:String,center:Vector2,half:int,step:int)->Dictionary:
	var slopes:Array[float]=[];var curv:Array[float]=[];var max_delta:=0.0;var min_h:=INF;var max_h:=-INF
	var worst:=Vector2.ZERO
	for dx in range(-half,half+1,step):
		for dz in range(-half,half+1,step):
			var q:=center+Vector2(dx,dz);var h:=p.height(q.x,q.y)
			var w:=p.height(q.x-step,q.y);var e:=p.height(q.x+step,q.y)
			var n:=p.height(q.x,q.y-step);var s:=p.height(q.x,q.y+step)
			var steep:=maxf(maxf(absf(e-h),absf(w-h)),maxf(absf(n-h),absf(s-h)))/step
			if slopes.is_empty() or steep>max_delta:max_delta=steep;worst=q
			slopes.append(steep);curv.append(maxf(absf(e+w-2*h),absf(n+s-2*h))/float(step*step))
			min_h=minf(min_h,h);max_h=maxf(max_h,h)
	var rec:={"label":label,"spacing":step,"height_range_m":[min_h,max_h],"edge_slope_m_per_m":metrics(slopes),"second_difference_m_per_m2":metrics(curv),"max_slope_site":[worst.x,worst.y]}
	print("DERIVATIVE ",JSON.stringify(rec));return rec
func run()->void:
	var eroded:="--caldera-eroded" in OS.get_cmdline_user_args()
	if eroded:p=CalderaErodedRegion.new()
	p.configure();p.enable_rugged_geology()
	print("PROFILE ","eroded" if eroded else "original rugged")
	print("EYE ",p.height(EYE.x,EYE.y)," AIM ",p.height(AIM.x,AIM.y)," eye_y=254.852 aim_y=227.457")
	p.rugged_geology=false
	audit("camera baseline without rugged 1m posts",EYE.round(),80,1)
	p.rugged_geology=true
	var near_stats:=audit("camera 1m posts",EYE.round(),80,1)
	if eroded and (float(near_stats.edge_slope_m_per_m.p95)>1.5 or float(near_stats.edge_slope_m_per_m.max)>2.5):failures+=1
	audit("camera 8m posts",EYE.snapped(Vector2(8,8)),240,8)
	audit("camera 32m posts",EYE.snapped(Vector2(32,32)),640,32)
	for i in 8:
		for r in [250,650,1050,1500,1850]:
			var q:=p.route_point(r,i,65.0).round()
			audit("sector %d radius %d"%[i,r],q,12,1)
	var bytes:=FileAccess.get_file_as_bytes((CalderaTerrain3DBridge.ERODED_FOLDER if eroded else CalderaTerrain3DBridge.FOLDER)+"height.bin").decompress(512*512*4,FileAccess.COMPRESSION_DEFLATE)
	raw=bytes.to_float32_array()
	var post_error:=0.0;var transpose_error:=0.0;var max_diff:=0.0
	var baked_slopes:Array[float]=[]
	for iz in range(1,511):
		for ix in range(1,511):
			var h:=raw[iz*512+ix]
			if ix%8==0 and iz%8==0:
				var x:=ix*8-2048;var z:=iz*8-2048
				post_error=maxf(post_error,absf(h-p.height(x,z)))
				transpose_error=maxf(transpose_error,absf(h-p.height(z,x)))
			var m:=maxf(absf(h-raw[iz*512+ix+1]),absf(h-raw[(iz+1)*512+ix]))/8.0
			baked_slopes.append(m);max_diff=maxf(max_diff,m)
	print("BAKE ",JSON.stringify({"edge_slopes":metrics(baked_slopes),"sampled_direct_max_error":post_error,"sampled_transposed_max_error":transpose_error}))
	if post_error>.025:failures+=1
	var bridge:=CalderaTerrain3DBridge.new();root.add_child(bridge)
	var mat:=ShaderMaterial.new();var sh:=Shader.new();sh.code="shader_type spatial; uniform bool caldera_clip_enabled=false; uniform vec4 caldera_contact_bounds; uniform vec4 caldera_visual_extent;";mat.shader=sh
	var enabled:=bridge.configure(p,mat)
	print("BRIDGE ",bridge.snapshot())
	if enabled:
		var plugin_post_error:=0.0;var plugin_local_slopes:Array[float]=[];var offset_error:=0.0
		for z in range(-1536,1537,64):
			for x in range(-1536,1537,64):
				var h:=bridge.plugin_height(Vector2(x,z));plugin_post_error=maxf(plugin_post_error,absf(h-p.height(x,z)))
				if not is_finite(h):failures+=1
		for iz in range(185,253):
			for ix in range(400,465):
				var q:=Vector2(ix*8-2048,iz*8-2048);var h:=bridge.plugin_height(q);var e:=bridge.plugin_height(q+Vector2(8,0));var s:=bridge.plugin_height(q+Vector2(0,8))
				plugin_local_slopes.append(maxf(absf(e-h),absf(s-h))/8.0)
				offset_error=maxf(offset_error,absf(h-raw[iz*512+ix]))
		print("PLUGIN ",JSON.stringify({"global_posts_max_error_m":plugin_post_error,"camera_area_posts_max_error_m":offset_error,"camera_area_edge_slopes":metrics(plugin_local_slopes)}))
		if plugin_post_error>.025 or offset_error>.025:failures+=1
	else:failures+=1
	print("GEOMETRY DIAGNOSTIC ",failures," failures")
	quit(failures)
