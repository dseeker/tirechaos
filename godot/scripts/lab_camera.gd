class_name LabCamera
extends Camera3D

enum View { DIRECTOR, CHASE, OVERHEAD, FORMATION }
var formation:=preload("res://scripts/formation_drone.gd").new()
var view: View = View.DIRECTOR
var focal := Vector3(-3.0, 1.0, 0.0)
var initialized := false
var shot_age := 0.0
var impact_shot := 0.0

func cycle() -> void:
	formation.stop()
	view = (int(view) + 1) % 4 as View

func on_impact() -> void:
	if view != View.FORMATION:impact_shot = 2.2

func update_shot(delta: float, target: Vector3, active: bool,radius:float=.4,velocity:Vector3=Vector3.ZERO) -> void:
	if view==View.FORMATION:
		impact_shot=0.0
		formation.step(self,target,velocity,radius,delta)
		focal=target
		initialized=true
		fov=lerpf(fov,58.0,1.0-exp(-delta*4.0))
		return
	formation.stop()
	shot_age += delta
	impact_shot = maxf(0.0, impact_shot-delta)
	var offset := Vector3(-2.8, 2.5, 6.5)
	# Keep the preview in frame and away from the bottom-left control panel.
	var desired_focus := target if active else target+Vector3(1.0,-0.25,0.0)
	if view == View.OVERHEAD:
		offset = Vector3(0.0,17.0,0.1)
	elif view == View.CHASE:
		offset = Vector3(-4.2,2.4,4.2)
	elif impact_shot > 0.0:
		offset = Vector3(2.8,4.0,6.0)
	elif active:
		offset = Vector3(-3.5,2.8,6.5)
	var t := 1.0-exp(-delta*4.0)
	if not initialized:
		focal = desired_focus
		global_position = focal + offset
		initialized = true
	else:
		focal = focal.lerp(desired_focus,t)
		global_position = global_position.lerp(focal+offset,t)
	look_at(focal, Vector3.UP)
	fov = lerpf(fov, 58.0 if view == View.CHASE else 48.0, t)
