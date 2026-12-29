extends RefCounted
## QA-only read-only semantic chip binding witness. No particle creation,
## material changes, gameplay or renderer control. The actual configured
## ImpactSpectacle reports the precise chip mesh/amount/scale and source;
## match exactly one real child rather than assuming positional order.
static func resolve(b:ImpactSpectacle)->Dictionary:
	if not is_instance_valid(b):return {"valid":false,"actual_candidate_count":0}
	var reported:Dictionary=b.actual_chip_sprite.duplicate(true)
	if reported.is_empty():return {"valid":false,"actual_candidate_count":0,"reported":reported}
	var matches:Array[Dictionary]=[]
	var seen:Array[Dictionary]=[]
	for child in b.get_children():
		if not child is CPUParticles3D or not is_instance_valid(child.mesh):continue
		var chips:CPUParticles3D=child;var mat:Material=chips.mesh.surface_get_material(0);var shader_path:="";var source_atlas:=""
		if mat is ShaderMaterial:
			shader_path=mat.shader.resource_path
			var tex:Variant=mat.get_shader_parameter("chip_atlas")
			if tex is Texture2D:source_atlas=tex.resource_path
		var type_ok:bool=chips.mesh.get_class()==str(reported.get("type",""))
		var quantity_ok:bool=chips.amount==int(reported.get("actual_particle_count",-1)) and is_equal_approx(chips.scale_amount_max,float(reported.get("actual_scale_max",-1.)))
		var texture_ok:bool=(shader_path==str(reported.get("sprite_shader","")) and source_atlas==str(reported.get("source_atlas","")) and not source_atlas.is_empty()) if bool(reported.get("texture_only",false)) else not mat is ShaderMaterial and source_atlas.is_empty()
		var row:Dictionary={"actual_mesh":chips.mesh.get_class(),"actual_source_atlas":source_atlas,"actual_shader":shader_path,"actual_amount":chips.amount,"actual_scale_max":chips.scale_amount_max,"actual_emitting":chips.emitting,"actual_shadow":chips.cast_shadow,"actual_age":b.age,"position":LabTrace.vec(b.global_position)}
		seen.append(row)
		if type_ok and quantity_ok and texture_ok:matches.append(row)
	if matches.size()!=1:return {"valid":false,"actual_candidate_count":matches.size(),"reported":reported,"observed_particle_children":seen}
	## Deep-copy the selected real child record before adding the observed
	## sibling list; the selected row must never refer to itself in JSON.
	var result:Dictionary=matches[0].duplicate(true);result["valid"]=true;result["actual_candidate_count"]=1;result["reported"]=reported;result["observed_particle_children"]=seen.duplicate(true);return result
