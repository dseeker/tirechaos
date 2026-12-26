extends RefCounted
## Compact legacy campaign layout only. Regional preview/mapped routes have
## their own independently tested populations; do not use this there.
const ORIGINAL_COUNT:=51
const EXPECTED_EXTRA:Dictionary={
	0:["apple_press","hen_feeder","fence_spool"],
	2:["stone_cairn","alpine_stove_case"]
}
static func matches(world:MountainWorld)->bool:
	if world.regional_profile!=null:
		printerr("COMPACT TARGET CONTRACT used outside compact profile")
		return false
	var stage:int=world.biome
	var extra:Array=EXPECTED_EXTRA.get(stage,[])
	var expected:int=ORIGINAL_COUNT+extra.size()
	var actual:Dictionary={}
	var duplicate:=false
	for t in world.targets.get_children():
		var target:=t as DescentTarget
		if target==null:return false
		if actual.has(target.target_id):duplicate=true
		actual[target.target_id]=target
	var ok:=not duplicate and world.target_count==expected and actual.size()==expected
	for i in ORIGINAL_COUNT:
		ok=ok and actual.has("B%d-SITE-%02d"%[stage,i])
	var observed:Array=[]
	for i in extra.size():
		var id:="B%d-SITE-%02d"%[stage,ORIGINAL_COUNT+i]
		if not actual.has(id):
			ok=false
			continue
		var t:DescentTarget=actual[id]
		var p:=Vector2(t.graze_origin.x,t.graze_origin.z)
		observed.append({"id":id,"catalog":t.prop_catalog_id,"position":[p.x,p.y]})
		ok=ok and t.prop_catalog_id==extra[i] and t.kind==2 and t.career_light_mass<=0.0
		ok=ok and p.x>=28.0 and absf(p.y)>=20.0 and not world.outside_map(t.graze_origin)
		ok=ok and not world.in_lake(p.x,p.y) and world.surface_kind(p.x,p.y) not in ["LAVA","WATER","ICE"] and world.normal_at(p.x,p.y).y>=.76
		for j in range(ORIGINAL_COUNT+i):
			var other_id:="B%d-SITE-%02d"%[stage,j]
			if not actual.has(other_id):
				ok=false
				continue
			var other:DescentTarget=actual[other_id]
			ok=ok and p.distance_to(Vector2(other.graze_origin.x,other.graze_origin.z))>=5.199
	print("COMPACT TARGET CONTRACT stage=",stage," original=",ORIGINAL_COUNT," expected=",expected," actual=",world.target_count," extra=",JSON.stringify(observed)," verified=",ok)
	return ok
