extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var p:=MontanaiaPilotTerrain.new();p.configure(2)
	var h:=MontanaiaGeographicHorizon.new()
	if not p.loaded or not MontanaiaGeographicHorizon.ensure() or not h.configure(p):quit(2);return
	var count:=0;var max_seam:=0.0;var max_normal:=0.0;var max_datum:=0.0
	for i in 651:
		var t:float=-1300.+i*4.0
		for q in [Vector2(t,-1300),Vector2(t,1300),Vector2(-1300,t),Vector2(1300,t)]:
			max_seam=maxf(max_seam,absf(h.height(q)-p.surveyed_apron_height(q+h.center)))
			max_normal=maxf(max_normal,h.normal(q).distance_to(p.surveyed_apron_normal(q+h.center)))
			max_datum=maxf(max_datum,absf(h.source_height(q)-p.surveyed_apron_height(q+h.center)))
			count+=1
	var far_error:=0.0
	for q in [Vector2(0,2000),Vector2(2000,0),Vector2(0,-2000),Vector2(-2000,0),Vector2(8000,-10000),Vector2(-12000,12000)]:
		far_error=maxf(far_error,absf(h.height(q)-h.source_height(q)))
	var ok:=count==2604 and max_seam<.00001 and max_normal<.00001 and far_error<.00001 and MontanaiaGeographicHorizon.data.size()==231361
	print("MONTANAIA TRUE EXTERIOR QA ",JSON.stringify({"seam_samples":count,"max_seam_m":max_seam,"max_normal_seam":max_normal,"max_source_residual_m":max_datum,"far_source_error_m":far_error,"actual_posts":MontanaiaGeographicHorizon.data.size(),"valid":ok}))
	quit(0 if ok else 1)
