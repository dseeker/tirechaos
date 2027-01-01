class_name CareerCompactHUD
extends RefCounted
## Opt-in desktop ordinary-career HUD hierarchy. Only visual presentation;
## no input, game/solver state, camera, score or progression writes.
const ID:=&"career_compact_hud_review"
const LEFT_END:=328.0
const RIGHT_WIDTH:=236.0
const OBJECTIVE_MAX:=560.0
const MIN_FONT_PX:=14
static func fit(view:Vector2)->float:return minf(view.x/1280.,view.y/720.)
static func virtual_to_actual(view:Vector2,window:Vector2)->float:
	return fit(view)*minf(window.x/maxf(1.,view.x),window.y/maxf(1.,view.y))
# Actual Label Control uses logical viewport pixels, unlike vector art's
# fitted 1280x720 drawing transform. These sizes preserve its physical text.
static func label_font_px(view:Vector2,window:Vector2,stock:int)->int:
	var physical_scale:=minf(window.x/maxf(1.,view.x),window.y/maxf(1.,view.y))
	return maxi(stock,ceili(float(MIN_FONT_PX)/maxf(.001,physical_scale)))
static func eligible(view:Vector2,window:Vector2)->bool:
	return view.x>=1280. and view.y>=720. and view.x/view.y>=1.55 and window.x>=1280. and window.y>=720. and virtual_to_actual(view,window)>=.999
static func active_for(game:Node3D,view:Vector2)->bool:
	if not is_instance_valid(game) or not game.next_gen_career or game.exploration_mode:return false
	if OS.has_feature("web") or OS.has_feature("mobile"):return false
	return eligible(view,Vector2(game.get_window().size)) and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()
static func contact_cinematic(game:Node3D)->bool:
	return is_instance_valid(game) and game.state=="RUNNING" and not game.paused and ((game.impact_cinematic!=null and game.impact_cinematic.active) or (game.wildlife_orbit!=null and game.wildlife_orbit.active))
static func objective_span(view:Vector2)->Vector2:
	var scale:=fit(view)
	var left:=LEFT_END*scale+12.;var right:=view.x-RIGHT_WIDTH*scale-12.
	var center:=(left+right)*.5
	var half:=minf(OBJECTIVE_MAX*scale,maxf(0.,right-left))*.5
	return Vector2(center-half,center+half)
static func top_rects(virtual_size:Vector2,secondary:bool)->Dictionary:
	# READY/RESULTS can retain the secondary garage/tire hint without
	# expanding the much more important moving landscape during the run.
	return {"identity":Rect2(18.,18.,LEFT_END-18.,112. if secondary else 96.),"score":Rect2(virtual_size.x-RIGHT_WIDTH,18.,RIGHT_WIDTH-18.,106.)}
static func fitted_text(font:Font,text:String,desired:int,max_width:float,allow_ellipsis:bool=true)->Dictionary:
	var px:=maxi(MIN_FONT_PX,desired)
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while px>MIN_FONT_PX and width>max_width:
		px-=1;width=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var displayed:=text
	var clipped:=width>max_width
	if clipped and allow_ellipsis:
		while displayed.length()>1 and font.get_string_size(displayed+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:displayed=displayed.left(-1)
		displayed+="…";width=font.get_string_size(displayed,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	return {"text":displayed,"font_px":px,"measured_width":width,"truncated":displayed!=text,"fits":width<=max_width}
