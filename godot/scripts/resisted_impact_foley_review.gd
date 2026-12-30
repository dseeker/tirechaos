extends RefCounted
## Existing unique accepted non-wildlife resisted target contact only.
## Audio presentation, not a physical impact/fracture/score calculation.
const MATERIAL_CUES:=["wood","metal","stone"]
static func play(foley:DescentAudio,target_kind:int,material_kind:int,point:Vector3,incoming_speed:float)->Dictionary:
	if not ExperimentalFeatures.runtime_requested(&"resisted_impact_foley"):return {}
	if not is_instance_valid(foley) or target_kind<0 or target_kind>=3 or material_kind<0 or material_kind>=MATERIAL_CUES.size():return {}
	if not point.is_finite() or not is_finite(incoming_speed) or incoming_speed<1.2:return {}
	# Reuse the game's actual existing material category and single material
	# contact cue. A resisted tap is quieter than the two-cue fracture path.
	var cue:String=MATERIAL_CUES[material_kind]
	var power:=clampf(incoming_speed*.6,.72,12.0)
	var before:=foley.audio_events
	foley.effect(point,cue,power)
	if foley.audio_events!=before+1:return {}
	return {"cue":cue,"speed":incoming_speed,"position":[point.x,point.y,point.z],
		"contact_type":"resisted_target","fracture":false,"audio_power":power,
		"audio_events_before":before,"audio_events_after":foley.audio_events}
