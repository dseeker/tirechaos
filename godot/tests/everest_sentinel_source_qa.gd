extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var actual:=EverestSentinelArt.load_textures()
	if "--everest-sentinel-art" not in OS.get_cmdline_user_args():
		print("PASS optional source disabled default: ",actual.size()==0);quit(0 if actual.size()==0 else 1);return
	var loaded:=actual.size()==2
	if not loaded:
		print("PASS optional missing/corrupt source fail closed");quit(2);return
	if not EverestExterior.load_source():quit(3);return
	var r:=0.;var n:=0.;var d:=0.;var count:=0
	for i in 257:
		var t:float=-3840.+i*30.0
		for q in [Vector2(t,-3840),Vector2(t,3840),Vector2(-3840,t),Vector2(3840,t)]:
			var p:Vector2=q+EverestExterior.CENTER
			r=maxf(r,absf(EverestExterior.height(q)-EverestExterior.DEM.height(p.x,p.y)))
			n=maxf(n,EverestExterior.normal(q).distance_to(EverestExterior.local_normal(q)))
			d=maxf(d,absf(EverestExterior.source_height(q)-EverestExterior.DEM.height(p.x,p.y)))
			count+=1
	var far:=0.
	for q in [Vector2(4500,0),Vector2(-4500,0),Vector2(0,4500),Vector2(0,-4500),Vector2(12000,-12000)]:
		far=maxf(far,absf(EverestExterior.height(q)-EverestExterior.source_height(q)))
	var ok:=actual.size()==2 and count==1028 and r<.00001 and n<.00001 and far<.00001
	print("EVEREST SENTINEL SOURCE QA ",JSON.stringify({"loaded":actual.size(),"seam_samples":count,"max_seam_m":r,"normal_error":n,"max_coarse_source_residual_m":d,"far_error_m":far,"actual_exterior_posts":EverestExterior.data.size(),"valid":ok}))
	quit(0 if ok else 1)
