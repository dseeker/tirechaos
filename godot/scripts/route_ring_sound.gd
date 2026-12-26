extends Node3D
## Shared original, non-musical short pickup/challenge-complete sound.
var voices:Array[AudioStreamPlayer3D]=[]
var clips:Array[AudioStreamWAV]=[]
var next_voice:=0
static func chime(chain:bool)->AudioStreamWAV:
	var bytes:=PackedByteArray()
	var count:=11025 if chain else 6615
	bytes.resize(count*2)
	for i in count:
		var t:=float(i)/22050.0
		var freq:=900.0 if chain else 740.0
		var phase:=TAU*(freq*t+330.0*t*t)
		var value:float=(sin(phase)+.28*sin(phase*2.37))*exp(-t*(8.0 if chain else 15.0))*.34*minf(1.0,t*600.0)
		bytes.encode_s16(i*2,roundi(clampf(value,-.98,.98)*32767.0))
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=22050
	wave.data=bytes
	return wave
func _ready()->void:
	clips=[chime(false),chime(true)]
	for i in 4:
		var voice:=AudioStreamPlayer3D.new()
		voice.bus="Impact"
		voice.unit_size=7.0
		voice.max_distance=75.0
		add_child(voice);voices.append(voice)
func collect_ring(p:Vector3,index:int,chain:bool)->void:
	if DisplayServer.get_name()=="headless" or voices.is_empty():return
	var voice:=voices[next_voice]
	next_voice=(next_voice+1)%voices.size()
	voice.stop();voice.global_position=p;voice.stream=clips[int(chain)]
	voice.volume_db=-11.0
	voice.pitch_scale=1.0 if chain else 1.0+index*.08
	voice.play()
