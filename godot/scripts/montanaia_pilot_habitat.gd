class_name MontanaiaPilotHabitat
extends RegionalUplandLandscape
## Actual ortho-guided tree seats, never reconstructed individual trunks.
## Reuse original source scanned trees, near wood-face collisions and
## existing bounded scenery stream. No invented vertical cliff overlays.
func configure(land:MountainWorld,detailed:bool)->bool:
	world=land;profile=world.regional_profile;stage=2
	if not profile is MontanaiaPilotTerrain:return false
	low_budget=WebProfile.compatibility() or not detailed
	var start:=Time.get_ticks_usec()
	if not _load_assets():return false
	_collect_clearance();band_counts.resize(4);side_counts.resize(3)
	var input=JSON.parse_string(FileAccess.get_file_as_string(MontanaiaPilotField.ROOT+"montanaia-vegetation-plan.json"))
	if not input is Dictionary:return false
	var rng:=RandomNumberGenerator.new();rng.seed=745830
	for i in input.trees.size():
		var q:Array=input.trees[i];var p:=Vector2(q[0],q[1])
		var survey:=profile as MontanaiaPilotTerrain
		if survey.base_dtm_normal(p).y<.83:continue
		var scale:=rng.randf_range(.85,1.30);var yaw:=rng.randf()*TAU
		if survey.original_mesh!=null and survey.original_mesh.covers(p.x,p.y):continue # original source surface, no duplicate trees
		# Existing genuine Poly Haven alpine fir scan plus its audited
		# near/far/wood-collision surfaces, not a billboard tripwire.
		var d:=_plan(2,p,scale,yaw,"source-guided alpine fir",0,0,i)
		if not d.is_empty():_append(d)
	_build_macro_batches()
	setup_ms=float(Time.get_ticks_usec()-start)/1000.0
	return not plans.is_empty()
