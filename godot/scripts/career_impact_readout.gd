extends RefCounted
## Presentation-only adaptive units for the already estimated tire energy and
## per-physics-step average impact load. Never reads or writes solver state.
const ID:=&"career_impact_readout_review"
static func active()->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

static func magnitude(kilo_value:float,unit:String)->String:
	if not is_finite(kilo_value) or kilo_value<0.0:return "—"
	if kilo_value>=1.0:return "%.1f k%s"%[roundf(kilo_value*10.0)/10.0,unit]
	var basic:=kilo_value*1000.0
	if basic>0.0 and basic<0.1:return "<0.1 %s"%unit
	return ("%.1f %s" if basic<10.0 else "%.0f %s")%[basic,unit]

static func energy(kilo_joules:float,has_impact:bool)->String:
	return "KE EST.  "+magnitude(kilo_joules,"J") if has_impact else "KE EST.  —"

static func load(kilo_newtons:float,has_impact:bool)->String:
	return magnitude(kilo_newtons,"N")+" AVG." if has_impact else "— AVG."
