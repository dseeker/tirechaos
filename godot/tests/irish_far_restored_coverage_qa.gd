extends SceneTree
# Actual complete source masks and seven predeclared outside-OPW anchors.
const FAR=preload("res://scripts/irish_far_geomorphology.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const PTS:=[Vector2(340.,-350.),Vector2(620.,350.),Vector2(940.,-350.),Vector2(940.,0.),Vector2(940.,350.),Vector2(1130.,0.),Vector2(1130.,350.)]
const BASE_SHA:="15fee6d92818a9a0e114cf79b7927cc071f6495d3818595e30efeb052279fdb7"
var failures:Array[String]=[]
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_far_geomorphology")
	var actual:=p.far_geomorph_active
	var actual_cache:=p.far_geomorph_field.field.size()
	check(p.rolling_meadows_active and p.opw_field_relief_active and p.lower_brook_active,"actual v4 full dependencies")
	check(requested==actual and actual_cache==(21901 if actual else 0),"actual flag and cache receipt")
	if not actual:p.far_geomorph_field.prepare(p.minimum,p.maximum)
	var base:=PackedFloat64Array()
	var positive:=PackedFloat64Array()
	var changed:=0;var opw_changed:=0;var protected:=0;var overlaps:=0;var max_delta:=0.;var dry_wet:=0
	var sectors:={"west":0,"east":0,"lower":0};var anchors:Array=[]
	for x in range(-160,1281,8):
		for z in range(-480,481,8):
			var q:=Vector2(x,z)
			p.far_geomorph_active=false;var h0:=p.height(q.x,q.y)
			p.far_geomorph_active=true;var h1:=p.height(q.x,q.y)
			base.append(h0);positive.append(h1)
			var delta:=absf(h1-h0);max_delta=maxf(max_delta,delta)
			var w:=FAR.weight(q.x,q.y)
			var opw:=absf(p.opw_field_relief.correction(q.x,q.y,M.rolling(q.x,q.y,true),true))
			if opw>.0001:opw_changed+=1
			if w==0.:
				protected+=1
				if delta!=0.:overlaps+=1
			if opw>.0001 and delta>.0001:overlaps+=1
			if p.meadow_water_site_at(q.x,q.y)>=0 and delta!=0.:dry_wet+=1
			if delta>1.:
				changed+=1
				if x>840:sectors.lower+=1
				elif z< -220:sectors.west+=1
				elif z>220:sectors.east+=1
	for q:Vector2 in PTS:
		p.far_geomorph_active=false;var h0:=p.collision_height(q.x,q.y)
		p.far_geomorph_active=true;var h1:=p.collision_height(q.x,q.y)
		anchors.append({"xz":[q.x,q.y],"before":h0,"after":h1,"delta":h1-h0,"weight":FAR.weight(q.x,q.y)})
		check(absf(h1-h0)>.01,"actual outside-OPW anchor "+str(q))
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(base.to_byte_array())
	var digest:=h.finish().hex_encode()
	check(digest==BASE_SHA,"exact original orphan whole-grid negative")
	check(overlaps==0 and dry_wet==0,"all actual masked/OPW/wet posts exact")
	check(changed>3000 and max_delta<22. and sectors.east>500 and sectors.west>500 and sectors.lower>900,"all substantial bounded far sectors")
	p.far_geomorph_active=actual
	print("FAR_RESTORED_COVERAGE ",JSON.stringify({"checks":checks,"failures":failures,"actual":actual,"requested":requested,"actual_cache":actual_cache,"base_sha":digest,"posts":base.size(),"protected":protected,"opw_changed_8m_posts":opw_changed,"far_changed_gt_1m":changed,"overlap_errors":overlaps,"wet_errors":dry_wet,"max_delta":max_delta,"sectors":sectors,"anchors":anchors}))
	quit(0 if failures.is_empty() else 1)
