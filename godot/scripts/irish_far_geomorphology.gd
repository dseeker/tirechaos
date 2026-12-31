extends RefCounted
## Existing licensed Copernicus GLO30 Wicklow terrain reference, adapted as
## nonperiodic broad and smaller source residual landforms. Not a new survey.
## Bake once to 8m scalar posts; actual render and physical terrain still use
## the normal authoritative 2m collision field. No effects/forces/route fit.
const SOURCE=preload("res://assets/elevation/wicklow_reference.tres")
const STEP:=8.
var minimum:=Vector2.ZERO
var dims:=Vector2i.ZERO
var field:=PackedFloat32Array()
var build_ms:=0.
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_far_geomorphology") and ExperimentalFeatures.unavailable_reason(&"irish_far_geomorphology").is_empty()
static func weight(x:float,z:float)->float:
	# Leave the opening, entire active central descent, all existing ponds
	# (including their dry shoulders) and continuous brook corridor exact.
	var flanks:=smoothstep(180.,340.,x)*smoothstep(220.,380.,absf(z))
	var valley:=smoothstep(840.,1020.,x)
	var interior:= (1.-smoothstep(1220.,1280.,x))*(1.-smoothstep(440.,480.,absf(z)))
	return (1.-(1.-flanks)*(1.-valley))*interior
static func source_blur(x:float,z:float,span:float)->float:
	var sum:=0.
	for i in range(-1,2):
		for j in range(-1,2):
			var w:=float((2 if i==0 else 1)*(2 if j==0 else 1))
			sum+=w*SOURCE.sample(x+float(i)*span,z+float(j)*span)
	return sum/16.
static func lobe(q:Vector2,c:Vector2,angle:float,major:float,minor:float,h:float)->float:
	var v:Vector2=(q-c).rotated(-deg_to_rad(angle))
	return h*exp(-pow(v.x/major,2.)-pow(v.y/minor,2.))
static func source_shape(x:float,z:float)->float:
	# World/source remap stays inside the same existing reference field even
	# at the full physical boundaries plus all blur taps. Two actual source
	# wavelength bands, bounded vertical adaptation; remove repetitive wave
	# train from these regions rather than simply superimposing extra noise.
	var sx:=x*.76-210.;var sz:=z*.90
	var broad:=source_blur(sx,sz,24.)-source_blur(sx,sz,105.)
	var smaller:=source_blur(sx,sz,8.)-source_blur(sx,sz,42.)
	var shaped:=9.*tanh(broad*.11/9.)+3.5*tanh(smaller*.08/3.5)
	# Sparse authored glacial-style knolls, broad meadow hollows and flanks:
	# distinct oblique shapes; not a repeated lattice or actual named survey.
	var q:=Vector2(x,z)
	shaped+=lobe(q,Vector2(1080.,-270.),35.,140.,66.,7.)
	shaped+=lobe(q,Vector2(1060.,125.),-20.,105.,90.,-5.)
	shaped+=lobe(q,Vector2(1170.,280.),50.,100.,72.,8.)
	shaped+=lobe(q,Vector2(1080.,-20.),-35.,115.,60.,4.)
	shaped+=lobe(q,Vector2(410.,-340.),15.,85.,44.,3.8)
	shaped+=lobe(q,Vector2(570.,345.),-33.,115.,50.,-4.5)
	return shaped
func prepare(lo:Vector2,hi:Vector2)->void:
	var started:=Time.get_ticks_usec()
	minimum=lo
	dims=Vector2i((hi-lo)/STEP)+Vector2i.ONE
	field.resize(dims.x*dims.y)
	for iz in dims.y:
		for ix in dims.x:
			var q:=minimum+Vector2(ix,iz)*STEP
			field[iz*dims.x+ix]=source_shape(q.x,q.y)
	build_ms=float(Time.get_ticks_usec()-started)/1000.
func sample(x:float,z:float)->float:
	if field.is_empty():return 0.
	var q:=((Vector2(x,z)-minimum)/STEP).clamp(Vector2.ZERO,Vector2(dims-Vector2i.ONE))
	var a:=Vector2i(q.floor());var b:=Vector2i(mini(dims.x-1,a.x+1),mini(dims.y-1,a.y+1))
	return lerpf(lerpf(field[a.y*dims.x+a.x],field[a.y*dims.x+b.x],q.x-float(a.x)),lerpf(field[b.y*dims.x+a.x],field[b.y*dims.x+b.x],q.x-float(a.x)),q.y-float(a.y))
