class_name TireSpec
extends RefCounted

enum Type { STANDARD, MONSTER, SLICK, TRACTOR, SPARE, ICE, FLAMING, STICKY, SPRING, ROCKET }

# Original physical driving styles plus five special tires. Units: kg, m.
const SPECS := [
	{"name": "Standard", "mass": 20.0, "radius": 0.4, "width": 0.25, "friction": 0.8, "bounce": 0.3, "linear_damp": 0.1, "angular_damp": 0.05, "tread": 1.0},
	{"name": "Monster", "mass": 50.0, "radius": 0.8, "width": 0.5, "friction": 0.9, "bounce": 0.2, "linear_damp": 0.15, "angular_damp": 0.1, "tread": 1.5},
	{"name": "Slick", "mass": 15.0, "radius": 0.35, "width": 0.2, "friction": 1.0, "bounce": 0.1, "linear_damp": 0.05, "angular_damp": 0.02, "tread": 0.0},
	{"name": "Tractor", "mass": 40.0, "radius": 0.6, "width": 0.4, "friction": 1.2, "bounce": 0.15, "linear_damp": 0.2, "angular_damp": 0.15, "tread": 1.8},
	{"name": "Spare", "mass": 10.0, "radius": 0.25, "width": 0.15, "friction": 0.6, "bounce": 0.6, "linear_damp": 0.05, "angular_damp": 0.02, "tread": 0.7},
	{"name": "Ice", "mass": 19.0, "radius": 0.40, "width": 0.23, "friction": 0.52, "bounce": 0.22, "linear_damp": 0.018, "angular_damp": 0.025, "tread": 1.3},
	{"name": "Flaming", "mass": 24.0, "radius": 0.43, "width": 0.26, "friction": 0.76, "bounce": 0.32, "linear_damp": 0.035, "angular_damp": 0.035, "tread": 1.1},
	{"name": "Sticky", "mass": 25.0, "radius": 0.45, "width": 0.29, "friction": 1.28, "bounce": 0.16, "linear_damp": 0.09, "angular_damp": 0.06, "tread": 0.9},
	{"name": "Spring", "mass": 18.0, "radius": 0.43, "width": 0.24, "friction": 0.74, "bounce": 0.84, "linear_damp": 0.035, "angular_damp": 0.035, "tread": 1.0},
	{"name": "Rocket", "mass": 28.0, "radius": 0.47, "width": 0.27, "friction": 0.68, "bounce": 0.36, "linear_damp": 0.025, "angular_damp": 0.03, "tread": 0.8},
]
# Each unlock is earned by clearing a stage. Ice precedes the Alpine regions;
# Rocket is a summit reward for subsequent campaigns and practice.
const UNLOCK_STAGE := [0,2,3,4,1,4,3,5,5,6]
const UNLOCK_ORDER := [0,4,1,2,6,3,5,7,8,9]
const DESCRIPTION := ["Balanced all-rounder","Heavy smash specialist","Fast and precise","Maximum traction","Light and unpredictable","Studded, low-drag ice slide","Ignites wooden debris","Collects debris and gains mass","High-rebound landing springs","One midair boost per launch"]
const ACCENTS := ["#a9b5b9","#e97546","#45d4e9","#c2be70","#d9a854","#8fddff","#ff702f","#c1ed65","#e0a1ff","#61d8ff"]
const SHORT := ["STD","MON","SLK","TRC","SPR","ICE","FLM","STK","BNC","RKT"]

static func traction_multiplier(index:int, surface:String, base:float) -> float:
	# The ice tire deliberately retains speed/slide on ice; studs and low
	# damping keep it recognizable without fictional magnetism.
	if index==Type.ICE and surface=="ICE": return 0.16
	if index==Type.ICE and surface=="POWDER": return 0.58
	return base
