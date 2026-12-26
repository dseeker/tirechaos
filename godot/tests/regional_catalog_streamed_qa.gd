extends SceneTree
# Actual selected regional career scenes with prior-medal fixture only.
# Existing layout IDs and carton identity preserved; no gameplay score injection.
const Progress=preload("res://scripts/career_progress.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	g.career.progress.clean_stars.assign([3,3,3,3,3,3])
	g.career.progress.clean_scores.assign([1600,2200,3200,3800,4200,5000])
	for stage in [0,2,3]:
		if stage>0:
			check(g._career_set_stage(stage,Progress.Mode.CAREER),"actual unlocked radial region "+str(stage))
			await physics_frame
		var w:MountainWorld=g.world
		check(w.regional_profile!=null,"real regional terrain selected "+str(stage))
		var seen:Dictionary={};var ids:Dictionary={};var valid:=true;var count_light:=0
		for t:DescentTarget in w.targets.get_children():
			if ids.has(t.target_id):valid=false
			ids[t.target_id]=true
			if t.career_light_mass>0.0:
				count_light+=1
				valid=valid and t.prop_catalog_id.is_empty() and is_instance_valid(t.light_body)
			if not t.prop_catalog_id.is_empty():
				seen[t.prop_catalog_id]=true
				valid=valid and t.kind<3 and t.career_light_mass<=0.0 and absf(t.prop_mass-RegionalTargetCatalog.ASSEMBLED_KG[t.prop_catalog_id])<.001
		check(valid and seen.size()==17,"all17 actual regional recipe IDs, intact original light/animal IDs "+str(stage))
		var original:Array[Dictionary]=[]
		if stage==0:original=IrishRegionalTargetLayout.generate(w.regional_profile)
		elif stage==2:original=DolomiteRadialTargetLayout.generate(w.regional_profile as DolomiteRadialTerrain)
		var retained:=true
		for i in original.size():
			var id:="B%d-SITE-%02d"%[stage,i]
			var t:=w.targets.get_node_or_null(id) as DescentTarget
			if not is_instance_valid(t):retained=false;continue
			retained=retained and is_equal_approx(t.career_light_mass,float(original[i].light_mass))
		check(retained,"all original layout IDs and authored carton mass retained "+str(stage))
		check(count_light==w.regional_cartons.size() and w.regional_cartons.all(func(t):return t.prop_catalog_id.is_empty()),"parked cartons remain separate from regional catalog "+str(stage))
		print("STREAMED CATALOG stage=",stage," sites=",w.target_count," unique=",seen.size()," cartons=",count_light," original=",original.size())
	print("STREAMED CATALOG QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
