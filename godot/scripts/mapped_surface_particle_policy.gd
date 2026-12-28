extends RefCounted
## Opt-in mapped Irish particle source eligibility only. No material/terrain
## gameplay change. Receives actual positive solver contact, no inferred wetness.
const FLAG:="--surface-fx-solver-slip"
const OFF:="--no-surface-fx-solver-slip"
const MIN_SLIP:=7.0
const MIN_SPECIFIC_IMPULSE:=.45
const MIN_LOAD:=1.5
static func requested(args:PackedStringArray)->bool:
	return FLAG in args and not OFF in args
static func role_for_class(cls:int)->String:
	if cls in [1,2,3,4]:return "GRASS"
	if cls in [20,21]:return "DIRT"
	# No source facts support loose soil/turf particles on mapped buildings,
	# roads/artificial, waterways, exposed rock, unknown cover or woodland.
	# Existing actual water, snow, hard-rock rubber and physical shards own
	# those separate effects; don't invent a dry surface texture here.
	return ""
static func qualifies(slip:float,impulse:float,mass:float,step:float)->bool:
	return is_finite(slip) and is_finite(impulse) and is_finite(mass) and is_finite(step) and mass>0.0 and step>0.0 and slip>=MIN_SLIP and impulse/mass>=MIN_SPECIFIC_IMPULSE and impulse/(mass*9.82*step)>=MIN_LOAD

static func medium_budget(fine_budget:int,extra_solver_pulse:bool)->int:
	# New pulse only: reserve one existing source-textured grain before
	# spending the rest on already supported genuine irregular soil clods.
	# Every legacy pulse retains its exact original allocation.
	return mini(5,maxi(0,fine_budget-int(extra_solver_pulse)))
