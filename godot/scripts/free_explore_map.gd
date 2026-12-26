class_name FreeExploreMap
extends Control
signal point_selected(point:Vector2)
const GRID:=96
const CONTOUR_BANDS:=12
var world:Node3D
var full_bounds:=Rect2()
var view_bounds:=Rect2()
var map_texture:Texture2D
var contour_segments:=PackedVector2Array()
var selected:=Vector2(INF,INF)
var launch_point:=Vector2(INF,INF)
var zoom:=1.0
var center:=Vector2.ZERO
var image_rect:=Rect2()
var tint:=Color("#e9b477")
func configure(w:Node3D,at:Vector2)->void:
	focus_mode=Control.FOCUS_ALL
	world=w;full_bounds=FreeExplorePlacement.bounds(w);center=full_bounds.get_center();zoom=1.0
	launch_point=at;selected=at
	_rebuild()
func set_zoom(value:float)->void:
	if not is_instance_valid(world):return
	zoom=clampf(value,1.,16.)
	if selected.is_finite():center=selected
	_rebuild()
func _rebuild()->void:
	var span:=full_bounds.size/zoom
	center.x=clampf(center.x,full_bounds.position.x+span.x*.5,full_bounds.end.x-span.x*.5)
	center.y=clampf(center.y,full_bounds.position.y+span.y*.5,full_bounds.end.y-span.y*.5)
	view_bounds=Rect2(center-span*.5,span)
	var heights:=PackedFloat32Array();heights.resize(GRID*GRID);var lo:=INF;var hi:=-INF
	for z in GRID:
		for x in GRID:
			var p:=view_bounds.position+Vector2(float(x)/(GRID-1),float(z)/(GRID-1))*view_bounds.size
			var h:=float(world.call("height",p.x,p.y))
			heights[z*GRID+x]=h;lo=minf(lo,h);hi=maxf(hi,h)
	var img:=Image.create(GRID,GRID,false,Image.FORMAT_RGBA8)
	var range_m:=maxf(hi-lo,1.)
	for z in GRID:
		for x in GRID:
			var h:=heights[z*GRID+x];var f:=clampf((h-lo)/range_m,0.,1.)
			var shade:=clampf((heights[maxi(z-1,0)*GRID+maxi(x-1,0)]-h)/maxf(view_bounds.size.length()/GRID,.01),-.4,.4)
			var col:=Color("#1c3440").lerp(Color("#b9d1c7"),pow(f,.75));col=col.lightened(maxf(0.,shade)*.45).darkened(maxf(0.,-shade)*.6)
			img.set_pixel(x,z,col)
	map_texture=ImageTexture.create_from_image(img)
	# True interpolated isohypses between sampled elevations; no stippled
	# pseudo-contour bands or enlarged pixel edges. Bounded by the 96² grid.
	contour_segments.clear()
	for z in GRID-1:
		for x in GRID-1:
			var vals:=[heights[z*GRID+x],heights[z*GRID+x+1],heights[(z+1)*GRID+x+1],heights[(z+1)*GRID+x]]
			var corners:=[Vector2(x,z),Vector2(x+1,z),Vector2(x+1,z+1),Vector2(x,z+1)]
			var first:=maxi(1,ceili((float(vals.min())-lo)/range_m*CONTOUR_BANDS))
			var last:=mini(CONTOUR_BANDS-1,floori((float(vals.max())-lo)/range_m*CONTOUR_BANDS))
			for level in range(first,last+1):
				var h:=lo+range_m*float(level)/CONTOUR_BANDS;var crossings:=PackedVector2Array()
				for edge in 4:
					var nxt:=(edge+1)%4;var a:float=vals[edge];var b:float=vals[nxt]
					if (a<h)==(b<h):continue
					crossings.append(corners[edge].lerp(corners[nxt],(h-a)/(b-a))/float(GRID-1))
				for pair in range(0,crossings.size()-1,2):contour_segments.append(crossings[pair]);contour_segments.append(crossings[pair+1])
	queue_redraw()
func _draw()->void:
	if map_texture==null:return
	var available:=size-Vector2(12,12)
	var scale_f:=minf(available.x/view_bounds.size.x,available.y/view_bounds.size.y)
	var map_size:=view_bounds.size*scale_f;image_rect=Rect2((size-map_size)*.5,map_size)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0b1720"));draw_texture_rect(map_texture,image_rect,false)
	if not contour_segments.is_empty():
		var screen_lines:=PackedVector2Array();screen_lines.resize(contour_segments.size())
		for i in contour_segments.size():screen_lines[i]=image_rect.position+contour_segments[i]*image_rect.size
		draw_multiline(screen_lines,Color(.04,.12,.15,.4),1.0,true)
	draw_rect(image_rect,Color("#bbd9d4") if has_focus() else Color("#607a84"),false,2.0)
	for k in range(1,4):
		var q:=float(k)/4.;draw_line(image_rect.position+Vector2(image_rect.size.x*q,0),image_rect.position+Vector2(image_rect.size.x*q,image_rect.size.y),Color(1,1,1,.12))
		draw_line(image_rect.position+Vector2(0,image_rect.size.y*q),image_rect.position+Vector2(image_rect.size.x,image_rect.size.y*q),Color(1,1,1,.12))
	if launch_point.is_finite() and view_bounds.has_point(launch_point):draw_circle(_to_screen(launch_point),7,Color("#bcebd7"),false,2.0)
	if selected.is_finite() and view_bounds.has_point(selected):
		var p:=_to_screen(selected);draw_circle(p,12,tint,false,2.5);draw_line(p-Vector2(20,0),p+Vector2(20,0),tint,2.);draw_line(p-Vector2(0,20),p+Vector2(0,20),tint,2.);draw_circle(p,3,tint)
func _to_screen(p:Vector2)->Vector2:return image_rect.position+(p-view_bounds.position)/view_bounds.size*image_rect.size
func _gui_input(e:InputEvent)->void:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and image_rect.has_point(e.position):
		selected=view_bounds.position+(e.position-image_rect.position)/image_rect.size*view_bounds.size;queue_redraw();point_selected.emit(selected);accept_event()
	elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right") or e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down"):
		var step:=view_bounds.size/80.;var d:=Vector2.ZERO
		if e.is_action_pressed("ui_left"):d.x=-step.x
		if e.is_action_pressed("ui_right"):d.x=step.x
		if e.is_action_pressed("ui_up"):d.y=-step.y
		if e.is_action_pressed("ui_down"):d.y=step.y
		selected=(selected+d).clamp(view_bounds.position,view_bounds.end-Vector2.ONE*.01);queue_redraw();point_selected.emit(selected);accept_event()
	elif e is InputEventScreenTouch and e.pressed and image_rect.has_point(e.position):
		selected=view_bounds.position+(e.position-image_rect.position)/image_rect.size*view_bounds.size;queue_redraw();point_selected.emit(selected);accept_event()
