extends SceneTree
## Actual previously recorded native RED stock row ownership regression.
## Reconstruct only the cyclic sibling placeholder from the identical
## actual selected root child fields already preserved in that same row.
## Not a new render, no positive native chip claim.
const CHILD_KEYS=["actual_age","actual_amount","actual_emitting","actual_mesh","actual_scale_max","actual_shader","actual_shadow","actual_source_atlas","position"]
func _initialize()->void:call_deferred("run")
func run()->void:
	var input:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actual-native-rows="):input=a.trim_prefix("--actual-native-rows=")
	if input.is_empty() or not FileAccess.file_exists(input):quit(2);return
	var n:=0
	for line in FileAccess.get_file_as_string(input).split("\n",false):
		var raw:Variant=JSON.parse_string(line)
		if not raw is Dictionary:quit(3);return
		if not raw.native_rendered_frame:continue
		for old in raw.effects.impact:
			if not old.valid or old.actual_candidate_count!=1 or old.actual_mesh!="BoxMesh":quit(4);return
			var selected:Dictionary={}
			for k in CHILD_KEYS:
				if not old.has(k):quit(4);return
				selected[k]=old[k]
			var seen:Array=old.observed_particle_children.duplicate(true);var placeholders:=0
			for i in seen.size():
				if seen[i] is String and seen[i]=="{...}":
					seen[i]=selected.duplicate(true);placeholders+=1
			if placeholders!=1:quit(4);return
			var result:=selected.duplicate(true);result["valid"]=true;result["actual_candidate_count"]=1;result["reported"]=old.reported.duplicate(true);result["observed_particle_children"]=seen.duplicate(true)
			var default_json:=JSON.stringify(result);var default_decoded:Variant=JSON.parse_string(default_json)
			if not default_decoded is Dictionary or default_json.contains("{...}") or default_decoded.observed_particle_children.size()!=3:quit(5);return
			var encoded:=JSON.stringify(result,"",true,true);var decoded:Variant=JSON.parse_string(encoded)
			if not decoded is Dictionary or encoded.contains("{...}") or decoded.observed_particle_children[1].has("observed_particle_children"):quit(5);return
			for k in CHILD_KEYS:
				if JSON.stringify(decoded[k],"",true,true)!=JSON.stringify(selected[k],"",true,true) or JSON.stringify(decoded.observed_particle_children[1][k],"",true,true)!=JSON.stringify(selected[k],"",true,true):
					printerr("actual child field changed ",k);quit(5);return
			if JSON.stringify(decoded.reported,"",true,true)!=JSON.stringify(old.reported,"",true,true) or JSON.stringify(decoded.observed_particle_children[0],"",true,true)!=JSON.stringify(seen[0],"",true,true) or JSON.stringify(decoded.observed_particle_children[2],"",true,true)!=JSON.stringify(seen[2],"",true,true):quit(5);return
			print("ACTUAL NATIVE STOCK ROW ACYCLIC ROUNDTRIP frame=",raw.physical.frame," children=",decoded.observed_particle_children.size()," selected=",decoded.actual_mesh," count=",decoded.actual_amount)
			n+=1
	print("ACTUAL RECORDED STOCK OWNERSHIP WITNESS rows=",n," visual_acceptance=false")
	quit(0 if n==10 else 1)
