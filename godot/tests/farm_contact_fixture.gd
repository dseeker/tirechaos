extends RefCounted
## Only chooses a clear staged run-up using the actual collision shape.
## No collision masks are changed; no contacts/releases are injected.
static func approach(game:Node3D,id:String,preferred:Vector3)->Dictionary:
	var rec:Dictionary=game.world.farm_props.sections[id]
	var body:StaticBody3D=rec.base if rec.kind=="dry_stone" else rec.breakable
	var shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D:shape=child;break
	if shape==null:return {}
	var spec:Dictionary=game.effective_spec()
	var state:=game.get_world_3d().direct_space_state
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape.shape
	query.collision_mask=game.tire.collision_mask
	query.exclude=[game.tire.get_rid(),game.world.surface.get_rid()]
	query.margin=.015
	# Start with the originally authored approach; if a real new prop
	# occupies it, try the other side without removing that prop.
	for candidate in [preferred,-preferred]:
		var heading:Vector3=candidate
		var aim:=atan2(heading.z,heading.x)
		var orientation:=Basis(Vector3.UP,-aim)*shape.transform.basis
		var start:Vector3=body.global_position-heading*2.6
		start.y=game.world.height(start.x,start.z)+spec.radius+.12
		for i in 27:
			var p:=start+heading*float(i)*.10
			p.y=game.world.height(p.x,p.z)+spec.radius+.12
			query.transform=Transform3D(orientation,p)
			var hits:=state.intersect_shape(query,24)
			if hits.is_empty():continue
			var target_contact:=false
			var blockers:=PackedStringArray()
			for hit in hits:
				if hit.collider==rec.base or hit.collider==rec.breakable:target_contact=true
				else:blockers.append(str(hit.collider.name))
			if i>3 and target_contact and blockers.is_empty():
				# For an isolated release witness, also require a short
				# unobstructed receiving side for the liberated capstones.
				# The collider exclusions affect only this read-only query.
				if rec.kind=="dry_stone":
					var blockers_after:=PackedStringArray()
					var original_exclude:=query.exclude
					query.exclude=[game.tire.get_rid(),game.world.surface.get_rid(),rec.base.get_rid(),rec.breakable.get_rid()]
					for k in range(4,17):
						var q:Vector3=body.global_position+heading*float(k)*.10
						q.y=game.world.height(q.x,q.z)+.56
						query.transform=Transform3D(orientation,q)
						for after in state.intersect_shape(query,24):
							var name_:String=str(after.collider.name)
							if name_ not in blockers_after:blockers_after.append(name_)
					query.exclude=original_exclude
					if not blockers_after.is_empty():
						print("FARM RECEIVING SIDE REJECTED ",id," ",heading," blockers=",blockers_after)
						break
				return {"section":id,"position":start,"heading":heading,"first_contact_m":float(i)*.10}
			print("FARM APPROACH REJECTED ",id," ",heading," first blockers=",blockers," target_contact=",target_contact)
			break
	return {}

static func choose_section(game:Node3D,id:String,preferred:Vector3)->Dictionary:
	# Prefer the original documented wall; if newly placed real obstacles
	# block both sides, use another existing wall of the same construction.
	var candidates:Array=[id]
	var kind:String=game.world.farm_props.sections[id].kind
	if kind=="dry_stone":
		var ids:Array=game.world.farm_props.sections.keys()
		ids.sort()
		for other in ids:
			if other!=id and game.world.farm_props.sections[other].kind==kind:candidates.append(other)
	for candidate in candidates:
		var result:=approach(game,candidate,preferred)
		if not result.is_empty():return result
	return {}

static func launch_local(game:Node3D,id:String,preferred:Vector3,prepared:Dictionary={})->Dictionary:
	var chosen:=approach(game,id,preferred) if prepared.is_empty() else prepared
	if chosen.is_empty():return {}
	var heading:Vector3=chosen.heading
	var p:Vector3=chosen.position
	game.power_slider.value=12.0
	game.aim_slider.value=rad_to_deg(atan2(heading.z,heading.x))
	game.launch()
	for i in 3:await game.get_tree().physics_frame
	game.tire.global_position=p
	game.last_position=p
	game.last_x=p.x
	game.tire.linear_velocity=heading*12.0
	game.tire.angular_velocity=Vector3.UP.cross(heading)*12.0/game.effective_spec().radius
	print("FARM STAGED CLEAR SOLVER RUN-UP ",id," ",chosen)
	return chosen
