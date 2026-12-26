extends SceneTree
# Pure resolution + actual direct readers, not a fabricated stage.
var tests:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var named:=PackedStringArray(["--dolomite-geographic-native"])
	var explicit:=PackedStringArray(["--no-dolomite-strata"])
	explicit.append_array(WorldPreviewProfile.DOLOMITE_GEOGRAPHIC_FLAGS)
	var native:=WorldPreviewProfile.selected(PackedStringArray(),true,false)
	check(native==WorldPreviewProfile.DEFAULTS and "--dolomite-strata" in native and "--dolomite-survey" not in native,"native no-argument exact original preset unchanged")
	check(WorldPreviewProfile.DOLOMITE_GEOGRAPHIC_FLAGS.size()==11 and explicit.size()==12,"exact prior verified 11 positive + authored negative combination")
	check(WorldPreviewProfile.selected(named,true,false)==WorldPreviewProfile.selected(explicit,true,false),"named native exact effective flags equal all 12 individual flags")
	check(WorldPreviewProfile.selected(named,false,false)==WorldPreviewProfile.DOLOMITE_GEOGRAPHIC_FLAGS,"editor named selects geographic features alone; no unrelated defaults")
	check(WorldPreviewProfile.selected(named,true,true)==native and WorldPreviewProfile.dolomite_geographic_selected(explicit,true,true).is_empty(),"simulated Web refuses named and explicit native geographic flags; existing defaults unchanged")
	check(WorldPreviewProfile.selected(PackedStringArray([WorldPreviewProfile.FLAG,"--dolomite-geographic-native"]),false,true)==WorldPreviewProfile.selected(PackedStringArray([WorldPreviewProfile.FLAG]),false,true),"explicit browser preview unchanged with alias")
	for flag in WorldPreviewProfile.DOLOMITE_GEOGRAPHIC_FLAGS:
		var args:=named.duplicate();args.append(flag);args.append("--no-"+flag.trim_prefix("--"))
		check(not WorldPreviewProfile.enabled(flag,args,true,false),"explicit negative wins bundle and positive: "+flag)
	check(WorldPreviewProfile.selected(PackedStringArray(["--dolomite-geographic-native","--no-dolomite-survey"]),true,false)==native,"negative survey restores coherent authored native default")
	check(WorldPreviewProfile.selected(PackedStringArray(["--dolomite-geographic-native","--no-dolomite-geographic-native"]),true,false)==native,"negative named alias restores exact prior native default")
	check(WorldPreviewProfile.enabled("--dolomite-survey",PackedStringArray(["--dolomite-geographic-native","--no-dolomite-geographic-native","--dolomite-survey"]),true,false),"existing individual survey remains explicit when alias opted out")
	check(not WorldPreviewProfile.enabled("--dolomite-survey-fractures",PackedStringArray(["--dolomite-geographic-native","--no-dolomite-survey-cliffs"]),true,false),"cliff negative also disables dependent fracture flag")
	check(not WorldPreviewProfile.enabled("--dolomite-survey-forest-density",PackedStringArray(["--dolomite-geographic-native","--no-dolomite-survey-art"]),true,false) and not WorldPreviewProfile.enabled("--dolomite-survey-mapped-plateau",PackedStringArray(["--dolomite-geographic-native","--no-dolomite-survey-art"]),true,false),"art negative disables habitat-dependent forest and mapped plateau")
	check(not WorldPreviewProfile.enabled("--dolomite-survey-geographic-landcover",PackedStringArray(["--dolomite-geographic-native","--no-dolomite-survey-geographic-horizon"]),true,false),"geographic horizon negative disables dependent exterior landcover")
	check(WorldPreviewProfile.dolomite_authored_fallback(named,true) and not WorldPreviewProfile.dolomite_authored_fallback(PackedStringArray(["--dolomite-geographic-native","--no-dolomite-strata"]),true) and not WorldPreviewProfile.dolomite_authored_fallback(PackedStringArray(["--dolomite-geographic-native","--dolomite-radial"]),true),"named failed source restores authored strata unless explicit radial/negative")
	for extra in ["--dolomite-survey-facet-pilot","--dolomite-survey-facet-mapwide","--dolomite-survey-facet-ledges","--dolomite-survey-photo-light","--dolomite-survey-forest-light","--dolomite-survey-wall-aerial-separation","--dolomite-survey-metric-wall-projection","--dolomite-measured-roof"]:
		check(not WorldPreviewProfile.enabled(extra,named,true,false),"unverified/rejected opt-in excluded: "+extra)
	check(WorldPreviewProfile.dolomite_geographic_active(),"actual command line named bundle selected")
	check(DolomiteSurveyArt.allowed() and DolomiteSurveyCliffDetail.allowed() and DolomiteSurveyDenseForest.allowed(),"actual native resource readers resolve art cliffs and dense forest")
	check(DolomiteMappedPlateau.allowed() and DolomiteMappedTrails.allowed() and DolomiteSurveyWallMaterial.wants_whole() and DolomiteSurveyWallMaterial.wants_wall(),"actual mapped buildings/trails and full directional wall resources resolve alias")
	check(DolomiteGeographicHorizon.allowed() and DolomiteGeographicHorizon.ensure() and DolomiteGeographicLandcover.landcover_allowed() and DolomiteGeographicLandcover.decoded().size()==2,"actual verified native exterior resources resolve alias")
	var material:=DolomiteVisuals.material(true,true)
	var flags_ok:=true
	for flag in ["survey_terrain","survey_art","survey_cliffs","survey_fractures","survey_native_ortho","survey_whole_ortho","survey_directional_strata","survey_mapped_plateau_turf"]:
		flags_ok=flags_ok and material.get_shader_parameter(flag)==true
	check(flags_ok and material.shader.resource_path.ends_with("dolomite_survey_directional_wall.gdshader"),"actual bound scan material all verified geographic flags")
	var fallback:=DolomiteVisuals.material(true,false,true)
	check(fallback.get_shader_parameter("strata_art")==true and fallback.get_shader_parameter("alpine_art")==true and fallback.get_shader_parameter("survey_terrain")==false and fallback.get_shader_parameter("survey_art")==false,"actual authored fallback uses normal strata/alpine material, no partial survey texture")
	print("DOLOMITE GEOGRAPHIC PROFILE QA %d assertions, %d failures"%[tests,bad]);quit(bad)
