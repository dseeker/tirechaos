class_name CinematicHUDArt
extends DescentHUDArt
## Actual vector game HUD. Small typography shadows, open telemetry, smooth
## colour accents, real numeric speed, native and Web safe-area geometry.
const CREAM:=Color("#f6f7ed")
const SECONDARY:=Color("#c8dce2")
const AMBER:=Color("#ffb66b")
const TURQUOISE:=Color("#68e2eb")
const DARK_GLASS:=Color(0.025,0.045,0.065,0.86)
const ID_RIGHT:=428.0
const SCORE_WIDTH:=260.0
var live_speed:=0.0
var impact_age:=10.0
var score_age:=10.0
var previous_impacts:=-1
var motion_reduced:=false
var visual_combo:=0
var visual_tween:=0.0

func refresh(dt:float)->void:
	if game==null or not is_instance_valid(game.tire):return
	motion_reduced=HUDMotionReview.reduced(self)
	live_speed=game.tire.linear_velocity.length()*3.6
	display_speed=live_speed if motion_reduced else lerpf(display_speed,live_speed,1.0-exp(-dt*12.0))
	display_score=float(game.stage_score)
	if last_score!=game.stage_score:
		last_score=game.stage_score
		score_age=0.0
	if previous_impacts!=game.impact_count:
		if previous_impacts>=0:impact_age=0.0
		previous_impacts=game.impact_count
	score_age=minf(score_age+dt,1.0)
	impact_age=minf(impact_age+dt,1.0)
	pulse=0.0 if motion_reduced else float(Tween.interpolate_value(1.0,-1.0,minf(score_age,.42),.42,Tween.TRANS_CUBIC,Tween.EASE_OUT))
	visual_tween=0.0 if motion_reduced else float(Tween.interpolate_value(1.0,-1.0,minf(impact_age,.60),.60,Tween.TRANS_CUBIC,Tween.EASE_OUT))
	queue_redraw()

# Same fixed identity ribbon; compact mode/spacing before sacrificing real camera, surface or slow factor.
static func _badge_px(font:Font,text:String,max_width:float)->int:
	for px in range(14,10,-1):
		if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=max_width:return px
	return 11
static func camera_badge_display(font:Font,badge:String)->Dictionary:
	const MAX_WIDTH:=390.0
	var text:=badge
	var px:=_badge_px(font,text,MAX_WIDTH)
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>MAX_WIDTH:
		text=text.replace("FREE EXPLORATION (NO RECORDS)","EXPLORE (NO RECORDS)").replace("  ·  "," · ").replace("  /  "," / ")
		px=_badge_px(font,text,MAX_WIDTH)
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>MAX_WIDTH:
		# Keep explicit slow status and actual multiplier in the smaller ribbon.
		text=text.replace("SLOW MOTION ","SLOW ")
		px=_badge_px(font,text,MAX_WIDTH)
	# Forward compatibility with a future unusually long mode: shorten only
	# its prefix before allowing the generic paint_text ellipsis to trim cues.
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>MAX_WIDTH:
		var split:=text.find(" / ")
		if split>0:
			var mode:=text.left(split);var rest:=text.substr(split)
			while mode.length()>1 and font.get_string_size(mode+"…"+rest,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>MAX_WIDTH:mode=mode.left(-1)
			text=mode+"…"+rest
	return {"text":text,"px":px,"width":font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x}
static func camera_footer_text(compatibility:bool)->String:
	# L toggles the existing scene optics overlay; Web/GL offers reduced effects only.
	return "C  CAMERA    L  OPTICS (REDUCED)    P  PAUSE    M  AUDIO" if compatibility else "C  CAMERA    L  OPTICS    P  PAUSE    M  AUDIO"

func paint_text(at:Vector2,s:String,px:int,col:Color=CREAM,heading:bool=false,align:int=0,max_width:float=0.)->void:
	var f:=font_heading if heading else font_normal
	if max_width>0.0:
		while px>11 and f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:px-=1
		if f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:
			while s.length()>1 and f.get_string_size(s+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>max_width:s=s.left(-1)
			s+="…"
	if align!=0:at.x-=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
	draw_string_outline(f,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3 if px<=14 else 2,Color(.018,.035,.05,.90))
	draw_string(f,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func glass(rect:Rect2,edge:Color,reverse:bool=false,alpha:float=.84)->void:
	var a:=rect.position;var z:=rect.end
	var pts:=PackedVector2Array([a,Vector2(z.x-10,a.y),Vector2(z.x,a.y+10),z,Vector2(a.x+10,z.y),Vector2(a.x,z.y-10)])
	var dark:=Color(DARK_GLASS.r,DARK_GLASS.g,DARK_GLASS.b,alpha)
	var medium:=Color(DARK_GLASS.r,DARK_GLASS.g,DARK_GLASS.b,alpha*.68)
	var clear:=Color(DARK_GLASS.r,DARK_GLASS.g,DARK_GLASS.b,.12)
	var colors:=PackedColorArray([medium,dark,dark,medium,clear,clear]) if reverse else PackedColorArray([dark,medium,clear,clear,medium,dark])
	draw_polygon(pts,colors)
	var x:=z.x-66. if reverse else a.x
	draw_line(Vector2(x,a.y),Vector2(x+66,a.y),edge,2.4,true)

func line_meter(p:Vector2,w:float,value:float,col:Color,thickness:float=4.0)->void:
	draw_line(p,p+Vector2(w,0),Color(.20,.34,.41,.62),thickness,true)
	if value>.001:draw_line(p,p+Vector2(w*clampf(value,0.,1.),0),col,thickness,true)

func dial(center:Vector2,r:float,value:float,reading:String,unit:String,label:String,accent:Color)->void:
	var lo:=deg_to_rad(138.)
	var extent:=deg_to_rad(264.)
	draw_arc(center,r+2,lo,lo+extent,96,Color(.014,.025,.038,.86),15,true)
	draw_arc(center,r-10,lo,lo+extent,80,Color(.10,.24,.31,.76),1.2,true)
	for i in 28:
		var begin:=lo+extent*float(i)/28.
		var end:=lo+extent*float(i+.82)/28.
		var live:=float(i)/28.<value
		var col:=accent.lerp(AMBER,smoothstep(.70,1.0,float(i)/28.)) if live else Color(.36,.50,.58,.35)
		draw_arc(center,r,begin,end,4,col,6.1,true)
	for i in 7:
		var angle:=lo+extent*i/6.0;var v:=Vector2(cos(angle),sin(angle))
		draw_line(center+v*(r-18),center+v*(r-11),CREAM if i%2==0 else SECONDARY,1.5,true)
	var angle:=lo+extent*clampf(value,0,1)
	var v:=Vector2(cos(angle),sin(angle))
	draw_line(center+v*(r-25),center+v*(r+7),CREAM,2.6,true)
	paint_text(center+Vector2(0,-29),label,13,SECONDARY,false,1)
	paint_text(center+Vector2(0,19),reading,53,CREAM,true,1)
	paint_text(center+Vector2(0,37),unit,13,accent,false,1)

func heading_arrow(center:Vector2,angle:float,bearing:String)->void:
	draw_arc(center,20,0,TAU,40,Color(.07,.15,.21,.9),9,true)
	draw_arc(center,20,0,TAU,40,Color(.43,.66,.72,.72),1.4,true)
	var v:=Vector2(sin(angle),-cos(angle))
	draw_line(center-v*11,center+v*15,TURQUOISE,2.5,true)
	draw_colored_polygon(PackedVector2Array([center+v*22,center+v*10+v.orthogonal()*6,center+v*10-v.orthogonal()*6]),TURQUOISE)
	paint_text(center+Vector2(0,35),bearing,16,CREAM,true,1)

func _draw()->void:
	if game==null or not is_instance_valid(game.tire) or font_heading==null or size.x<=0 or size.y<=0:return
	var fit:=minf(size.x/1280.,size.y/720.)
	if fit<=0:return
	var virtual_size:=size/fit
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*fit)
	var w:=virtual_size.x;var h:=virtual_size.y
	var ready:bool=game.state=="READY";var running:bool=game.state=="RUNNING"
	var profile:Dictionary=MountainWorld.BIOMES[game.biome]
	var orange:=HUDMotionReview.ACCENT
	# Narrow edge-weighted ribbons allow a much wider central objective span.
	glass(Rect2(24,22,ID_RIGHT-24.,121),orange,false,.92)
	tire_icon(Vector2(43,38),9.5,orange)
	paint_text(Vector2(59,44),"TIRE CHAOS  /  REFORGED",22,orange,true)
	var stage_name:String="KILAUEA / 2018" if is_instance_valid(game.world) and game.world.regional_profile is KilaueaSurveyRegion else str(profile.name)
	paint_text(Vector2(25,75),"%02d  /  06   %s"%[game.biome+1,stage_name],31,CREAM,true,0,390.)
	var badge:=camera_badge_display(font_normal,game.camera_badge.text)
	paint_text(Vector2(26,95),badge.text,badge.px,TURQUOISE,false,0,390.)
	paint_text(Vector2(26,114),game.unlock_label.text,13,SECONDARY,false,0,390.)
	if game.next_gen_career:
		var sp:Dictionary=game.effective_spec()
		paint_text(Vector2(26,136),"%s  •  Ø %.2f M  •  %.2f KG"%[sp.name.to_upper(),float(sp.radius)*2.,game.tire.mass],14,CREAM,false,0,395.)
	else:
		paint_text(Vector2(26,136),TireSpec.SPECS[game.tire_index].name.to_upper()+"  •  "+game.powers.status(game.tire_index),13,CREAM,false,0,395.)
	glass(Rect2(w-SCORE_WIDTH-14.,22,SCORE_WIDTH-10.,116),TURQUOISE,true,.92)
	paint_text(Vector2(w-35,40),"SESSION SCORE" if game.exploration_mode else "STAGE SCORE",13,TURQUOISE,false,2)
	paint_text(Vector2(w-35,86),"%06d"%roundi(display_score),52,CREAM.lerp(AMBER,pulse*.25),true,2)
	if game.exploration_mode:
		paint_text(Vector2(w-35,111),"FREE THROWS / NO RECORD",12,SECONDARY,false,2)
	else:
		line_meter(Vector2(w-260.,95),225.,float(game.stage_score)/float(profile.target),orange)
		paint_text(Vector2(w-35,113),"GOAL %d   /   BEST %d"%[profile.target,game.best_score],13,SECONDARY,false,2)
		var stars:int=game.run_stars if game.state=="RESULTS" else game.stage_stars[game.biome]
		for i in 3:star(Vector2(w-259.+i*17.,126),6.,AMBER if i<stars else Color(.43,.51,.56,.47))
		for i in 5:tire_icon(Vector2(w-263.+i*20.,40),6.,CREAM if i<game.shots else Color(.42,.51,.57,.45))
		if ready:paint_text(Vector2(w-35,130),("2★ %d • 3★ OBJECTIVE" if game.next_gen_career else "2★ %d • 3★ ≤ 2 TIRES")%ceili(float(profile.target)*1.15),12,SECONDARY,false,2)
	# Dial sits fully above the real launch panel or at lower left during run.
	var gy:=h-94. if running and not game.paused else h-222.
	var center:=Vector2(105.,gy)
	if ready:
		dial(center,65.,game.speed/game.power_slider.max_value,"%.1f"%game.speed,"M/S","LAUNCH POWER",orange)
		var heading_text:String=game.aim_readout.text
		heading_arrow(Vector2(211.,gy-5),game.aim,heading_text.get_slice("/",1).strip_edges())
		paint_text(Vector2(174.,gy+47),"AIM / POWER",11,SECONDARY)
		paint_text(Vector2(25.,gy+81),"PICK A LINE  •  DRAG TO LAUNCH",13,TURQUOISE)
	else:
		dial(center,65.,display_speed/160.,"%03d"%roundi(live_speed),"KM/H","VELOCITY",TURQUOISE)
		paint_text(Vector2(183.,gy-15),"%03d"%roundi(game.top_speed*3.6),35,CREAM,true)
		paint_text(Vector2(185.,gy+1),"TOP KM/H",11,SECONDARY)
		paint_text(Vector2(185.,gy+22),"%dm  /  %d RPM"%[roundi(game.total_path),roundi(game.tire.angular_velocity.length()*60./TAU)],12,SECONDARY)
	# Compact lower-right impact telemetry; no opaque box over centre.
	var rx:=w-260.;var ry:=gy-67.
	var combo:int=game.combo if game.time-game.last_hit<=2. else 0
	visual_combo=combo
	var glow:=orange.lerp(AMBER,visual_tween*.55)
	glass(Rect2(rx-10.,ry-4.,244.,132.),glow,true,.72)
	bolt(Vector2(rx,ry+1.),23.+visual_tween*2.,glow)
	paint_text(Vector2(rx+29.,ry+15),"COMBO  %02d"%combo,14,glow)
	paint_text(Vector2(w-35.,ry+49),"×%.1f"%game.MULTIPLIERS[clampi(combo-1,0,4)],42,CREAM,true,2)
	var remaining:=clampf(1.-(game.time-game.last_hit)/2.,0.,1.) if combo>0 else 0.
	line_meter(Vector2(rx,ry+56),225.,remaining,glow,4.)
	var energy:float=.5*game.tire.mass*pow(game.last_impact_speed/3.6,2.)/1000.
	paint_text(Vector2(rx,ry+76),"HIT  %.1f kJ EST."%energy,12,SECONDARY)
	paint_text(Vector2(w-35,ry+76),"%.1f kN EST."%game.last_force_kn,12,CREAM,false,2)
	line_meter(Vector2(rx,ry+83),225.,energy/10.,TURQUOISE,3.)
	paint_text(Vector2(rx,ry+104),game.last_impact_kind,14,CREAM,false,0,225.)
	if game.slow_time>0.:
		paint_text(Vector2(w*.5,158),"IMPACT CAM  /  %.1f×"%game.cinematic_factor,25,orange,true,1)
	if running or game.state=="RESULTS":
		paint_text(Vector2(w*.5,188),game.event_label.text,25,CREAM,true,1,w*.52)
	elif ready:
		paint_text(Vector2(w*.5,h-138.),"PICK A DIRECTION  /  RELEASE TO ROLL",17,SECONDARY,true,1)
	if game.tire_index==TireSpec.Type.ROCKET and running:
		paint_text(Vector2(w*.5,h-45.),"PRESS B IN MID-AIR" if game.powers.boost_left else "ROCKET BOOST SPENT",19,TURQUOISE,true,1)
	if running and not game.paused:
		paint_text(Vector2(w*.5,h-15.),camera_footer_text(WebProfile.compatibility()),12,SECONDARY,false,1)

func visual_snapshot()->Dictionary:
	var fit:=minf(size.x/1280.,size.y/720.) if size.x>0 and size.y>0 else 1.
	return {"backend":"native_theme_vector","reduced":motion_reduced,"score_pulse":pulse,"impact_pulse":visual_tween,"displayed_speed":live_speed,"gauge_speed":display_speed,"combo":visual_combo,"score":display_score,"fit":fit,"viewport":[size.x,size.y],"objective_span":[ID_RIGHT*fit+12.,size.x-(SCORE_WIDTH+14.)*fit-12.]}
