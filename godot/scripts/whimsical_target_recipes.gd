class_name WhimsicalTargetRecipes
extends RefCounted
## Original humorous physical prop recipes. All authored silhouettes are
## separate actual meshes with matched component convex hulls; no borrowed
## brand marks, weapon, animal harm, effects-only or renamed crate recipes.
const FLAG:="--whimsical-targets"
const REGIONS=[
	["abandoned_upright_piano","festival_duck","runaway_cheese"],
	["giant_teacup","red_phone_box"],
	["cable_gondola","giant_hiking_boot"],
	["volcanic_lava_lamp","giant_frying_pan"],
	["snowman","giant_ski_goggles"],
	["grounded_weather_balloon","research_pod"]
]
const LABELS={"abandoned_upright_piano":"ABANDONED UPRIGHT PIANO","festival_duck":"GIANT FESTIVAL DUCK","runaway_cheese":"RUNAWAY CHEESE WHEEL","giant_teacup":"GIANT PORCELAIN TEACUP","red_phone_box":"LONELY RED PHONE BOX","cable_gondola":"UNCOUPLED CABLE GONDOLA","giant_hiking_boot":"GIANT HIKING BOOT","volcanic_lava_lamp":"GIANT LAVA LAMP (INERT)","giant_frying_pan":"GIANT FRYING PAN","snowman":"SNOWMAN","giant_ski_goggles":"GIANT SKI GOGGLES","grounded_weather_balloon":"GROUNDED WEATHER BALLOON","research_pod":"ABANDONED RESEARCH POD"}
const MASS={"abandoned_upright_piano":88.0,"festival_duck":2.8,"runaway_cheese":12.5,"giant_teacup":19.0,"red_phone_box":94.0,"cable_gondola":132.0,"giant_hiking_boot":21.0,"volcanic_lava_lamp":24.0,"giant_frying_pan":41.0,"snowman":26.0,"giant_ski_goggles":8.0,"grounded_weather_balloon":11.0,"research_pod":105.0}
static func allowed()->bool:return WorldPreviewProfile.enabled(FLAG)
static func ids(region:int)->Array:return REGIONS[clampi(region,0,5)]
static func has(id:String)->bool:return MASS.has(id)
static func author(b,id:String)->void:
	match id:
		"abandoned_upright_piano":
			b.box(Vector3(0,.84,.12),Vector3(1.34,.83,.50),"wood")
			b.box(Vector3(0,1.28,.10),Vector3(1.42,.09,.63),"piano")
			b.box(Vector3(0,.49,-.13),Vector3(1.36,.16,.72),"piano")
			for x in [-.57,.57]:
				b.box(Vector3(x,.24,-.26),Vector3(.13,.48,.12),"wood")
				b.box(Vector3(x,.055,.15),Vector3(.22,.11,.58),"piano")
			b.box(Vector3(0,.30,.24),Vector3(.83,.46,.15),"wood")
			# Recognizable individually shaped keyboard and exposed pedals.
			for i in 12:b.box(Vector3(-.57+float(i)*.103,.595,-.38),Vector3(.098,.047,.31),"ivory")
			for i in [0,1,3,4,5,7,8,10]:b.box(Vector3(-.52+float(i)*.103,.627,-.34),Vector3(.058,.05,.22),"piano")
			for x in [-.12,.12]:b.box(Vector3(x,.105,-.18),Vector3(.065,.04,.22),"metal")
		"festival_duck":
			# Oversized fictional vinyl parade sculpture, inflated-looking
			# rounded shell modules; not a live duck or wildlife target.
			b.round_(Vector3(0,.48,0),Vector3(1.46,.92,1.03),"duck_yellow",Vector3.ZERO,.05)
			b.round_(Vector3(.39,.99,0),Vector3(.73,.73,.68),"duck_yellow",Vector3.ZERO,.05)
			b.round_(Vector3(.88,.94,0),Vector3(.43,.23,.49),"beak",Vector3.ZERO,.06)
			b.round_(Vector3(-.63,.69,0),Vector3(.43,.42,.55),"duck_yellow",Vector3(0,0,.4),.05)
			for side in [-1,1]:
				b.round_(Vector3(-.13,.53,.45*side),Vector3(.75,.49,.19),"duck_yellow",Vector3(0,0,-.18),.05)
				b.round_(Vector3(.52,1.12,.30*side),Vector3(.11,.12,.045),"piano",Vector3.ZERO,.05)
			b.box(Vector3(0,.025,0),Vector3(.38,.05,.26),"rubber",Vector3.ZERO,.10)
		"runaway_cheese":
			b.cyl(Vector3(0,.48,0),Vector3(.94,.28,.94),"cheese",Vector3(0,0,PI/2))
			for x in [-.148,.148]:b.cyl(Vector3(x,.48,0),Vector3(.89,.025,.89),"cheese_gold",Vector3(0,0,PI/2))
			for x in [-.164,.164]:
				for p in [Vector2(-.22,.08),Vector2(.16,.18),Vector2(.06,-.21),Vector2(-.13,-.11)]:b.round_(Vector3(x,.48+p.x,p.y),Vector3(.012,.10,.10),"cheese_gold",Vector3.ZERO,.05)
		"giant_teacup":
			b.cyl(Vector3(0,.055,0),Vector3(1.45,.11,1.45),"ceramic")
			b.cyl(Vector3(0,.19,0),Vector3(.80,.15,.80),"ceramic")
			# Open cup, 12 actual shell facets rather than a solid cylinder;
			# rims and handle do not block empty interior with a proxy hull.
			for i in 12:
				var a:=TAU*float(i)/12.
				var p:=Vector3(cos(a)*.47,.52,sin(a)*.47)
				b.box(p,Vector3(.26,.64,.065),"ceramic",Vector3(0,PI/2-a,0))
				b.rod(Vector3(cos(a)*.53,.84,sin(a)*.53),Vector3(cos(a+TAU/12)*.53,.84,sin(a+TAU/12)*.53),.025,"ceramic_blue")
			b.ring(Vector3(.76,.55,0),.245,.055,"ceramic",10)
		"red_phone_box":
			b.box(Vector3(0,.10,0),Vector3(.83,.2,.83),"phone_red")
			b.box(Vector3(0,1.78,0),Vector3(.90,.16,.90),"phone_red")
			b.round_(Vector3(0,1.88,0),Vector3(.92,.24,.92),"phone_red")
			for x in [-.36,.36]:
				for z in [-.36,.36]:b.box(Vector3(x,.94,z),Vector3(.10,1.65,.10),"phone_red")
			for z in [-.37,.37]:
				b.box(Vector3(0,.35,z),Vector3(.63,.39,.07),"phone_red")
				for y in [.65,1.13,1.59]:b.box(Vector3(0,y,z),Vector3(.63,.063,.078),"phone_red")
				b.box(Vector3(0,1.12,z),Vector3(.055,.91,.07),"phone_red")
				b.box(Vector3(0,1.10,z+.02),Vector3(.57,.87,.035),"glass_blue",Vector3.ZERO,.2)
			for x in [-.37,.37]:
				b.box(Vector3(x,1.10,0),Vector3(.035,.87,.57),"glass_blue",Vector3.ZERO,.2)
				b.box(Vector3(x,.34,0),Vector3(.075,.39,.63),"phone_red")
			b.box(Vector3(0,1.69,-.423),Vector3(.58,.12,.025),"ivory")
		"cable_gondola":
			b.box(Vector3(0,.14,0),Vector3(1.45,.22,1.08),"phone_red")
			b.box(Vector3(0,1.45,0),Vector3(1.48,.20,1.10),"phone_red")
			for x in [-.68,.68]:
				for z in [-.49,.49]:b.box(Vector3(x,.81,z),Vector3(.095,1.16,.095),"metal")
			for z in [-.50,.50]:
				b.box(Vector3(0,.44,z),Vector3(1.24,.39,.06),"phone_red")
				b.box(Vector3(0,1.01,z),Vector3(1.20,.69,.038),"glass_blue",Vector3.ZERO,.25)
				b.box(Vector3(0,.98,z),Vector3(.075,.73,.075),"metal")
			for x in [-.69,.69]:b.box(Vector3(x,1.0,0),Vector3(.035,.7,.88),"glass_blue",Vector3.ZERO,.25)
			b.box(Vector3(0,.31,0),Vector3(1.08,.08,.28),"wood")
			b.rod(Vector3(0,1.50,0),Vector3(0,1.92,0),.06,"metal")
			b.rail(Vector3(-.28,1.92,0),Vector3(.28,1.92,0),.11,"metal")
		"giant_hiking_boot":
			b.round_(Vector3(.21,.22,0),Vector3(1.40,.38,.64),"rubber")
			b.round_(Vector3(.29,.50,0),Vector3(1.23,.57,.60),"boot_brown")
			b.round_(Vector3(-.34,.78,0),Vector3(.62,1.03,.59),"boot_brown")
			b.cyl(Vector3(-.34,1.26,0),Vector3(.65,.12,.65),"rubber")
			for i in 4:
				var x:=.12-float(i)*.13;var y:=.72+float(i)*.104
				b.rail(Vector3(x,y,-.235),Vector3(x-.075,y+.045,.235),.045,"rope")
				b.rail(Vector3(x,y,.235),Vector3(x-.075,y+.045,-.235),.045,"rope")
			for i in 7:b.box(Vector3(-.36+float(i)*.18,.065,0),Vector3(.10,.12,.61),"rubber")
		"volcanic_lava_lamp":
			b.cyl(Vector3(0,.10,0),Vector3(.79,.20,.79),"metal")
			b.cone(Vector3(0,.31,0),Vector3(.68,.30,.68),"metal")
			b.round_(Vector3(0,.93,0),Vector3(.67,1.14,.67),"lamp_glass")
			for p in [Vector3(.08,.57,.03),Vector3(-.07,1.00,-.05),Vector3(.04,1.32,.08)]:b.round_(p,Vector3(.35,.25,.35),"beak",Vector3.ZERO,.20)
			b.cone(Vector3(0,1.59,0),Vector3(.42,.30,.42),"metal")
		"giant_frying_pan":
			b.cyl(Vector3(0,.13,0),Vector3(1.36,.16,1.36),"piano")
			for i in 12:
				var a:=TAU*i/12.;var q:=Vector3(cos(a)*.64,.24,sin(a)*.64)
				b.box(q,Vector3(.35,.18,.065),"metal",Vector3(0,PI/2-a,0))
			b.rail(Vector3(.64,.23,0),Vector3(1.45,.31,0),.11,"metal")
			b.round_(Vector3(1.52,.31,0),Vector3(.38,.17,.19),"rubber")
			b.round_(Vector3(-.10,.28,0),Vector3(.72,.055,.57),"ivory")
			b.round_(Vector3(-.08,.34,0),Vector3(.24,.09,.23),"cheese_gold")
		"snowman":
			b.round_(Vector3(0,.36,0),Vector3(.74,.72,.74),"snow",Vector3.ZERO,.4)
			b.round_(Vector3(0,.91,0),Vector3(.58,.58,.58),"snow",Vector3.ZERO,.4)
			b.round_(Vector3(0,1.38,0),Vector3(.45,.45,.45),"snow",Vector3.ZERO,.4)
			b.cyl(Vector3(0,1.58,0),Vector3(.52,.06,.52),"piano")
			b.cyl(Vector3(0,1.72,0),Vector3(.31,.24,.31),"piano")
			b.cone(Vector3(0,1.37,-.29),Vector3(.10,.25,.10),"beak",Vector3(-PI/2,0,0))
			for x in [-.083,.083]:b.round_(Vector3(x,1.43,-.195),Vector3(.055,.055,.04),"piano")
			for y in [.75,.94,1.1]:b.round_(Vector3(0,y,-.25),Vector3(.07,.07,.07),"piano")
			b.cyl(Vector3(0,1.17,0),Vector3(.5,.10,.5),"phone_red")
			for side in [-1,1]:b.rod(Vector3(.23*side,.95,0),Vector3(.64*side,1.27,0),.024,"wood")
		"giant_ski_goggles":
			b.round_(Vector3(0,.43,0),Vector3(1.38,.73,.41),"rubber")
			b.round_(Vector3(0,.43,-.16),Vector3(1.20,.56,.24),"glass_blue")
			b.round_(Vector3(-.30,.42,-.27),Vector3(.53,.44,.07),"glass_teal")
			b.round_(Vector3(.30,.42,-.27),Vector3(.53,.44,.07),"glass_teal")
			for x in [-.66,.66]:
				b.box(Vector3(x,.44,.14),Vector3(.14,.28,.18),"rubber")
				b.rail(Vector3(x,.42,.18),Vector3(x*.68,.40,.48),.10,"cloth")
			b.box(Vector3(0,.4,.48),Vector3(.94,.16,.075),"cloth")
		"grounded_weather_balloon":
			b.round_(Vector3(0,.95,0),Vector3(1.48,1.55,1.43),"ivory",Vector3.ZERO,.045)
			b.round_(Vector3(0,.22,0),Vector3(.22,.29,.22),"beak",Vector3.ZERO,.07)
			for side in [-1,1]:b.rod(Vector3(side*.10,.21,0),Vector3(side*.33,.045,0),.016,"rope",.2)
			b.box(Vector3(0,.085,0),Vector3(.56,.17,.39),"blue",Vector3.ZERO,.13)
			b.rod(Vector3(0,.14,.13),Vector3(0,.33,.13),.022,"metal")
		"research_pod":
			b.round_(Vector3(0,.78,0),Vector3(1.54,1.44,1.30),"phone_red",Vector3.ZERO,.12)
			b.cyl(Vector3(0,.23,0),Vector3(1.12,.30,1.12),"metal",Vector3.ZERO,.14)
			b.round_(Vector3(0,.91,-.62),Vector3(.76,.60,.21),"glass_blue")
			b.box(Vector3(0,.49,.64),Vector3(.58,.64,.08),"ivory")
			for x in [-.52,.52]:b.rail(Vector3(x,.18,-.34),Vector3(x,.07,.40),.10,"metal")
			b.rod(Vector3(.44,1.19,.18),Vector3(.44,1.80,.18),.03,"metal")
			b.round_(Vector3(.44,1.81,.18),Vector3(.13,.11,.13),"beak")
