class_name IrishStarterYardMix
extends RefCounted
## Add-only irregular broad farmyard supply pockets on actual dry ground.
## Existing first tee, 28 original starter IDs, 59 fan slots, rings,
## terrain, scoring, tire/prop mechanics all retained. No route finding,
## aim sampling, velocity steering, target fitting or compulsory collision.
const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
const FLAG:=&"irish_starter_yard_mix_review"
const MAX_PER_BAND:=4
const BANDS:=[
	# Uneven edge of the farmyard and both open approaches, not a row.
	[[Vector2(7.5,-11.8),"enamel_cup",31.],[Vector2(9.8,-7.2),"empty_pail",-18.],[Vector2(11.9,-2.9),"enamel_cup",57.],[Vector2(9.4,3.8),"empty_pail",-36.],[Vector2(7.1,10.6),"enamel_cup",72.],[Vector2(15.8,12.9),"empty_pail",9.]],
	# Staggered farm supply spill across a broad open width. Small actual
	# empty mugs/pails in the inner meadow; cans only on peripheral flanks.
	[[Vector2(16.6,-14.2),"empty_pail",19.],[Vector2(20.8,-6.8),"enamel_cup",-53.],[Vector2(19.2,-1.7),"empty_pail",32.],[Vector2(22.7,2.8),"enamel_cup",-12.],[Vector2(18.5,7.3),"empty_pail",61.],[Vector2(24.2,13.8),"watering_can",-27.]],
	[[Vector2(27.5,-13.1),"watering_can",44.],[Vector2(31.3,-7.6),"empty_pail",12.],[Vector2(29.8,-2.5),"enamel_cup",-29.],[Vector2(32.4,1.1),"empty_pail",76.],[Vector2(28.1,5.8),"enamel_cup",33.],[Vector2(35.2,12.6),"watering_can",-14.]],
	[[Vector2(39.8,-15.0),"enamel_cup",-32.],[Vector2(43.2,-8.7),"watering_can",21.],[Vector2(40.9,-3.6),"empty_pail",-51.],[Vector2(45.4,.8),"enamel_cup",48.],[Vector2(42.8,6.1),"empty_pail",-19.],[Vector2(47.3,14.4),"watering_can",65.]],
	[[Vector2(51.5,-12.1),"watering_can",-43.],[Vector2(56.3,-6.4),"empty_pail",15.],[Vector2(52.4,-1.4),"enamel_cup",38.],[Vector2(57.6,3.7),"empty_pail",-17.],[Vector2(54.9,8.9),"enamel_cup",63.],[Vector2(58.7,15.2),"watering_can",-8.]]
]
static func active(world:MountainWorld)->bool:
	if OS.has_feature("web") or OS.has_feature("mobile") or not ExperimentalFeatures.runtime_requested(FLAG) or not ExperimentalFeatures.unavailable_reason(FLAG).is_empty() or not SourceProps.enabled():return false
	if world.biome!=0 or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain:return false
	var game:=world.get_parent()
	if not is_instance_valid(game) or not "next_gen_career" in game or not "exploration_mode" in game or not "career" in game:return false
	return bool(game.next_gen_career) and not bool(game.exploration_mode) and game.career!=null and int(game.career.mode)==CareerProgress.Mode.CAREER and ExperimentalFeatures.runtime_requested(&"irish_starter_playfield")

static func build(world:MountainWorld,rings:Array[Vector3])->Dictionary:
	var report:Dictionary={"active":active(world),"accepted":[],"rejected":[],"max_per_band":MAX_PER_BAND,"max_count":BANDS.size()*MAX_PER_BAND,"original_count":world.target_count,"band_counts":[0,0,0,0,0],"static_authored":true}
	if not report.active:return report
	var bounds:Dictionary={}
	var obstacles:Array[Node]=world.get_tree().get_nodes_in_group("terrain_obstacle")
	var ramps:Array[Node]=world.get_tree().get_nodes_in_group("trick_ramp")
	for band in BANDS.size():
		for index in BANDS[band].size():
			var recipe:Array=BANDS[band][index]
			var p:Vector2=recipe[0]
			var id:="B0-STARTER-YARD-%02d-%02d"%[band,index]
			var material_id:String=recipe[1]
			if int(report.band_counts[band])>=MAX_PER_BAND:
				report.rejected.append({"id":id,"site":[p.x,p.y],"reason":"authored broad band cap"});continue
			# Actual existing target, animal, rock, shelter, ramp, ring and
			# terrain clearance; don't relocate/overwrite any existing object.
			var why:=IrishStarterPlayfield.clearance_reason(world,p,bounds,obstacles,rings,ramps,false)
			if not why.is_empty():
				report.rejected.append({"id":id,"site":[p.x,p.y],"reason":why});continue
			if not IrishYieldingProp.recipe_allowed(material_id):
				report.rejected.append({"id":id,"site":[p.x,p.y],"reason":"qualified source recipe unavailable"});continue
			var target:=DescentTarget.new();target.kind=0;target.career_light_mass=CareerLightCarton.MASS
			target.target_id=id;target.name=id
			target.set_meta("irish_yielding_recipe",material_id)
			target.set_meta("irish_starter_yard_band",band)
			target.position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+DescentTarget.LIGHT_SIZE.y*.5+.015,p.y)
			var n:=world.normal_at(p.x,p.y)
			var yaw:=deg_to_rad(float(recipe[2]))
			var f:=Vector3(sin(yaw),0,cos(yaw)).slide(n).normalized()
			if f.length_squared()>.1:target.basis=Basis(n.cross(f).normalized(),n,f)
			world.targets.add_child(target)
			var real_prop:=target.moving_body as IrishYieldingProp
			# Refuse silent fallback to another identical carton or an unbuilt
			# source asset. Exact existing yielding body and material remain.
			if not is_instance_valid(real_prop) or real_prop.recipe_id!=material_id:
				world.targets.remove_child(target);target.queue_free()
				report.rejected.append({"id":id,"site":[p.x,p.y],"reason":"actual intended yielding recipe failed"});continue
			world.regional_cartons.append(target);world.target_count+=1
			report.band_counts[band]=int(report.band_counts[band])+1
			report.accepted.append({"id":id,"site":[p.x,p.y],"band":band,"recipe":material_id,"yaw_deg":recipe[2],"normal_y":n.y,"actual_position":LabTrace.vec(target.global_position),
				"actual_mass_kg":real_prop.mass,"actual_size_m":LabTrace.vec(real_prop.physical_size),"actual_material_role":real_prop.material_role,"actual_source_hash":real_prop.source_visual_hash})
	report["actual_final_count"]=world.target_count
	return report
