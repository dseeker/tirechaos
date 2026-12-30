class_name LakeImpactUniformsReview
extends RefCounted
## Owner-local exact visual uniform reuse; no splash, contact, geometry,
## shader, physics or clock change. Only used by the two lake owners.
const FLAG:=&"lake_impact_uniform_reuse"
const CAPACITY:=8
var _source:Array[Vector4]=[]
var _packed:PackedVector4Array
var _material_ids:Array[int]=[]
var _shader_ids:Array[int]=[]
var _initialized:=false
var _dirty:=true
var _legacy:=false
# QA-only opt-in witness. Counts actual packing and setter calls, not
# GPU uploads, memory, or frame time. Never writes user settings.
var audit:=false
var audit_packs:=0
var audit_clock_sets:=0
var audit_impact_sets:=0
static func enabled()->bool:return ExperimentalFeatures.runtime_requested(FLAG)
func invalidate()->void:_dirty=true
func _stock_swiss(materials:Array[ShaderMaterial],impacts:Array[Vector4],clock:float)->void:
	for mat in materials:
		mat.set_shader_parameter("lake_clock",clock)
		var packed:=PackedVector4Array();packed.resize(CAPACITY)
		for i in impacts.size():packed[i]=impacts[i]
		mat.set_shader_parameter("impacts",packed);mat.set_shader_parameter("impact_count",impacts.size())
		if audit:audit_packs+=1;audit_clock_sets+=1;audit_impact_sets+=2
func _stock_legacy(materials:Array[ShaderMaterial],impacts:Array[Vector4],clock:float)->void:
	var ripples:=PackedVector4Array()
	for impact in impacts:ripples.append(impact)
	while ripples.size()<CAPACITY:ripples.append(Vector4(0,0,-100,0))
	if audit:audit_packs+=1
	for mat in materials:
		mat.set_shader_parameter("lake_clock",clock)
		mat.set_shader_parameter("impact_count",impacts.size())
		mat.set_shader_parameter("impacts",ripples)
		if audit:audit_clock_sets+=1;audit_impact_sets+=2
func _pack(impacts:Array[Vector4],legacy:bool)->PackedVector4Array:
	var packed:=PackedVector4Array()
	# Preserve each owner's distinct padding and exact source order.
	if legacy:
		for impact in impacts:packed.append(impact)
		while packed.size()<CAPACITY:packed.append(Vector4(0,0,-100,0))
	else:
		packed.resize(CAPACITY)
		for i in impacts.size():packed[i]=impacts[i]
	if audit:audit_packs+=1
	return packed
func _same_materials(materials:Array[ShaderMaterial])->bool:
	if materials.size()!=_material_ids.size():return false
	for i in materials.size():
		var mat:=materials[i]
		var shader_id:int=mat.shader.get_instance_id() if is_instance_valid(mat.shader) else 0
		if mat.get_instance_id()!=_material_ids[i] or shader_id!=_shader_ids[i]:return false
	return true
func _remember_materials(materials:Array[ShaderMaterial])->void:
	_material_ids.clear();_shader_ids.clear()
	for mat in materials:
		_material_ids.append(mat.get_instance_id())
		_shader_ids.append(mat.shader.get_instance_id() if is_instance_valid(mat.shader) else 0)
func sync(materials:Array[ShaderMaterial],impacts:Array[Vector4],clock:float,legacy:bool,reuse:bool)->void:
	if not reuse:
		if legacy:_stock_legacy(materials,impacts,clock)
		else:_stock_swiss(materials,impacts,clock)
		# Never rely on cached values following the original path.
		_dirty=true
		return
	if materials.is_empty():_dirty=true;return
	# All existing source mutators explicitly invalidate (including reset,
	# expiration and replay); compare values too for unexpected owner writes.
	# Signed zero in a real newly assigned contact is therefore repacked.
	var changed:=not _initialized or _dirty or _legacy!=legacy or _source!=impacts
	var material_changed:=not _same_materials(materials)
	if changed:
		_packed=_pack(impacts,legacy);_source.assign(impacts);_legacy=legacy
		_initialized=true;_dirty=false
	for mat in materials:
		# This value continues every original frame/physics update.
		mat.set_shader_parameter("lake_clock",clock)
		if audit:audit_clock_sets+=1
		if not changed and not material_changed:continue
		if legacy:
			mat.set_shader_parameter("impact_count",impacts.size())
			mat.set_shader_parameter("impacts",_packed)
		else:
			mat.set_shader_parameter("impacts",_packed)
			mat.set_shader_parameter("impact_count",impacts.size())
		if audit:audit_impact_sets+=2
	if material_changed:_remember_materials(materials)
func audit_snapshot()->Dictionary:
	return {"packed_arrays":audit_packs,"clock_setters":audit_clock_sets,"impact_setters":audit_impact_sets}
