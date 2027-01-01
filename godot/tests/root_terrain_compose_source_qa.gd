extends SceneTree
const P=preload("res://scripts/irish_regional_terrain.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var both:=P.new();both.configure()
	var early:=P.new();early.configure();early.broad_saddles_active=false
	# V1 and V2 require differently prepared source, use original field object for V1.
	early.broad_landforms_field=P.BROAD_LANDFORMS.new();assert(early.broad_landforms_field.prepare(false))
	var broad:=P.new();broad.configure();broad.early_district_active=false
	var neither:=P.new();neither.configure();neither.early_district_active=false;neither.broad_saddles_active=false;neither.broad_landforms_field=early.broad_landforms_field
	var fail:=0;var post:=0;var water:=0;var early_count:=0;var broad_count:=0
	for ix in 721:
		var x:=float(ix*2-160)
		for iz in 481:
			var z:=float(iz*2-480);var h:=both.height(x,z);var a:=early.height(x,z);var b:=broad.height(x,z);var base:=neither.height(x,z);post+=1
			if x<=44. or x>=420.:
				if h!=base or a!=base or b!=base:fail+=1
			elif x<160.:
				if h!=a or b!=base:fail+=1
				if absf(h-base)>.1:early_count+=1
			elif x==160.:
				if h!=base or a!=base or b!=base:fail+=1
			else:
				if h!=b or a!=base:fail+=1
				if absf(h-base)>.1:broad_count+=1
			if x>=40. and x<=422. and absf(z)<=400.:
				var id:=neither.meadow_water_site_at(x,z);var level:=neither.meadow_water_level(x,z)
				if id>=0:water+=1
				if both.meadow_water_site_at(x,z)!=id or both.meadow_water_level(x,z)!=level:fail+=1
	print("ROOT TERRAIN COMPOSE ",JSON.stringify({"posts":post,"water":water,"early_changes_gt_0_1":early_count,"broad_changes_gt_0_1":broad_count,"fail":fail,"actual_early":both.early_district_active,"actual_broad":both.broad_saddles_active,"old_near":both.near_landforms_active}))
	quit(0 if fail==0 and both.early_district_active and both.broad_saddles_active and not both.near_landforms_active and early_count>5000 and broad_count>20000 else 1)
