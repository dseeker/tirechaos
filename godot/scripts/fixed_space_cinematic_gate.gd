class_name FixedSpaceCinematicGate
extends RefCounted
## Only the current game's Jolt space is pulsed. Actual solver timestep
## remains full 1/120; no body recreation, force, trajectory or score writes.
## Engine global time scale remains one. Fractional pulse density yields
## the requested real-time slow factor while keeping actual fixed steps.
var space:=RID()
var accumulator:=0.
var active_step:=0
var skipped_steps:=0
var owns_inactive:=false
func bind(world:World3D)->void:
	var next_space:RID=world.space
	if space==next_space:return
	restore()
	space=next_space
	accumulator=0.
func permit_step(factor:float)->bool:
	if not space.is_valid():return true
	var allow:=true
	if factor>=1.-1e-10:
		accumulator=0.
	else:
		accumulator+=clampf(factor,0.,1.)
		allow=accumulator>=1.-1e-10
		if allow:accumulator=maxf(0.,accumulator-1.)
	if PhysicsServer3D.space_is_active(space)!=allow:PhysicsServer3D.space_set_active(space,allow)
	owns_inactive=not allow
	if allow:active_step+=1
	else:skipped_steps+=1
	return allow
func restore(reset_phase:bool=false)->void:
	if owns_inactive and space.is_valid():PhysicsServer3D.space_set_active(space,true)
	owns_inactive=false
	if reset_phase:accumulator=0.
func close_space()->void:
	restore(true)
	space=RID()
