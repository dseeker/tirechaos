class_name DescentHUDArt
extends Control
# All elements are vector-drawn and resolution-independent, not debug boxes.
# The action field remains open; contrast comes from localized gradients and
# lettering shadows instead of four opaque containers.
const ImpactReadout=preload("res://scripts/career_impact_readout.gd")
const ORANGE=Color("#ff793e")
const BLUE=Color("#50e6f4")
const WHITE=Color("#fbfcff")
const muted=Color("#b8cbd0")
const DARK=Color("#121d26")
const TOP_IDENTITY_RIGHT:=534.0
const TOP_SCORE_WIDTH:=330.0
# Actual vector HUD ribbon bounds, shared with the separate objective stack.
static func objective_span(viewport_size:Vector2,compact:bool=false)->Vector2:
	if compact:return CareerCompactHUD.objective_span(viewport_size)
	var fit:=minf(viewport_size.x/1280.0,viewport_size.y/720.0)
	if HUDMotionReview.active():return Vector2(428.0*fit+12.0,viewport_size.x-274.0*fit-12.0)
	return Vector2(TOP_IDENTITY_RIGHT*fit+12.0,viewport_size.x-TOP_SCORE_WIDTH*fit-12.0)
var game: Node3D
var display_speed:=0.0
var display_score:=0.0
var pulse:=0.0
var last_score:=0
var font_heading: Font
var font_normal: Font

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	font_normal=ThemeDB.fallback_font
	font_heading=load("res://assets/fonts/BebasNeue-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/BebasNeue-Regular.ttf") else font_normal

func refresh(dt:float) -> void:
	if game==null or not is_instance_valid(game.tire): return
	display_speed=lerpf(display_speed,game.tire.linear_velocity.length()*3.6,1.0-exp(-dt*12.0))
	display_score=float(game.stage_score)
	if game.stage_score!=last_score:
		last_score=game.stage_score
		pulse=1.0
	pulse=maxf(0,pulse-dt*1.6)
	queue_redraw()

func txt(p:Vector2,s:String,px:int,c:Color=WHITE,large:bool=false,align:int=0) -> void:
	var f:=font_heading if large else font_normal
	if align!=0: p.x-=f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(0.5 if align==1 else 1.0)
	draw_string_outline(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color(0.018,0.036,0.048,0.88))
	draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func ribbon(rect:Rect2,edge:Color) -> void:
	var x:=rect.position.x
	var y:=rect.position.y
	var w:=rect.size.x
	var h:=rect.size.y
	var pts:=PackedVector2Array([Vector2(x,y),Vector2(x+w-16,y),Vector2(x+w,y+16),Vector2(x+w,y+h),Vector2(x+16,y+h),Vector2(x,y+h-16)])
	draw_polygon(pts,PackedColorArray([Color(0.035,0.060,0.075,0.94),Color(0.035,0.060,0.075,0.82),Color(0.035,0.060,0.075,0.5),Color(0.035,0.060,0.075,0.04),Color(0.035,0.060,0.075,0.30),Color(0.035,0.060,0.075,0.8)]))
	draw_line(Vector2(x,y),Vector2(x+minf(w*0.36,88),y),edge,3.0,true)

func gauge(center:Vector2,r:float,value:float,accent:Color,caption:String,reading:String,unit:String) -> void:
	# Full speed dial with discrete illuminated segments and tick marks.
	var lo:=deg_to_rad(135.0)
	var span:=deg_to_rad(270.0)
	draw_arc(center,r+2,lo,lo+span,80,Color(0.020,0.035,0.05,0.85),18,true)
	for i in 32:
		var a:=lo+span*float(i)/32.0
		var b:=lo+span*float(i+0.78)/32.0
		var live:=float(i)/32<value
		var col:=accent.lerp(ORANGE,smoothstep(0.62,1.0,float(i)/32)) if live else Color(0.45,0.56,0.61,0.34)
		draw_arc(center,r,a,b,4,col,9.0,true)
	for i in 7:
		var a:=lo+span*i/6.0
		var d:=Vector2(cos(a),sin(a))
		draw_line(center+d*(r-18),center+d*(r-9),WHITE if i%2==0 else muted,2.0,true)
	var needle_angle:=lo+span*clampf(value,0,1)
	var needle:=Vector2(cos(needle_angle),sin(needle_angle))
	draw_line(center+needle*(r-25),center+needle*(r-5),WHITE,3,true)
	txt(center+Vector2(0,-29),caption,13,muted,false,1)
	txt(center+Vector2(0,20),reading,53,WHITE,true,1)
	txt(center+Vector2(0,38),unit,15,accent,false,1)

func meter(p:Vector2,w:float,value:float,accent:Color,n:int=14) -> void:
	for i in n:
		var x:=p.x+w*float(i)/n
		var h:=w/n-3.0
		var points:=PackedVector2Array([Vector2(x+3,p.y),Vector2(x+h+3,p.y),Vector2(x+h,p.y+9),Vector2(x,p.y+9)])
		draw_colored_polygon(points,accent if float(i+1)/n<=value+0.006 else Color(0.12,0.19,0.22,0.74))

func bolt(p:Vector2,s:float,col:Color) -> void:
	var data: Array[Vector2]=[Vector2(0.55,0),Vector2(0.04,0.58),Vector2(0.42,0.58),Vector2(0.26,1),Vector2(0.96,0.38),Vector2(0.57,0.38)]
	var points:=PackedVector2Array()
	for v in data: points.append(p+v*s)
	draw_colored_polygon(points,col)

func tire_icon(p:Vector2,r:float,col:Color) -> void:
	draw_arc(p,r,0,TAU,32,col,3,true)
	draw_arc(p,r*0.48,0,TAU,24,col,2,true)
	for i in 6:
		var a:=float(i)*TAU/6
		var v:=Vector2(cos(a),sin(a))
		draw_line(p+v*(r*0.54),p+v*(r-1.0),col,1.5,true)

func star(p:Vector2,r:float,col:Color) -> void:
	var pts:=PackedVector2Array()
	for i in 10:
		var a:float=-PI/2.0+TAU*i/10.0
		pts.append(p+Vector2(cos(a),sin(a))*r*(1.0 if i%2==0 else 0.43))
	draw_colored_polygon(pts,col)

# Compact native desktop presentation shared by both existing vector HUDs.
# Uses measured real font widths and the same authoritative gameplay fields.
func _compact_text(at:Vector2,text:String,px:int,color:Color,heading:bool=false,align:int=0,max_width:float=300.,ellipsis:bool=true)->void:
	var f:=font_heading if heading else font_normal
	var m:=CareerCompactHUD.fitted_text(f,text,px,maxf(1.,max_width-6.),ellipsis)
	var label:String=m.text
	var used:int=m.font_px
	var width:float=m.measured_width
	if not bool(m.fits):return
	if align!=0:at.x-=width*(.5 if align==1 else 1.)
	draw_string_outline(f,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,used,3,Color(.018,.035,.05,.92))
	draw_string(f,at,label,HORIZONTAL_ALIGNMENT_LEFT,-1,used,color)

func _compact_glass(rect:Rect2,edge:Color,reverse:bool=false)->void:
	var a:=rect.position;var z:=rect.end
	var pts:=PackedVector2Array([a,Vector2(z.x-9.,a.y),Vector2(z.x,a.y+9.),z,Vector2(a.x+9.,z.y),Vector2(a.x,z.y-9.)])
	var dark:=Color(.025,.045,.065,.69);var soft:=Color(.025,.045,.065,.36);var clear:=Color(.025,.045,.065,.06)
	var colors:=PackedColorArray([soft,dark,dark,soft,clear,clear]) if reverse else PackedColorArray([dark,soft,clear,clear,soft,dark])
	draw_polygon(pts,colors)
	var x:=z.x-49. if reverse else a.x
	draw_line(Vector2(x,a.y),Vector2(x+49.,a.y),edge,2.1,true)

func _compact_gauge(center:Vector2,radius:float,fraction:float,accent:Color,caption:String,reading:String,unit:String)->void:
	var lo:=deg_to_rad(138.);var extent:=deg_to_rad(264.)
	draw_arc(center,radius+2.,lo,lo+extent,72,Color(.018,.035,.048,.73),12.,true)
	for i in 24:
		var a:=lo+extent*float(i)/24.;var b:=lo+extent*float(i+.78)/24.
		draw_arc(center,radius,a,b,4,accent if float(i+1)/24.<=clampf(fraction,0.,1.) else Color(.45,.56,.61,.23),6.,true)
	var angle:=lo+extent*clampf(fraction,0.,1.)
	var dir:=Vector2(cos(angle),sin(angle))
	draw_line(center+dir*(radius-14.),center+dir*(radius+5.),accent,2.1,true)
	_compact_text(center+Vector2(0.,-23.),caption,14,muted,false,1,radius*1.6,false)
	_compact_text(center+Vector2(0.,15.),reading,40,WHITE,true,1,radius*1.7,false)
	_compact_text(center+Vector2(0.,33.),unit,14,accent,false,1,radius*1.55,false)

func _draw_compact_hierarchy(fit:float,w:float,h:float,ready:bool,running:bool,launch_instrument:bool,profile:Dictionary)->void:
	var secondary:=not running
	var accent:=HUDMotionReview.ACCENT if HUDMotionReview.active() else ORANGE
	var cinematic:=CareerCompactHUD.contact_cinematic(game)
	var top:=CareerCompactHUD.top_rects(Vector2(w,h),secondary)
	var left:Rect2=top.identity;var right:Rect2=top.score
	_compact_glass(left,accent)
	_compact_text(Vector2(left.position.x+9.,left.position.y+20.),"TIRE CHAOS",22,accent,true,0,left.size.x-18.)
	var stage_name:String="KILAUEA / 2018" if is_instance_valid(game.world) and game.world.regional_profile is KilaueaSurveyRegion else str(profile.name)
	_compact_text(Vector2(left.position.x+9.,left.position.y+46.),"%02d / 06   %s"%[game.biome+1,stage_name],27,WHITE,true,0,left.size.x-18.,false)
	_compact_text(Vector2(left.position.x+9.,left.position.y+64.),game.camera_badge.text,14,BLUE,false,0,left.size.x-18.)
	var sp:Dictionary=game.effective_spec()
	_compact_text(Vector2(left.position.x+9.,left.position.y+83.),"%s  •  Ø %.2f M  •  %.2f KG"%[sp.name.to_upper(),float(sp.radius)*2.,game.tire.mass],14,WHITE,false,0,left.size.x-18.)
	if secondary:_compact_text(Vector2(left.position.x+9.,left.position.y+102.),game.unlock_label.text,14,muted,false,0,left.size.x-18.)
	_compact_glass(right,BLUE,true)
	_compact_text(Vector2(right.end.x-9.,right.position.y+18.),"STAGE SCORE",14,BLUE,false,2,right.size.x-96.,false)
	for i in 5:tire_icon(Vector2(right.position.x+12.+i*15.,right.position.y+15.),4.8,WHITE if i<game.shots else Color(.43,.51,.56,.47))
	_compact_text(Vector2(right.end.x-9.,right.position.y+61.),"%06d"%game.stage_score,43,WHITE,true,2,right.size.x-18.,false)
	meter(Vector2(right.position.x+9.,right.position.y+69.),right.size.x-18.,clampf(float(game.stage_score)/float(profile.target),0.,1.),accent,16)
	var stars:int=game.run_stars if game.state=="RESULTS" else game.stage_stars[game.biome]
	for i in 3:star(Vector2(right.position.x+12.+i*14.,right.position.y+91.),5.5,accent if i<stars else Color(.43,.51,.56,.47))
	var goal:="GOAL %d"%profile.target
	if secondary:goal+="  ·  BEST %d"%game.best_score
	_compact_text(Vector2(right.end.x-9.,right.position.y+96.),goal,14,WHITE,false,2,right.size.x-56.)
	# Existing actual bottom dock owns all controls. Position the HUD
	# relative to its live rectangle, not a duplicated layout constant.
	var panel_top:=h-15.
	if is_instance_valid(game.launch_controls) and game.launch_controls.is_visible_in_tree():
		panel_top=minf(panel_top,game.launch_controls.get_global_rect().position.y/fit)
	var gy:=minf(h-83.,panel_top-78.)
	if not launch_instrument:
		var center:=Vector2(87.,gy)
		if ready:
			_compact_gauge(center,56.,game.speed/maxf(.001,game.power_slider.max_value),accent,"POWER","%02d"%roundi(game.speed),"M/S")
			var cp:=Vector2(174.,gy+5.)
			draw_arc(cp,23.,0.,TAU,32,Color(.04,.08,.12,.8),7.,true)
			var direction:=Vector2(sin(game.aim),-cos(game.aim))
			draw_line(cp-direction*10.,cp+direction*22.,BLUE,3.,true)
			draw_colored_polygon(PackedVector2Array([cp+direction*25.,cp+direction*10.+direction.orthogonal()*6.,cp+direction*10.-direction.orthogonal()*6.]),BLUE)
			_compact_text(cp+Vector2(0.,42.),game.aim_readout.text.get_slice("/",1).strip_edges(),14,WHITE,true,1,118.)
		else:
			var kmh:float=game.tire.linear_velocity.length()*3.6
			_compact_gauge(center,56.,kmh/160.,BLUE,"VELOCITY","%03d"%roundi(kmh),"KM/H")
			_compact_text(Vector2(155.,gy-9.),"%03d"%roundi(game.top_speed*3.6),28,WHITE,true,0,124.,false)
			_compact_text(Vector2(156.,gy+10.),"TOP KM/H",14,muted,false,0,124.)
			_compact_text(Vector2(155.,gy+30.),"%dm  ·  %d RPM"%[roundi(game.total_path),roundi(game.tire.angular_velocity.length()*60./TAU)],14,muted,false,0,174.)
		var combo_box:=Rect2(w-222.,gy-64.,204.,116.)
		_compact_glass(combo_box,accent,true)
		var active:int=game.combo if game.time-game.last_hit<=2. else 0
		_compact_text(combo_box.position+Vector2(10.,19.),"COMBO  %02d"%active,14,accent,false,0,188.,false)
		_compact_text(Vector2(combo_box.end.x-9.,combo_box.position.y+43.),"×%.1f"%game.MULTIPLIERS[clampi(active-1,0,4)],36,WHITE,true,2,188.,false)
		meter(combo_box.position+Vector2(9.,49.),combo_box.size.x-18.,float(active)/5.,accent,10)
		var energy:float=.5*game.tire.mass*pow(game.last_impact_speed/3.6,2.)/1000.
		_compact_text(combo_box.position+Vector2(10.,75.),ImpactReadout.energy(energy,game.last_impulse>0.),14,WHITE,false,0,184.,false)
		_compact_text(combo_box.position+Vector2(10.,93.),ImpactReadout.load(game.last_force_kn,game.last_impulse>0.),14,WHITE,false,0,184.,false)
		_compact_text(combo_box.position+Vector2(10.,110.),game.last_impact_kind,14,muted,false,0,184.)
	# Preserve the genuine hit/result text. Its center is placed AFTER the
	# live objective labels, so wrapping never overwrites the hit message.
	var objective_bottom:=0.
	if is_instance_valid(game.objective_column):objective_bottom=game.objective_column.get_global_rect().end.y/fit
	var event_y:=maxf(146.,objective_bottom+18.)
	if cinematic or game.slow_time>0.:
		_compact_text(Vector2(w*.5,event_y),"IMPACT CAM  /  %.1f×"%game.cinematic_factor,20,accent,true,1,520.,false)
		event_y+=23.
	if running or game.state=="RESULTS":
		_compact_text(Vector2(w*.5,event_y),game.event_label.text,22,WHITE,true,1,576.)
	if running and not game.paused and not cinematic:
		_compact_text(Vector2(w*.5,h-12.),"C  CAMERA      P  PAUSE      M  AUDIO",14,muted,false,1,550.)

func _draw() -> void:
	if game==null or not is_instance_valid(game.tire) or font_heading==null: return
	var fit:=minf(size.x/1280.0,size.y/720.0)
	var virtual_size:=size/fit
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*fit)
	var w:=virtual_size.x
	var h:=virtual_size.y
	var running: bool=game.state=="RUNNING"
	var ready: bool=game.state=="READY"
	var launch_instrument:bool=ready and game.career_launch_review_active()
	var profile: Dictionary=MountainWorld.BIOMES[game.biome]
	if CareerCompactHUD.active_for(game,size):
		_draw_compact_hierarchy(fit,w,h,ready,running,launch_instrument,profile)
		return
	# Brand and location.
	ribbon(Rect2(24,22,TOP_IDENTITY_RIGHT-24.0,116),ORANGE)
	tire_icon(Vector2(43,41),12,ORANGE)
	txt(Vector2(64,49),"TIRE CHAOS",30,ORANGE,true)
	var stage_name:String="KILAUEA / 2018" if is_instance_valid(game.world) and game.world.regional_profile is KilaueaSurveyRegion else str(profile.name)
	txt(Vector2(25,82),"%02d / 06     %s"%[game.biome+1,stage_name],32,WHITE,true)
	txt(Vector2(25,105),game.camera_badge.text,14,BLUE)
	txt(Vector2(25,127),game.unlock_label.text,13,muted)
	# Opposite side: objective score, tire inventory and progress.
	ribbon(Rect2(w-TOP_SCORE_WIDTH,22,TOP_SCORE_WIDTH-24.0,117),BLUE)
	if game.exploration_mode:
		txt(Vector2(w-35,46),"SESSION SCORE",15,BLUE,false,2)
		txt(Vector2(w-35,96),"%06d"%roundi(display_score),52,WHITE.lerp(ORANGE,pulse*0.35),true,2)
		txt(Vector2(w-35,125),"FREE THROWS  •  NO CAREER RECORD",14,muted,false,2)
	else:
		txt(Vector2(w-35,46),"STAGE SCORE",15,BLUE,false,2)
		txt(Vector2(w-35,96),"%06d"%roundi(display_score),52,WHITE.lerp(ORANGE,pulse*0.35),true,2)
		meter(Vector2(w-319,106),284,clampf(float(game.stage_score)/float(profile.target),0,1),ORANGE,18)
		txt(Vector2(w-35,135),"/ %d    ·    BEST %d"%[profile.target,game.best_score],14,muted,false,2)
		var stars:int=game.run_stars if game.state=="RESULTS" else game.stage_stars[game.biome]
		for j in 3:
			star(Vector2(w-311+j*19,128),8.0,Color("#ffbd58") if j<stars else Color(0.5,0.58,0.61,0.45))
		if ready:
			txt(Vector2(w-35,153),("2★ %d  ·  3★ WITH OBJECTIVE" if game.next_gen_career else "2★ %d  ·  3★ IN ≤2 TIRES")%ceili(float(profile.target)*1.15),12,muted,false,2)
	var tire_style:Color=Color(TireSpec.ACCENTS[game.tire_index])
	if game.next_gen_career:
		var sp:Dictionary=game.effective_spec()
		txt(Vector2(28,154),"%s  ·  Ø %.2f M  ·  %.2f KG"%[sp.name.to_upper(),float(sp.radius)*2.0,game.tire.mass],13,Color("#d6e0d9"))
	else:
		txt(Vector2(28,154),TireSpec.SPECS[game.tire_index].name.to_upper()+"  ·  "+game.powers.status(game.tire_index),13,tire_style)
	if game.tire_index==TireSpec.Type.ROCKET and running:
		txt(Vector2(w*0.5,h-45),"PRESS B IN MID-AIR" if game.powers.boost_left else "ROCKET BOOST SPENT",19,BLUE,true,1)
	for i in 0 if game.exploration_mode else 5:
		tire_icon(Vector2(w-312+i*23,49),7.3,WHITE if i<game.shots else Color(0.42,0.51,0.57,0.45))
	# Only localized dark radial rings: no box surrounding telemetry.
	var gy:=h-94.0 if running and not game.paused else h-226.0
	var gcenter:=Vector2(119,gy)
	if ready and not launch_instrument:
		gauge(gcenter,76,game.speed/game.power_slider.max_value,ORANGE,"LAUNCH POWER","%02d"%roundi(game.speed),"M/S")
		# Live compass / aim arrow (exact absolute heading).
		var cp:=Vector2(232,gy+4)
		draw_arc(cp,27,0,TAU,40,Color(0.07,0.12,0.16,0.88),8,true)
		draw_arc(cp,27,0,TAU,40,Color(0.47,0.66,0.72,0.70),1.5,true)
		var d:=Vector2(sin(game.aim),-cos(game.aim))
		draw_line(cp-d*15,cp+d*25,BLUE,3,true)
		draw_colored_polygon(PackedVector2Array([cp+d*28,cp+d*15+d.orthogonal()*7,cp+d*15-d.orthogonal()*7]),BLUE)
		txt(cp+Vector2(0,50),"%+.0f°"%rad_to_deg(game.aim),20,WHITE,true,1)
		txt(Vector2(25,gy+99),"CHOOSE YOUR LINE  ·  360°",15,BLUE)
	elif not ready:
		gauge(gcenter,76,display_speed/160.0,BLUE,"VELOCITY","%03d"%roundi(display_speed),"KM/H")
		txt(Vector2(224,gy-5),"%03d"%roundi(game.top_speed*3.6),32,WHITE,true)
		txt(Vector2(224,gy+16),"TOP KM/H",12,muted)
		txt(Vector2(224,gy+42),"%dm  ·  %d RPM"%[roundi(game.total_path),roundi(game.tire.angular_velocity.length()*60.0/TAU)],13,muted)
	# Positive feedback: a bespoke bolt badge, glowing chain multiplier and
	# estimated load & energy scale. Use explicit labels for physical estimates.
	if not launch_instrument:
		var rx:=w-302.0
		var ry:=gy-74.0
		var active: int=game.combo if game.time-game.last_hit<=2.0 else 0
		var accent:=ORANGE.lerp(Color("#ffdf88"),pulse*0.65)
		ribbon(Rect2(rx-14,ry-5,288,161),accent)
		bolt(Vector2(rx,ry+3),35.0,accent)
		txt(Vector2(rx+46,ry+17),"COMBO  %02d"%active,17,accent)
		txt(Vector2(w-34,ry+55),"×%.1f"%game.MULTIPLIERS[clampi(active-1,0,4)],49,WHITE,true,2)
		meter(Vector2(rx,ry+62),253,float(active)/5.0,accent,10)
		var energy:float=0.5*game.tire.mass*pow(game.last_impact_speed/3.6,2.0)/1000.0
		txt(Vector2(rx,ry+92),ImpactReadout.energy(energy,game.last_impulse>0.0) if ImpactReadout.active() else "HIT ENERGY EST.   %.1f kJ"%energy,14,muted)
		meter(Vector2(rx,ry+100),253,clampf(energy/10.0,0,1),BLUE,16)
		txt(Vector2(rx,ry+133),"%s   ·   %s"%[game.last_impact_kind,ImpactReadout.load(game.last_force_kn,game.last_impulse>0.0)] if ImpactReadout.active() else "%s   ·   %.1f kN EST."%[game.last_impact_kind,game.last_force_kn],14,WHITE)
	if game.slow_time>0.0:
		txt(Vector2(w*0.5,160),"IMPACT CAM   /   0.3×",29,ORANGE,true,1)
	if running or game.state=="RESULTS": txt(Vector2(w*0.5,194),game.event_label.text,27,WHITE,true,1)
	elif ready and not launch_instrument: txt(Vector2(w*0.5,h-138),"PICK A DIRECTION • RELEASE TO ROLL",18,muted,true,1)
	if running and not game.paused:
		txt(Vector2(w*0.5,h-15),"C  CAMERA      P  PAUSE      M  AUDIO",13,muted,false,1)
